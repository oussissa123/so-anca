import 'package:flutter_test/flutter_test.dart';
import 'package:gao_senni/core/api/api_client.dart';
import 'package:gao_senni/core/api/models.dart';
import 'package:gao_senni/core/api/token_store.dart';
import 'package:gao_senni/core/local/local_store.dart';
import 'package:gao_senni/core/sync/uploader.dart';

class MemoryStore implements LocalStore {
  final items = <OutboxItem>[];
  @override
  bool get supportsOffline => true;
  @override
  Future<void> init() async {}
  @override
  Future<void> enqueue(OutboxItem item) async => items.add(item);
  @override
  Future<List<OutboxItem>> pending({int limit = 50}) async =>
      items.where((e) => e.status == 'pending').take(limit).toList();
  @override
  Future<int> pendingCount() async =>
      items.where((e) => e.status == 'pending').length;
  @override
  Future<void> acknowledge(String id) async =>
      items.removeWhere((e) => e.id == id);
  @override
  Future<void> markFailed(String id, String status, String? reason) async {
    final i = items.indexWhere((e) => e.id == id);
    final o = items[i];
    items[i] = OutboxItem(
      id: o.id,
      type: o.type,
      payload: o.payload,
      createdAt: o.createdAt,
      status: status,
      reason: reason,
    );
  }

  @override
  Future<void> bumpAttempt(String id) async {}
  @override
  Future<List<OutboxItem>> failures() async =>
      items.where((e) => e.status != 'pending').toList();
  @override
  Future<void> dismissFailure(String id) => acknowledge(id);
  @override
  Future<void> addTasks(List<Task> tasks) async {}
  @override
  Future<List<Task>> openTasks(
    String kind, {
    String? direction,
    String? domain,
  }) async => [];
  @override
  Future<int> openCount(
    String kind, {
    String? direction,
    String? domain,
  }) async => 0;
  @override
  Future<void> closeTask(String taskId) async {}
  @override
  Future<void> purgeExpired() async {}
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String? value) async {}
  @override
  Future<void> wipe() async => items.clear();
}

class FakeApi extends ApiClient {
  final List<List<String>> calls = [];
  bool offline = false;
  FakeApi() : super(TokenStore(), baseUrl: 'http://x');
  @override
  Future<dynamic> post(
    String path, [
    Object? data,
    Map<String, dynamic>? query,
  ]) async {
    if (offline) throw ApiException(0, 'network', 'offline');
    final items = (data as Map)['items'] as List;
    calls.add([for (final i in items) i['id'] as String]);
    return {
      'results': [
        for (final i in items)
          i['payload']['text'] == ''
              ? {'id': i['id'], 'status': 'rejected_auto', 'reason': 'empty'}
              : {'id': i['id'], 'status': 'accepted'},
      ],
    };
  }
}

OutboxItem item(int n, {String text = 'ay ga koy'}) => OutboxItem(
  id: 'id-$n',
  type: 'translation',
  payload: {'text': text},
  createdAt: DateTime.now(),
);

void main() {
  test(
    'envoi par paquets de 50 et purge des acquittés (§ 11.3, 11.5)',
    () async {
      final store = MemoryStore();
      for (var i = 0; i < 120; i++) {
        await store.enqueue(item(i, text: i == 7 ? '' : 'ay ga koy'));
      }
      final api = FakeApi();
      final r = await Uploader(api, store).run();
      expect(api.calls.map((c) => c.length), [50, 50, 20]);
      expect(r.accepted, 119);
      expect(r.rejected, 1);
      expect(await store.pendingCount(), 0);
      expect((await store.failures()).single.reason, 'empty');
    },
  );

  test('hors connexion : rien n\'est perdu', () async {
    final store = MemoryStore();
    await store.enqueue(item(1));
    final api = FakeApi()..offline = true;
    final r = await Uploader(api, store).run();
    expect(r.networkError, isTrue);
    expect(await store.pendingCount(), 1);
  });
}
