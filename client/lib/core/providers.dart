import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'api/models.dart';
import 'api/token_store.dart';
import 'config.dart';
import 'l10n.dart' show kLanguageChoiceEnabled;
import 'local/local_store.dart';
import 'sync/uploader.dart';
import 'text_tools.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());
final storeProvider = Provider<LocalStore>(
  (ref) => throw UnimplementedError('initialisé dans main()'),
);
final apiProvider = Provider<ApiClient>((ref) {
  final api = ApiClient(ref.watch(tokenStoreProvider));
  api.onSessionExpired = () => ref.read(sessionProvider.notifier).expired();
  return api;
});

// --- Langue d'interface (F-INS-08) ---------------------------------------------------------

class LocaleController extends Notifier<Locale> {
  @override
  Locale build() {
    _load();
    return const Locale('fr');
  }

  Future<void> _load() async {
    if (!kLanguageChoiceEnabled) return;
    final v = await ref.read(storeProvider).read('ui_lang');
    if (v != null && v != state.languageCode) state = Locale(v);
  }

  Future<void> set(String code) async {
    if (!kLanguageChoiceEnabled) return;
    state = Locale(code);
    await ref.read(storeProvider).write('ui_lang', code);
    final session = ref.read(sessionProvider);
    if (session.me != null) {
      try {
        await ref.read(apiProvider).patch('/me', {'ui_lang': code});
      } catch (_) {}
    }
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);

// --- Configuration serveur (alphabet, paramètres, versions légales) --------------------

class ConfigController extends Notifier<AppConfig> {
  @override
  AppConfig build() {
    _load();
    return AppConfig.fallback();
  }

  Future<void> _load() async {
    final store = ref.read(storeProvider);
    final cached = await store.read('config');
    if (cached != null) state = AppConfig(jsonDecode(cached));
    await refresh();
  }

