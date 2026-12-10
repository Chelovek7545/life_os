import 'package:drift/drift.dart';
import 'package:life_os/core/database/database.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class ResourceLinksStore {
  ResourceLinksStore(this.database, {required this.rootPath});

  final AppDatabase database;
  final String Function() rootPath;

  String get scope {
    final root = rootPath();
    if (root.isEmpty) throw StateError('Выберите папку Pulse.');
    return p.normalize(root);
  }

  String storedPath(String path) {
    final normalized = p.normalize(path);
    return p.isWithin(scope, normalized)
        ? p.posix.joinAll(p.split(p.relative(normalized, from: scope)))
        : normalized;
  }

  String resolvePath(String stored) => p.isAbsolute(stored)
      ? p.normalize(stored)
      : p.normalize(p.joinAll([scope, ...p.posix.split(stored)]));

  ResourceFileType type(String value) =>
      ResourceFileType.values.where((type) => type.name == value).firstOrNull ??
      ResourceFileType.other;

  Future<void> checkProject(String id) async {
    final row = await (database.select(
      database.projects,
    )..where((project) => project.id.equals(id))).getSingleOrNull();
    if (row == null) throw StateError('Проект больше недоступен.');
  }

  Stream<void> watch() => database
      .customSelect(
        'SELECT entity_id, entity_type, file_type, file_path FROM resources',
        readsFrom: {database.resources, database.projects},
      )
      .watch()
      .map((_) {});

  // Drift cannot infer writes made by the hand-written project-delete trigger.
  // Watching projects as well makes its cleanup jobs visible immediately.
  Stream<List<ResourceCleanupJob>> watchCleanup() => database
      .customSelect(
        'SELECT project_id FROM resource_cleanup_jobs',
        readsFrom: {database.resourceCleanupJobs, database.projects},
      )
      .watch()
      .map(
        (rows) => [
          for (final row in rows)
            ResourceCleanupJob(projectId: row.read<String>('project_id')),
        ],
      );

  Future<List<ResourceLinkModel>> links({String? projectId}) {
    final query = database.select(database.resources);
    if (projectId != null) {
      query.where(
        (row) =>
            row.entityType.equals('project') & row.entityId.equals(projectId),
      );
    }
    return query.get();
  }

  Future<List<ResourceFileModel>> files() => (database.select(
    database.resourceFiles,
  )..where((row) => row.scope.equals(scope))).get();

  Future<ResourceFileModel?> file(String id) =>
      (database.select(database.resourceFiles)
            ..where((row) => row.scope.equals(scope) & row.id.equals(id)))
          .getSingleOrNull();

  Future<ResourceFileModel> register(
    String path,
    ResourceFileType fileType, {
    String? id,
  }) async {
    final activeScope = scope;
    final stored = storedPath(path);
    return database.transaction(() async {
      final candidates = await (database.select(
        database.resourceFiles,
      )..where((row) => row.scope.equals(activeScope))).get();
      final current = candidates
          .where((row) => p.equals(row.localPath, stored))
          .firstOrNull;
      if (current != null) {
        if (id != null && id != current.id) {
          throw StateError('Путь занят другим ресурсом.');
        }
        return current;
      }
      final row = ResourceFileModel(
        id: id ?? const Uuid().v4(),
        scope: activeScope,
        localPath: stored,
        fileType: fileType.name,
      );
      await database.into(database.resourceFiles).insert(row);
      return row;
    });
  }

  Future<void> attach(String projectId, ResourceFileModel file) =>
      database.transaction(() async {
        if (file.scope != scope) throw StateError('Папка Pulse изменилась.');
        await checkProject(projectId);
        await database
            .into(database.resources)
            .insert(
              ResourceLinkModel(
                entityId: projectId,
                entityType: 'project',
                fileType: file.fileType,
                filePath: file.localPath,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      });

  Future<void> detach(String projectId, String filePath) =>
      (database.delete(database.resources)..where(
            (row) =>
                row.entityType.equals('project') &
                row.entityId.equals(projectId) &
                row.filePath.equals(filePath),
          ))
          .go()
          .then((_) {});

  Future<void> updateVersion(String id, String version) =>
      (database.update(database.resourceFiles)
            ..where((row) => row.scope.equals(scope) & row.id.equals(id)))
          .write(ResourceFilesCompanion(version: Value(version)))
          .then((_) {});

  Future<void> rebind(String id, String path) => database.transaction(() async {
    final previous = await file(id);
    if (previous == null) throw StateError('Ресурс не зарегистрирован.');
    final next = storedPath(path);
    await (database.update(database.resourceFiles)
          ..where((row) => row.id.equals(id) & row.scope.equals(scope)))
        .write(ResourceFilesCompanion(localPath: Value(next)));
    await (database.update(database.resources)
          ..where((row) => row.filePath.equals(previous.localPath)))
        .write(ResourcesCompanion(filePath: Value(next)));
  });

  Future<void> rebase(String previousScope) => database.transaction(() async {
    final old = await (database.select(
      database.resourceFiles,
    )..where((row) => row.scope.equals(previousScope))).get();
    for (final row in old) {
      await database
          .into(database.resourceFiles)
          .insert(row.copyWith(scope: scope), mode: InsertMode.insertOrIgnore);
    }
  });

  Future<void> completeCleanup(String projectId) => (database.delete(
    database.resourceCleanupJobs,
  )..where((row) => row.projectId.equals(projectId))).go().then((_) {});
}
