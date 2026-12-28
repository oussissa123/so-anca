import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import 'core/api/api_client.dart';
import 'core/api/token_store.dart';
import 'core/l10n.dart';
import 'core/local/local_store.dart';
import 'core/providers.dart';
import 'core/sync/uploader.dart';
import 'core/theme.dart';
import 'router.dart';

const _bgTask = 'gsf.sync';

/// Tâche périodique en arrière-plan (WorkManager sur Android, BGTaskScheduler sur iOS) — § 11.3.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    final store = LocalStore.create();
    await store.init();
    final tokens = TokenStore();
    if (!await tokens.hasSession()) return true;
    if (await store.read('wifi_only') == '1' && input?['wifi'] != true) {
      // la contrainte réseau « non facturé » est posée à l'enregistrement de la tâche
    }
    final report = await Uploader(ApiClient(tokens), store).run();
    return !report.networkError;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalStore.create();
  await store.init();
  runApp(
    ProviderScope(
      overrides: [storeProvider.overrideWithValue(store)],
      child: const GaoSenniApp(),
    ),
  );
  // La synchronisation en arrière-plan s'enregistre après le premier affichage : elle ne retarde pas le démarrage.
  unawaited(_registerBackgroundSync(store));
}

Future<void> _registerBackgroundSync(LocalStore store) async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  try {
    final wifiOnly = await store.read('wifi_only') == '1';
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _bgTask,
      _bgTask,
      frequency: const Duration(minutes: 30),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(
        networkType: wifiOnly ? NetworkType.unmetered : NetworkType.connected,
      ),
      inputData: {'wifi': wifiOnly},
    );
  } catch (_) {}
}

class GaoSenniApp extends ConsumerWidget {
  const GaoSenniApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    ref.watch(syncProvider); // démarre la synchronisation automatique
    return MaterialApp.router(
      title: 'soŋayca · Gao senni firiji',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: router,
      // NF-07 : la taille de police système est respectée (bornée pour préserver la mise en page)
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.6,
            ),
          ),
          child: child!,
        );
      },
    );
  }
}
