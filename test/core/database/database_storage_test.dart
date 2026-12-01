import 'dart:io';

import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/features/sync/data/drift_sync_store.dart';
import 'package:life_os/features/tasks/data/tasks_dao.dart';
import 'package:life_os/features/tasks/data/tasks_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tasks_api/tasks_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory documents;
  late Directory destination;
  late DatabaseStorage storage;

  Future<DatabaseStorage> prepare({String? existingPath}) =>
      DatabaseStorage.prepare(
        defaultDirectory: documents,
        existingPath: existingPath,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('pulse-database-location-');
    documents = await Directory(p.join(root.path, 'Documents')).create();
    destination = await Directory(p.join(root.path, "База 'Pulse'")).create();
    storage = await prepare();
  });

  tearDown(() async {
    if (!p.isWithin(
      await Directory.systemTemp.resolveSymbolicLinks(),
      await root.resolveSymbolicLinks(),
    )) {
      throw StateError('Invalid temporary path');
    }
    await root.delete(recursive: true);
  });

  test(
    'next launch copies the latest SQLite data and uses the new path',
    () async {
      final original = storage.open();
      addTearDown(original.close);
      await original.customSelect('PRAGMA journal_mode = WAL').get();
      await original.customStatement('PRAGMA wal_autocheckpoint = 0');
      final journal = DriftSyncStore(original);
      await journal.initialize('sqlite-location-test');
      final identity = (await journal.existingIdentity())!;
      final tasks = TasksRepository(TasksDao(original, journal: journal));
      await storage.schedule(destination.path);
      expect(storage.activePath, p.join(documents.path, databaseFileName));
      expect(await destination.list().toList(), isEmpty);
      final lateTask = Task.blank().copyWith(
        title: 'Записано перед перезапуском',
      );
      await tasks.addTask(lateTask);
      expect(await File('${storage.activePath}-wal').length(), greaterThan(0));

      final moved = await prepare();
      expect(moved.moveError, isNull);
      expect(moved.pendingDirectory, isNull);
      expect(
        moved.activePath,
        p.join(await destination.resolveSymbolicLinks(), databaseFileName),
      );
      expect((await prepare()).activePath, moved.activePath);

      final app = DependencyContainer(
        databaseStorage: moved,
        defaultGraphRoot: () async => p.join(root.path, 'Graph'),
        enableSync: false,
        enableTelegram: false,
        enableObsidian: false,
      );
      addTearDown(app.dispose);
      await app.init();
      expect(
        app.ui.settings.map((setting) => setting.id),
        contains('database.storage.settings'),
      );
      expect(
        (await app.tasksRepository.getById(lateTask.id))?.title,
        lateTask.title,
      );
      expect(
        (await app.taskSyncStore.existingIdentity())?.deviceId,
        identity.deviceId,
      );
      expect((await app.taskSyncStore.readFeed()).entries, hasLength(1));

      final newTask = Task.blank();
      await app.tasksRepository.addTask(newTask);
      expect(await tasks.getById(newTask.id), isNull);
      expect(await tasks.getById(lateTask.id), isNotNull);
    },
  );

  test('existing databases stay intact when selecting their folder', () async {
    final source = storage.open();
    try {
      await source.select(source.tasks).get();
    } finally {
      await source.close();
    }
    final existing = File(p.join(destination.path, databaseFileName));
    await existing.writeAsString('old database');
    final conflict = (await storage.folderConflict(destination.path))!;
    expect(conflict.copyFileName, 'tasks-2.sqlite');
    await expectLater(
      storage.schedule(destination.path),
      throwsA(isA<FileSystemException>()),
    );
    await storage.schedule(
      destination.path,
      conflict: conflict,
      action: DatabaseFolderAction.copy,
    );

    final moved = await prepare();
    expect(moved.moveError, isNull);
    expect(moved.activePath, isNot(existing.path));
    expect(
      p.dirname(moved.activePath),
      await destination.resolveSymbolicLinks(),
    );
    expect(p.basename(moved.activePath), conflict.copyFileName);
    expect(await existing.readAsString(), 'old database');

    final defaultConflict = (await moved.folderConflict(documents.path))!;
    await moved.schedule(
      documents.path,
      conflict: defaultConflict,
      action: DatabaseFolderAction.copy,
    );
    final restored = await prepare();
    expect(restored.moveError, isNull);
    expect(
      p.dirname(restored.activePath),
      await documents.resolveSymbolicLinks(),
    );
    expect(restored.activePath, isNot(storage.activePath));
    expect(await File(storage.activePath).exists(), isTrue);
  });

  for (final action in [
    DatabaseFolderAction.replace,
    DatabaseFolderAction.useExisting,
  ]) {
    test(
      '${action.name} selects the right data when returning to default',
      () async {
        final defaultPath = storage.activePath;
        final oldTask = Task.blank();
        final latestTask = Task.blank();
        final original = storage.open();
        try {
          await TasksRepository(TasksDao(original)).addTask(oldTask);
        } finally {
          await original.close();
        }
        await storage.schedule(destination.path);
        final moved = await prepare();
        final current = moved.open();
        try {
          await TasksRepository(TasksDao(current)).addTask(latestTask);
        } finally {
          await current.close();
        }
        final conflict = (await moved.folderConflict(documents.path))!;
        expect(conflict.canReplace, isTrue);
        expect(conflict.canImport, isTrue);
        await moved.schedule(
          documents.path,
          conflict: conflict,
          action: action,
        );
        expect(moved.pendingPath, defaultPath);

        final restored = await prepare();
        expect(restored.moveError, isNull);
        expect(restored.activePath, defaultPath);
        final database = restored.open();
        try {
          final tasks = TasksRepository(TasksDao(database));
          expect(await tasks.getById(oldTask.id), isNotNull);
          expect(
            await tasks.getById(latestTask.id),
            action == DatabaseFolderAction.replace ? isNotNull : isNull,
          );
        } finally {
          await database.close();
        }
        expect(await File(moved.activePath).exists(), isTrue);
        expect(
          await documents.list().map((item) => p.basename(item.path)).toList(),
          [databaseFileName],
        );
      },
    );
  }

  test('replacement leaves a changed destination untouched', () async {
    final source = storage.open();
    try {
      await source.select(source.tasks).get();
    } finally {
      await source.close();
    }
    final existing = File(p.join(destination.path, databaseFileName));
    await existing.writeAsString('old file');
    final conflict = (await storage.folderConflict(destination.path))!;
    await storage.schedule(
      destination.path,
      conflict: conflict,
      action: DatabaseFolderAction.replace,
    );
    await existing.writeAsString('updated since the user confirmed');

    final restarted = await prepare();
    expect(restarted.activePath, storage.activePath);
    expect(restarted.moveError, contains('Файл изменился'));
    expect(await existing.readAsString(), 'updated since the user confirmed');
  });

  test('a rejected import leaves the current database available', () async {
    final source = storage.open();
    final task = Task.blank();
    try {
      await TasksRepository(TasksDao(source)).addTask(task);
    } finally {
      await source.close();
    }
    final existing = File(p.join(destination.path, databaseFileName));
    final invalid = List.filled(150, 'x').join();
    await existing.writeAsString(invalid);
    final conflict = (await storage.folderConflict(destination.path))!;
    await storage.schedule(
      destination.path,
      conflict: conflict,
      action: DatabaseFolderAction.useExisting,
    );
    final restarted = await prepare();
    expect(restarted.moveError, isNotNull);
    expect(restarted.activePath, storage.activePath);
    expect(await existing.readAsString(), invalid);
    final database = restarted.open();
    try {
      expect(
        await TasksRepository(TasksDao(database)).getById(task.id),
        isNotNull,
      );
    } finally {
      await database.close();
    }
  });

  test(
    'a missing destination keeps the original data and transfer can be cancelled',
    () async {
      final original = storage.open();
      final task = Task.blank();
      try {
        await TasksRepository(TasksDao(original)).addTask(task);
      } finally {
        await original.close();
      }
      await storage.schedule(destination.path);
      await destination.delete();
      final failed = await prepare();
      expect(failed.moveError, isNotNull);
      expect(failed.pendingDirectory, isNotNull);
      expect(failed.activePath, storage.activePath);
      final database = failed.open();
      try {
        expect(
          await TasksRepository(TasksDao(database)).getById(task.id),
          isNotNull,
        );
      } finally {
        await database.close();
      }
      await failed.schedule(null);
      expect((await prepare()).pendingDirectory, isNull);
    },
  );

  test(
    'a missing active database can be recovered from its new location',
    () async {
      final original = storage.open();
      final task = Task.blank().copyWith(title: 'В перенесённой базе');
      try {
        await TasksRepository(TasksDao(original)).addTask(task);
        await storage.rememberOpenedPath();
      } finally {
        await original.close();
      }
      await storage.schedule(destination.path);
      final relocated = await File(
        storage.activePath,
      ).rename(p.join(root.path, 'recovered.sqlite'));
      await expectLater(prepare(), throwsA(isA<DatabaseFileUnavailable>()));
      expect(await File(storage.activePath).exists(), isFalse);

      final recovered = await prepare(existingPath: relocated.path);
      final database = recovered.open();
      try {
        expect(
          (await TasksRepository(TasksDao(database)).getById(task.id))?.title,
          task.title,
        );
        await expectLater(prepare(), throwsA(isA<DatabaseFileUnavailable>()));
        await recovered.rememberOpenedPath();
      } finally {
        await database.close();
      }
      final restarted = await prepare();
      expect(restarted.activePath, relocated.path);
      expect(restarted.pendingDirectory, isNull);
      expect(await destination.list().toList(), isEmpty);
    },
  );

  test('recovery rejects a SQLite database from another app', () async {
    final original = storage.open();
    try {
      await original.select(original.tasks).get();
      await storage.rememberOpenedPath();
    } finally {
      await original.close();
    }
    final foreignPath = p.join(root.path, 'another-app.sqlite');
    final foreign = AppDatabase(
      NativeDatabase(File(foreignPath), enableMigrations: false),
    );
    try {
      await foreign.customStatement('CREATE TABLE records (id INTEGER)');
      await foreign.customStatement('PRAGMA user_version = 1');
    } finally {
      await foreign.close();
    }
    final recovered = await prepare(existingPath: foreignPath);
    final database = recovered.open();
    try {
      await expectLater(
        database.select(database.tasks).get(),
        throwsA(
          isA<DriftRemoteException>().having(
            (error) => error.remoteCause,
            'cause',
            isA<DatabaseFileUnavailable>(),
          ),
        ),
      );
    } finally {
      await database.close();
    }
    expect((await prepare()).activePath, storage.activePath);
  });
}
