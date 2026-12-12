import 'package:drift/drift.dart';

part 'db.g.dart';

/// File d'envoi hors-ligne (§ 11.2) : chaque contribution porte son UUID v7.
class OutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get payload => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get reason => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Réserve de tâches téléchargées (5 lots de 10 par défaut, réservation de 7 jours).
class ReserveTasks extends Table {
  TextColumn get taskId => text()();
  TextColumn get kind => text()();
  TextColumn get direction => text().nullable()();
  TextColumn get domain => text().nullable()();
  TextColumn get payload => text()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {taskId};
}

class KvEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [OutboxEntries, ReserveTasks, KvEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