  Future<void> refresh() async {
    try {
      final raw = Map<String, dynamic>.from(
        await ref.read(apiProvider).get('/config'),
      );
      state = AppConfig(raw);
      await ref.read(storeProvider).write('config', jsonEncode(raw));
    } catch (_) {}
  }
}

final configProvider = NotifierProvider<ConfigController, AppConfig>(
  ConfigController.new,
);

bool needsUpdate(AppConfig c) =>
    compareVersions(Env.appVersion, c.minAppVersion) < 0;

// --- Session -----------------------------------------------------------------------------

enum AuthStatus { unknown, loggedOut, loggedIn }

class SessionState {
  final AuthStatus status;
  final Me? me;
  const SessionState(this.status, [this.me]);
}

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    _restore();
    return const SessionState(AuthStatus.unknown);
  }

  ApiClient get _api => ref.read(apiProvider);
  LocalStore get _store => ref.read(storeProvider);

  Future<void> _restore() async {
    final tokens = ref.read(tokenStoreProvider);
    if (!await tokens.hasSession()) {
      state = const SessionState(AuthStatus.loggedOut);
      return;
    }
    final cached = await _store.read('me');
    if (cached != null) {
      state = SessionState(AuthStatus.loggedIn, Me(jsonDecode(cached)));
    }
    try {
      await refreshMe();
    } on ApiException catch (e) {
      if (e.status == 401) {
        await tokens.clear();
        state = const SessionState(AuthStatus.loggedOut);
      } else if (cached == null) {
        state = const SessionState(AuthStatus.loggedOut);
      }
    }
  }

  Future<Me> refreshMe() async {
    final raw = Map<String, dynamic>.from(await _api.get('/me'));
    await _store.write('me', jsonEncode(raw));
    final me = Me(raw);
    state = SessionState(AuthStatus.loggedIn, me);
    if (raw['ui_lang'] != null &&
        raw['ui_lang'] != ref.read(localeProvider).languageCode) {
      ref.read(localeProvider.notifier).set(raw['ui_lang']);
    }
    return me;
  }

  void setMe(Map<String, dynamic> raw) {
    _store.write('me', jsonEncode(raw));
    state = SessionState(AuthStatus.loggedIn, Me(raw));
  }

  Future<String> deviceId() async {
    var id = await _store.read('device_id');
    if (id == null) {
      id = newId();
      await _store.write('device_id', id);
    }
    return id;
  }

  Future<Map<String, dynamic>> requestOtp(String email) async =>
      Map<String, dynamic>.from(
        await _api.postPublic('/auth/otp/request', {'email': email}),
      );

  Future<void> verifyOtp(String challengeId, String code) async {
    final device = await deviceId();
    final res = await _api.postPublic('/auth/otp/verify', {
      'challenge_id': challengeId,
      'code': code,
      'device_id': device,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
    });
    await ref
        .read(tokenStoreProvider)
        .save(res['access_token'], res['refresh_token']);
    await refreshMe();
    ref.read(syncProvider.notifier).syncNow();
  }

  Future<void> logout({bool purge = false}) async {
    try {
      final rt = await ref.read(tokenStoreProvider).refresh();
      if (rt != null) {
        await _api.postPublic('/auth/logout', {'refresh_token': rt});
      }
    } catch (_) {}
    await ref.read(tokenStoreProvider).clear();
    await _store.write('me', null);
    if (purge) await _store.wipe();
    state = const SessionState(AuthStatus.loggedOut);
  }

  void expired() {
    if (state.status == AuthStatus.loggedIn) {
      ref.read(tokenStoreProvider).clear();
      state = const SessionState(AuthStatus.loggedOut);
    }
  }

  Future<void> deleteAccount({bool viaConsent = false}) async {
    viaConsent
        ? await _api.post('/me/consents/revoke')
        : await _api.delete('/me');
    await ref.read(tokenStoreProvider).clear();
    await _store.wipe();
    state = const SessionState(AuthStatus.loggedOut);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

// --- Synchronisation hors-ligne (§ 11) ----------------------------------------------------

class SyncState {
  final int pending;
  final List<OutboxItem> failures;
  final DateTime? lastSync;
  final bool syncing;
  final bool online;
  final bool onWifi;
  final bool wifiOnly;
  final int reserve;
  final int reviewReserve;
  const SyncState({
    this.pending = 0,
    this.failures = const [],
    this.lastSync,
    this.syncing = false,
    this.online = true,
    this.onWifi = true,
    this.wifiOnly = false,
    this.reserve = 0,
    this.reviewReserve = 0,
  });

  SyncState copyWith({
    int? pending,
    List<OutboxItem>? failures,
    DateTime? lastSync,
    bool? syncing,
    bool? online,
    bool? onWifi,
    bool? wifiOnly,
    int? reserve,
    int? reviewReserve,
  }) => SyncState(
    pending: pending ?? this.pending,
    failures: failures ?? this.failures,
    lastSync: lastSync ?? this.lastSync,
    syncing: syncing ?? this.syncing,
    online: online ?? this.online,
    onWifi: onWifi ?? this.onWifi,
    wifiOnly: wifiOnly ?? this.wifiOnly,
    reserve: reserve ?? this.reserve,
    reviewReserve: reviewReserve ?? this.reviewReserve,
  );

  bool get blockedByWifi => wifiOnly && !onWifi;
}

class SyncController extends Notifier<SyncState> {
  StreamSubscription? _sub;
  Timer? _timer;

  @override
  SyncState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _timer?.cancel();
    });
    _init();
    return const SyncState();
  }

  LocalStore get _store => ref.read(storeProvider);

  Future<void> _init() async {
    final wifiOnly = await _store.read('wifi_only') == '1';
    final last = await _store.read('last_sync');
    state = state.copyWith(
      wifiOnly: wifiOnly,
      lastSync: last == null ? null : DateTime.tryParse(last),
    );
    await refreshCounts();
    try {
      final c = Connectivity();
      _onConnectivity(await c.checkConnectivity());
      _sub = c.onConnectivityChanged.listen(_onConnectivity);
    } catch (_) {}
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => syncNow());
  }

  void _onConnectivity(List<ConnectivityResult> r) {
    final online = r.any((x) => x != ConnectivityResult.none);
    final wifi =
        r.contains(ConnectivityResult.wifi) ||
        r.contains(ConnectivityResult.ethernet) ||
        kIsWeb;
    final cameOnline = online && !state.online;
    state = state.copyWith(online: online, onWifi: wifi);
    if (cameOnline || online) syncNow();
  }

  Future<void> refreshCounts() async {
    final cfg = ref.read(configProvider);
    final dir = await _store.read('direction') ?? 'fra-ses';
    state = state.copyWith(
      pending: await _store.pendingCount(),
      failures: await _store.failures(),
      reserve: await _store.openCount('translate', direction: dir),
      reviewReserve: await _store.openCount('review'),
    );
    if (cfg.raw.isEmpty) return;
  }

  Future<void> setWifiOnly(bool v) async {
    await _store.write('wifi_only', v ? '1' : '0');
    state = state.copyWith(wifiOnly: v);
    if (!v) syncNow();
  }

  /// Ajoute une contribution à la file locale puis tente l'envoi immédiat.
  Future<void> enqueue(
    String type,
    Map<String, dynamic> payload, {
    String? id,
  }) async {
    await _store.enqueue(
      OutboxItem(
        id: id ?? newId(),
        type: type,
        payload: payload,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await refreshCounts();
    unawaited(syncNow());
  }

  Future<UploadReport?> syncNow({bool force = false}) async {
    if (state.syncing) return null;
    if (ref.read(sessionProvider).status != AuthStatus.loggedIn) return null;
    if (!state.online && !force) return null;
    if (state.blockedByWifi && !force) return null;
    state = state.copyWith(syncing: true);
    UploadReport? report;
    try {
      report = await Uploader(ref.read(apiProvider), _store).run();
      if (!report.networkError) {
        final now = DateTime.now();
        await _store.write('last_sync', now.toIso8601String());
        state = state.copyWith(lastSync: now, online: true);
        await _store.purgeExpired();
        await prefetch();
      }
    } catch (_) {
    } finally {
      state = state.copyWith(syncing: false);
      await refreshCounts();
    }
    if (report != null && report.accepted > 0) ref.invalidate(statsProvider);
    return report;
  }

  /// Remplit la réserve locale : 5 lots de 10 tâches par défaut (§ 11.1, F-TRA-07).
  Future<void> prefetch({String? direction, String? domain}) async {
    final me = ref.read(sessionProvider).me;
    if (me == null ||
        !me.consentOk ||
        !me.entryTestDone ||
        me.status != 'active') {
      return;
    }
    final cfg = ref.read(configProvider);
    final api = ref.read(apiProvider);
    final dir = direction ?? await _store.read('direction') ?? 'fra-ses';
    final dom = domain ?? await _store.read('domain');
    final target = _store.supportsOffline
        ? cfg.reserveBatches * cfg.batchSize
        : cfg.batchSize;
    var have = await _store.openCount('translate', direction: dir, domain: dom);
    var guard = 0;
    while (have < target && guard++ < cfg.reserveBatches) {
      final res = await api.get(
        '/tasks/translate',
        query: {'dir': dir, 'n': cfg.batchSize, 'domain': ?dom},
      );
      final tasks = (res['tasks'] as List)
          .map((e) => Task(Map<String, dynamic>.from(e)))
          .toList();
      if (tasks.isEmpty) break;
      await _store.addTasks(tasks);
      have += tasks.length;
    }
    if (me.isValidator) {
      final reviewTarget = _store.supportsOffline
          ? 2 * cfg.batchSize
          : cfg.batchSize;
      final rh = await _store.openCount('review');
      if (rh < reviewTarget) {
        final res = await api.get('/tasks/review', query: {'n': cfg.batchSize});
        await _store.addTasks(
          (res['tasks'] as List)
              .map((e) => Task(Map<String, dynamic>.from(e)))
              .toList(),
        );
      }
    }
  }

  Future<void> dismissFailure(String id) async {
    await _store.dismissFailure(id);
    await refreshCounts();
  }
}

final syncProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

// --- Données du tableau de bord ----------------------------------------------------------

final statsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final store = ref.read(storeProvider);
  try {
    final raw = Map<String, dynamic>.from(
      await ref.read(apiProvider).get('/me/stats'),
    );
    await store.write('stats', jsonEncode(raw));
    return raw;
  } on ApiException {
    final cached = await store.read('stats');
    if (cached != null) return Map<String, dynamic>.from(jsonDecode(cached));
    rethrow;
  }
});

final notificationsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return Map<String, dynamic>.from(
    await ref.read(apiProvider).get('/me/notifications'),
  );
});
