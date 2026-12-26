import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/core/database/database_backups.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

class _FailAfterUpgrade extends AppDatabase {
  _FailAfterUpgrade(File file, DatabaseBackups archive)
    : super(NativeDatabase(file), archive);
  @override
  Future<void> checkIntegrity() async {
    await super.checkIntegrity();
    throw StateError('Test failure after schema changes');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late DatabaseStorage storage;
  late File file;
  late DatabaseBackups archive;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('pulse-snapshot-');
    storage = await DatabaseStorage.prepare(defaultDirectory: root);
    file = File(storage.activePath);
    archive = storage.backups;
    final db = storage.open();
    try {
      await db.customStatement('CREATE TABLE backup_probe(value TEXT)');
      await db.customStatement("INSERT INTO backup_probe VALUES ('before')");
    } finally {
      await db.close();
    }
    await storage.rememberOpenedPath();
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  void raw(String path, void Function(Database) run) {
    final db = sqlite3.open(path, mode: OpenMode.readWrite);
    try {
      run(db);
    } finally {
      db.close();
    }
  }

  void legacy() => raw(file.path, (db) {
    db.execute('DROP TRIGGER resources_after_project_delete');
    db.execute('DROP TABLE resource_cleanup_jobs');
    db.execute('DROP TABLE resource_files');
    db.execute('DROP TABLE resources');
    db.userVersion = 18;
  });
  void expectOld(String path) => raw(path, (db) {
    expect(db.userVersion, 18);
    expect(
      db.select("SELECT name FROM sqlite_master WHERE name='resources'"),
      isEmpty,
    );
    expect(
      db.select('SELECT value FROM backup_probe').single['value'],
      'before',
    );
  });
  Future<void> open(AppDatabase db) async {
    try {
      await db.customSelect('SELECT 1').get();
    } finally {
      await db.close();
    }
  }

  Future<DatabaseStorage> restart({Future<void> Function()? pause}) =>
      DatabaseStorage.prepare(
        defaultDirectory: root,
        pauseSync: pause ?? () async {},
      );

  test(
    'only an actual upgrade snapshots the exact old schema, which can be restored',
    () async {
      await open(storage.open());
      expect(await archive.list(), isEmpty);
      legacy();
      await open(storage.open());
      final snapshot = (await archive.list()).single;
      expect(snapshot.kind, BackupKind.migration);
      expectOld(snapshot.path);
      raw(file.path, (db) => expect(db.userVersion, databaseSchemaVersion));
      await open(storage.open());
      expect(await archive.list(), hasLength(1));
      await storage.scheduleRestore(snapshot.path);
      final restored = await restart();
      raw(
        restored.activePath,
        (db) => expect(db.userVersion, databaseSchemaVersion),
      );
      expectOld(snapshot.path);
    },
  );

  test(
    'an unavailable destination prevents any change to schema or version',
    () async {
      legacy();
      final dir = await Directory(p.join(root.path, 'offline')).create();
      await archive.useRoot(dir.path);
      await dir.delete(recursive: true);
      await expectLater(
        open(storage.open()),
        throwsA(
          isA<Object>().having(
            DatabaseStorage.causeOf,
            'cause',
            isA<MigrationFailure>().having(
              (e) => e.backupReady,
              'backupReady',
              false,
            ),
          ),
        ),
      );
      expectOld(file.path);
      await archive.useRoot(root.path);
      await open(storage.open());
      expectOld((await archive.list()).single.path);
    },
  );

  test(
    'migration rollback keeps a durable copy without duplicates on retry',
    () async {
      legacy();
      for (var i = 0; i < 2; i++) {
        await expectLater(
          open(_FailAfterUpgrade(file, archive)),
          throwsA(
            isA<MigrationFailure>().having(
              (e) => e.backupReady,
              'backupReady',
              true,
            ),
          ),
        );
        expectOld(file.path);
        expectOld((await archive.list()).single.path);
      }
      final recovery = await DatabaseStorage.forRecovery(
        defaultDirectory: root,
      );
      await recovery.scheduleRestore(
        (await recovery.backups.list()).single.path,
      );
      final restored = await restart();
      expectOld(file.path);
      expect(restored.activePath, isNot(file.path));
      await open(restored.open());
    },
  );

  test(
    'WAL changes survive, restore is one-shot and preserves the previous database',
    () async {
      final writer = sqlite3.open(file.path);
      late DatabaseBackup selected;
      try {
        writer.execute('PRAGMA journal_mode=WAL');
        writer.execute("UPDATE backup_probe SET value='wal'");
        selected = await archive.create(BackupKind.manual);
        await storage.scheduleRestore(selected.path);
        writer.execute("UPDATE backup_probe SET value='latest'");
      } finally {
        writer.close();
      }
      var paused = 0;
      final restored = await restart(
        pause: () async {
          paused++;
        },
      );
      final again = await restart(
        pause: () async {
          paused++;
        },
      );
      expect(paused, 1);
      expect(again.pendingRestore, isNull);
      expect(again.activePath, restored.activePath);
      expect(restored.activePath, isNot(file.path));
      final entries = await again.backups.list();
      expect(entries, hasLength(2));
      final safety = entries.firstWhere((e) => e.kind == BackupKind.recovery);
      for (final path in [safety.path, file.path]) {
        raw(
          path,
          (db) => expect(
            db.select('SELECT value FROM backup_probe').single['value'],
            'latest',
          ),
        );
      }
      raw(
        again.activePath,
        (db) => expect(
          db.select('SELECT value FROM backup_probe').single['value'],
          'wal',
        ),
      );
    },
  );

  test(
    'a corrupt copy or failure to pause sync cannot replace active data',
    () async {
      final manual = await archive.create(BackupKind.manual);
      await storage.scheduleRestore(manual.path);
      await expectLater(
        restart(
          pause: () async {
            throw StateError('sync');
          },
        ),
        throwsStateError,
      );
      expect((await restart()).activePath, file.path);
      await storage.scheduleRestore(manual.path);
      await File(manual.path).writeAsString('changed');
      await expectLater(restart(), throwsA(anything));
      expect((await restart()).activePath, file.path);
      expect(
        await root
            .list()
            .where((e) => p.basename(e.path).startsWith('tasks-restored-'))
            .isEmpty,
        isTrue,
      );
    },
  );

  test(
    'recovery is possible even if the previous database cannot be opened',
    () async {
      final manual = await archive.create(BackupKind.manual);
      await file.writeAsBytes(List.filled(500, 1));
      final recovery = await DatabaseStorage.forRecovery(
        defaultDirectory: root,
      );
      await recovery.scheduleRestore(manual.path);
      final restored = await restart();
      await open(restored.open());
      expect(await file.length(), 500);
      expect(restored.activePath, isNot(file.path));
    },
  );

  test(
    'history rotates only automatic copies and remembers previous folders',
    () async {
      final keep = await archive.create(BackupKind.manual);
      final other = await Directory(
        p.join(root.path, "Копии 'Pulse'"),
      ).create();
      await archive.useRoot(other.path);
      for (var i = 0; i < 7; i++) {
        await archive.create(BackupKind.recovery);
      }
      final entries = await (await restart()).backups.list();
      expect(entries.where((e) => e.kind == BackupKind.recovery), hasLength(5));
      expect(entries.last.path, keep.path);
      await expectLater(
        archive.delete(file.path),
        throwsA(isA<FileSystemException>()),
      );
      await archive.delete(keep.path);
      expect(await File(keep.path).exists(), isFalse);
      expect(await file.exists(), isTrue);
    },
  );

  test('restore can be cancelled and cannot conflict with a move', () async {
    final manual = await archive.create(BackupKind.manual);
    final other = await Directory(p.join(root.path, 'other')).create();
    await storage.scheduleRestore(manual.path);
    await expectLater(storage.schedule(other.path), throwsStateError);
    await storage.scheduleRestore(null);
    expect((await restart()).activePath, file.path);
    await storage.schedule(other.path);
    await expectLater(storage.scheduleRestore(manual.path), throwsStateError);
  });

  test(
    'relocation retains history and a managed snapshot cannot be opened for writes',
    () async {
      final snapshot = await archive.create(BackupKind.manual);
      final other = await Directory(p.join(root.path, 'moved')).create();
      await storage.schedule(other.path);
      final moved = await restart();
      expect(moved.moveError, isNull);
      expect(moved.activePath, isNot(file.path));
      expect((await moved.backups.list()).single.path, snapshot.path);
      await expectLater(
        DatabaseStorage.prepare(
          defaultDirectory: root,
          existingPath: snapshot.path,
        ),
        throwsA(isA<DatabaseFileUnavailable>()),
      );
      expect((await restart()).activePath, moved.activePath);
    },
  );

  test(
    'a newer schema is never migrated, and a missing source can be recovered',
    () async {
      final snapshot = await archive.create(BackupKind.manual);
      raw(file.path, (db) => db.userVersion = databaseSchemaVersion + 1);
      await expectLater(
        open(storage.open()),
        throwsA(
          isA<Object>().having(DatabaseStorage.causeOf, 'cause', isStateError),
        ),
      );
      raw(file.path, (db) => expect(db.userVersion, databaseSchemaVersion + 1));
      expect(await archive.list(), hasLength(1));
      await file.delete();
      await expectLater(restart(), throwsA(isA<DatabaseFileUnavailable>()));
      final recovery = await DatabaseStorage.forRecovery(
        defaultDirectory: root,
      );
      await recovery.scheduleRestore(snapshot.path);
      final restored = await restart();
      await open(restored.open());
      expect(await file.exists(), isFalse);
      expect(restored.activePath, isNot(file.path));
    },
  );
}
