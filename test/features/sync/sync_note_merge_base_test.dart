import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/sync/data/drift_sync_store.dart';
import 'package:sync_plugin/sync_logic.dart';

void main() {
  late AppDatabase db;
  late DriftSyncStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = DriftSyncStore(db);
    await store.initialize('dataset', deviceId: 'local');
  });
  tearDown(() => db.close());

  SyncRevision revision(
    String id,
    List<String> parents, {
    String path = 'Plan.md',
  }) {
    final note = MarkdownSyncNote(path, id);
    return SyncRevision(
      id: id,
      deviceId: 'peer',
      entityId: note.id,
      entityType: 'note',
      schemaVersion: 5,
      parents: parents,
      payload: note.encode(),
    );
  }

  Future<void> receive(List<SyncRevision> revisions) => store.receive(
    SyncBatch(const SyncIdentity('dataset', 'peer'), 0, [
      for (final (index, revision) in revisions.indexed)
        SyncEntry(index + 1, revision),
    ]),
  );

  test(
    'finds the latest common note revision and rejects unrelated inputs',
    () async {
      await receive([
        revision('root', []),
        revision('base', ['root']),
        revision('left', ['base']),
        revision('right', ['base']),
        revision('other-note', [], path: 'Other.md'),
      ]);
      expect((await store.noteMergeBase({'left', 'right'}))?.id, 'base');
      expect(await store.noteMergeBase({'left', 'other-note'}), isNull);
      expect(await store.noteMergeBase({'left', 'unknown'}), isNull);
    },
  );

  test(
    'an ambiguous pair of common ancestors disables automatic merging',
    () async {
      await receive([
        revision('root', []),
        revision('branch-a', ['root']),
        revision('branch-b', ['root']),
        revision('left', ['branch-a', 'branch-b']),
        revision('right', ['branch-a', 'branch-b']),
      ]);
      expect(await store.noteMergeBase({'left', 'right'}), isNull);
    },
  );
}
