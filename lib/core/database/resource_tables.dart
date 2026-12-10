import 'package:drift/drift.dart';

@DataClassName('ResourceLinkModel')
class Resources extends Table {
  TextColumn get entityId => text()();
  TextColumn get entityType => text()();
  TextColumn get fileType => text()();
  TextColumn get filePath => text()();

  @override
  Set<Column> get primaryKey => {entityType, entityId, filePath};
}

@DataClassName('ResourceFileModel')
class ResourceFiles extends Table {
  TextColumn get id => text()();
  TextColumn get scope => text()();
  TextColumn get localPath => text()();
  TextColumn get fileType => text()();
  TextColumn get version => text().nullable()();

  @override
  Set<Column> get primaryKey => {id, scope};

  @override
  List<Set<Column>> get uniqueKeys => [
    {scope, localPath},
  ];
}

@DataClassName('ResourceCleanupJob')
class ResourceCleanupJobs extends Table {
  TextColumn get projectId => text()();

  @override
  Set<Column> get primaryKey => {projectId};
}
