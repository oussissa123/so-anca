import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import 'local_store.dart';

LocalStore createStore() => WebStore();

/// Web : la contribution nécessite une connexion ; brouillons et file d'envoi conservés dans le navigateur.
class WebStore implements LocalStore {
  late SharedPreferences _p;

  @override
  bool get supportsOffline => false;

  @override
  Future<void> init() async => _p = await SharedPreferences.getInstance();

  List<OutboxItem> _outbox() =>
      (jsonDecode(_p.getString('gsf.outbox') ?? '[]') as List)
          .map((e) => OutboxItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
  Future<void> _saveOutbox(List<OutboxItem> items) => _p.setString(
    'gsf.outbox',
    jsonEncode(items.map((e) => e.toJson()).toList()),
  );
  List<Map<String, dynamic>> _reserve() =>
      (jsonDecode(_p.getString('gsf.reserve') ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
  Future<void> _saveReserve(List<Map<String, dynamic>> r) =>
      _p.setString('gsf.reserve', jsonEncode(r));

  @override
  Future<void> enqueue(OutboxItem item) async {
    final items = _outbox()..removeWhere((e) => e.id == item.id);
    await _saveOutbox(items..add(item));
  }

  @override
  Future<List<OutboxItem>> pending({int limit = 50}) async =>
      _outbox().where((e) => e.status == 'pending').take(limit).toList();

  @override
  Future<int> pendingCount() async =>
      _outbox().where((e) => e.status == 'pending').length;

  @override
  Future<void> acknowledge(String id) async =>
      _saveOutbox(_outbox()..removeWhere((e) => e.id == id));

  @override
  Future<void> markFailed(String id, String status, String? reason) async {
    final items = _outbox()
        .map(
          (e) => e.id == id
              ? OutboxItem(
                  id: e.id,
                  type: e.type,
                  payload: e.payload,
                  createdAt: e.createdAt,
                  status: status,
                  reason: reason,
                  attempts: e.attempts,
                )
              : e,
        )
        .toList();
    await _saveOutbox(items);
  }

  @override
  Future<void> bumpAttempt(String id) async {
    final items = _outbox()
        .map(
          (e) => e.id == id
              ? OutboxItem(
                  id: e.id,
                  type: e.type,
                  payload: e.payload,
                  createdAt: e.createdAt,
                  status: e.status,
                  reason: e.reason,
                  attempts: e.attempts + 1,
                )
              : e,
        )
        .toList();
    await _saveOutbox(items);
  }

  @override
  Future<List<OutboxItem>> failures() async =>
      _outbox().where((e) => e.status != 'pending').toList();

  @override
  Future<void> dismissFailure(String id) => acknowledge(id);

  @override
  Future<void> addTasks(List<Task> tasks) async {
    final r = _reserve();
    final ids = r.map((e) => e['task_id']).toSet();
    r.addAll(tasks.where((t) => !ids.contains(t.id)).map((t) => t.raw));
    await _saveReserve(r);
  }

  bool _match(Task t, String kind, String? direction, String? domain) =>
      t.kind == kind &&
      (direction == null || t.direction == direction) &&
      (domain == null || t.domain == domain) &&
      (t.expiresAt == null || t.expiresAt!.isAfter(DateTime.now()));

  @override
  Future<List<Task>> openTasks(
    String kind, {
    String? direction,
    String? domain,
  }) async => _reserve()
      .map(Task.new)
      .where((t) => _match(t, kind, direction, domain))
      .toList();

  @override
  Future<int> openCount(
    String kind, {
    String? direction,
    String? domain,
  }) async =>
      (await openTasks(kind, direction: direction, domain: domain)).length;

  @override
  Future<void> closeTask(String taskId) async =>
      _saveReserve(_reserve()..removeWhere((e) => e['task_id'] == taskId));

  @override
  Future<void> purgeExpired() async {
    final now = DateTime.now();
    await _saveReserve(
      _reserve()..removeWhere(
        (e) =>
            e['expires_at'] != null &&
            DateTime.parse(e['expires_at']).isBefore(now),
      ),
    );
  }

  @override
  Future<String?> read(String key) async => _p.getString('gsf.kv.$key');

  @override
  Future<void> write(String key, String? value) async => value == null
      ? _p.remove('gsf.kv.$key')
      : _p.setString('gsf.kv.$key', value);

  @override
  Future<void> wipe() async {
    for (final k in _p.getKeys().where((k) => k.startsWith('gsf.')).toList()) {
      await _p.remove(k);
    }
  }
}
