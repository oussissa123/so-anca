import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/models.dart';
import 'db.dart';
import 'local_store.dart';

LocalStore createStore() => NativeStore();

/// Mobile : SQLite chiffré (schéma SQLCipher v4 via SQLite3MultipleCiphers) (clé aléatoire conservée dans le Keystore / Keychain).
class NativeStore implements LocalStore {
  late AppDatabase db;

  @override
  bool get supportsOffline => true;

  static Future<String> _key() async {
    const storage = FlutterSecureStorage();
    var key = await storage.read(key: 'gsf.dbkey');
    if (key == null) {
      final rnd = Random.secure();
      key = List.generate(
        32,
        (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await storage.write(key: 'gsf.dbkey', value: key);
    }
    return key;
  }

  @override
  Future<void> init() async {
    final key = await _key();
    db = AppDatabase(
      driftDatabase(
        name: 'gao_senni',
        native: DriftNativeOptions(
          setup: (raw) {
            // Vérifie que la bibliothèque de chiffrement est bien chargée (pas de repli silencieux sur SQLite système).
            final res = raw.select("select sqlite3mc_version() as v");
            if (res.isEmpty) {
              throw StateError(
                'Chiffrement indisponible : refus d\'ouvrir une base non chiffrée.',
              );
            }
            raw.execute("pragma cipher = 'sqlcipher'");
            raw.execute('pragma legacy = 4');
            raw.execute("pragma key = \"x'$key'\"");
          },
        ),
      ),
    );
  }

  OutboxItem _item(OutboxEntry e) => OutboxItem(
    id: e.id,
    type: e.type,
    payload: jsonDecode(e.payload),
    createdAt: e.createdAt,
    status: e.status,
    reason: e.reason,
    attempts: e.attempts,
  );

  @override
  Future<void> enqueue(OutboxItem item) => db
      .into(db.outboxEntries)
      .insertOnConflictUpdate(
        OutboxEntriesCompanion.insert(
          id: item.id,
          type: item.type,
          payload: jsonEncode(item.payload),
          createdAt: item.createdAt,
        ),
      );

  @override
  Future<List<OutboxItem>> pending({int limit = 50}) async {
    final q = db.select(db.outboxEntries)
      ..where((t) => t.status.equals('pending'))
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
      ..limit(limit);
    return (await q.get()).map(_item).toList();
  }

  @override
  Future<int> pendingCount() async {
    final c = db.outboxEntries.id.count();
    final q = db.selectOnly(db.outboxEntries)
      ..addColumns([c])
      ..where(db.outboxEntries.status.equals('pending'));
    return (await q.getSingle()).read(c) ?? 0;
  }

  @override
  Future<void> acknowledge(String id) =>
      (db.delete(db.outboxEntries)..where((t) => t.id.equals(id))).go();

  @override
  Future<void> markFailed(String id, String status, String? reason) =>
      (db.update(db.outboxEntries)..where((t) => t.id.equals(id))).write(
        OutboxEntriesCompanion(status: Value(status), reason: Value(reason)),
      );

  @override
  Future<void> bumpAttempt(String id) => db.customStatement(
    'UPDATE outbox_entries SET attempts = attempts + 1 WHERE id = ?',
    [id],
  );

  @override
  Future<List<OutboxItem>> failures() async => (await (db.select(
    db.outboxEntries,
  )..where((t) => t.status.isNotValue('pending'))).get()).map(_item).toList();

  @override
  Future<void> dismissFailure(String id) => acknowledge(id);

  @override
  Future<void> addTasks(List<Task> tasks) async {
    await db.batch((b) {
      for (final t in tasks) {
        b.insert(
          db.reserveTasks,
          ReserveTasksCompanion.insert(
            taskId: t.id,
            kind: t.kind,
            direction: Value(t.direction),
            domain: Value(t.domain),
            payload: jsonEncode(t.raw),
            expiresAt: Value(t.expiresAt),
            addedAt: DateTime.now(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  @override
  Future<List<Task>> openTasks(
    String kind, {
    String? direction,
    String? domain,
  }) async {
    final q = db.select(db.reserveTasks)
      ..where((t) => t.kind.equals(kind))
      ..orderBy([(t) => OrderingTerm.asc(t.addedAt)]);
    if (direction != null) q.where((t) => t.direction.equals(direction));
    if (domain != null) q.where((t) => t.domain.equals(domain));
    final now = DateTime.now();
    return (await q.get())
        .where((r) => r.expiresAt == null || r.expiresAt!.isAfter(now))
        .map((r) => Task(jsonDecode(r.payload)))
        .toList();
  }

  @override
  Future<int> openCount(
    String kind, {
    String? direction,
    String? domain,
  }) async =>
      (await openTasks(kind, direction: direction, domain: domain)).length;

  @override
  Future<void> closeTask(String taskId) =>
      (db.delete(db.reserveTasks)..where((t) => t.taskId.equals(taskId))).go();

  @override
  Future<void> purgeExpired() => (db.delete(
    db.reserveTasks,
  )..where((t) => t.expiresAt.isSmallerThanValue(DateTime.now()))).go();

  @override
  Future<String?> read(String key) async => (await (db.select(
    db.kvEntries,
  )..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      await (db.delete(db.kvEntries)..where((t) => t.key.equals(key))).go();
    } else {
      await db
          .into(db.kvEntries)
          .insertOnConflictUpdate(
            KvEntriesCompanion.insert(key: key, value: value),
          );
    }
  }

  @override
  Future<void> wipe() async {
    await db.delete(db.outboxEntries).go();
    await db.delete(db.reserveTasks).go();
    await db.delete(db.kvEntries).go();
  }
}
