import '../api/models.dart';
import 'store_stub.dart'
    if (dart.library.io) 'store_native.dart'
    if (dart.library.js_interop) 'store_web.dart'
    as impl;

/// Stockage local : file d'envoi (outbox), réserve de tâches hors-ligne, brouillons et cache.
/// Mobile : SQLite chiffré (drift + SQLCipher). Web : stockage du navigateur (F-OFF-05).
abstract class LocalStore {
  static LocalStore create() => impl.createStore();

  bool get supportsOffline;
  Future<void> init();

  // Outbox (§ 11.2)
  Future<void> enqueue(OutboxItem item);
  Future<List<OutboxItem>> pending({int limit = 50});
  Future<int> pendingCount();
  Future<void> acknowledge(String id); // accepté par le serveur → purgé
  Future<void> markFailed(String id, String status, String? reason);
  Future<void> bumpAttempt(String id);
  Future<List<OutboxItem>> failures();
  Future<void> dismissFailure(String id);

  // Réserve de tâches (§ 11.1)
  Future<void> addTasks(List<Task> tasks);
  Future<List<Task>> openTasks(
    String kind, {
    String? direction,
    String? domain,
  });
  Future<int> openCount(String kind, {String? direction, String? domain});
  Future<void> closeTask(String taskId);
  Future<void> purgeExpired();

  // Clé-valeur : brouillons, cache de config, préférences
  Future<String?> read(String key);
  Future<void> write(String key, String? value);

  /// Purge complète des données locales (proposée à la déconnexion, § 11.7).
  Future<void> wipe();
}
