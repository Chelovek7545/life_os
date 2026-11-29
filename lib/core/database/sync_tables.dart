import 'package:drift/drift.dart';

@DataClassName('SyncIdentityRow')
class SyncIdentities extends Table {
  IntColumn get singleton => integer().withDefault(const Constant(1))();
  TextColumn get datasetId => text()();
  TextColumn get deviceId => text()();
  @override
  Set<Column> get primaryKey => {singleton};
}

@DataClassName('SyncRevisionRow')
class SyncRevisions extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get revisionId => text().unique()();
  TextColumn get body => text()();
}

class SyncCursors extends Table {
  TextColumn get deviceId => text()();
  IntColumn get cursor => integer()();
  @override
  Set<Column> get primaryKey => {deviceId};
}

@DataClassName('SyncEntityHeadRow')
class SyncEntityHeads extends Table {
  TextColumn get entityKey => text()();
  TextColumn get revisionId => text().nullable()();
  TextColumn get payload => text().nullable()();
  BoolColumn get blocked => boolean()();
  BoolColumn get multipleHeads =>
      boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {entityKey};
}

@DataClassName('SyncNoteCheckpoint')
class SyncNoteCheckpoints extends Table {
  TextColumn get scope => text()();
  TextColumn get noteId => text()();
  TextColumn get revisionId => text()();

  @override
  Set<Column> get primaryKey => {scope, noteId};
}

class SyncConflictSettings extends Table {
  IntColumn get singleton => integer().withDefault(const Constant(1))();
  TextColumn get config => text().nullable()();
  TextColumn get staged => text().nullable()();
  TextColumn get notice => text().nullable()();

  @override
  Set<Column> get primaryKey => {singleton};
}

// Older builds persisted coordinator proposals here. Keep the rows on upgrade.
class SyncConflictRequests extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get requestId => text().unique()();
  TextColumn get epoch => text()();
  TextColumn get deviceId => text()();
  TextColumn get entityKey => text()();
  TextColumn get chosenId => text()();
  TextColumn get basis => text()();
  TextColumn get mergedPayload => text().nullable()();
  TextColumn get phase => text()();
  TextColumn get confirmedBy => text().nullable()();
  TextColumn get resolutionId => text().nullable()();
}
