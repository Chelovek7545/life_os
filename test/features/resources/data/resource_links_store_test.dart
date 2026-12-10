import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/resources/data/resource_links_store.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

Future<void> addProject(AppDatabase db, String id) => db
    .into(db.projects)
    .insert(
      ProjectsCompanion.insert(
        id: id,
        name: id,
        description: '',
        color: '#ff5500',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    )
    .then((_) {});

void main() {
  late AppDatabase db;
  late ResourceLinksStore store;
  late String root;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    root = p.join(Directory.systemTemp.path, 'pulse-resources-test');
    store = ResourceLinksStore(db, rootPath: () => root);
    await addProject(db, 'p1');
    await addProject(db, 'p2');
  });
  tearDown(() => db.close());

  test('four fields, one physical file, independent project links', () async {
    final columns = await db.customSelect('PRAGMA table_info(resources)').get();
    expect(columns.map((c) => c.read<String>('name')).toSet(), {
      'entity_id',
      'entity_type',
      'file_type',
      'file_path',
    });
    final file = await store.register(
      p.join(root, 'Attachments', 'photo.png'),
      ResourceFileType.image,
    );
    await store.attach('p1', file);
    await store.attach('p2', file);
    await store.attach('p1', file);
    expect(await store.links(), hasLength(2));
    expect(await store.files(), hasLength(1));
    await store.detach('p1', file.localPath);
    expect((await store.links()).single.entityId, 'p2');
    expect((await store.files()).single.id, file.id);
  });

  test(
    'project deletion only removes its links and queues file metadata cleanup',
    () async {
      final file = await store.register(
        p.join(root, 'Attachments', 'a.csv'),
        ResourceFileType.table,
      );
      await store.attach('p1', file);
      await store.attach('p2', file);
      await (db.delete(db.projects)..where((p) => p.id.equals('p1'))).go();
      expect((await store.links()).single.entityId, 'p2');
      expect(await store.files(), hasLength(1));
      expect(
        (await db.select(db.resourceCleanupJobs).get()).single.projectId,
        'p1',
      );
      await store.completeCleanup('p1');
      expect(await db.select(db.resourceCleanupJobs).get(), isEmpty);
    },
  );

  test(
    'file identities survive rebinding and root changes; a copy has its own identity',
    () async {
      final first = await store.register(
        p.join(root, 'Attachments', 'a.csv'),
        ResourceFileType.table,
      );
      expect(
        (await store.register(
          p.join(root, 'Attachments', 'a.csv'),
          ResourceFileType.table,
        )).id,
        first.id,
      );
      final copy = await store.register(
        p.join(root, 'Attachments', 'copy.csv'),
        ResourceFileType.table,
      );
      expect(copy.id, isNot(first.id));
      await store.attach('p1', first);
      await store.attach('p2', first);
      await store.rebind(first.id, p.join(root, 'Attachments', 'renamed.csv'));
      expect((await store.links()).map((l) => l.filePath).toSet(), {
        'Attachments/renamed.csv',
      });
      final previous = root;
      root = p.join(Directory.systemTemp.path, 'pulse-other-test');
      await store.rebase(previous);
      expect(
        (await store.file(first.id))!.localPath,
        'Attachments/renamed.csv',
      );
      expect(
        store.resolvePath('Attachments/renamed.csv'),
        p.join(root, 'Attachments', 'renamed.csv'),
      );
    },
  );

  test('attachment validates project existence', () async {
    final file = await store.register(
      p.join(root, 'Attachments', 'a.csv'),
      ResourceFileType.table,
    );
    await expectLater(store.attach('missing', file), throwsStateError);
    expect(await store.links(), isEmpty);
  });

  test('normalized Windows paths refer to the same registered file', () async {
    if (!Platform.isWindows) return;
    final first = await store.register(
      p.join(root, 'Attachments', 'Photo.png'),
      ResourceFileType.image,
    );
    final alias = await store.register(
      p.join(root, 'Attachments', 'photo.PNG'),
      ResourceFileType.image,
    );
    expect(alias.id, first.id);
    expect(await store.files(), hasLength(1));
  });
}
