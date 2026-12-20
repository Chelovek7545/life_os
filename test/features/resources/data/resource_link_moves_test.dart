import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporary;
  late GraphStorageRepository storage;
  late ValueNotifier<GraphStorageTarget> target;
  late ValueNotifier<VaultFolders> folders;
  ObsidianVault? obsidian;
  var fail = false;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('pulse_resource_links_');
    fail = false;
    target = ValueNotifier(
      GraphStorageTarget(
        mode: GraphStorageMode.local,
        localPath: p.join(temporary.path, 'Pulse'),
      ),
    );
    folders = ValueNotifier(const VaultFolders());
  });
  tearDown(() async {
    await storage.dispose();
    await obsidian?.dispose();
    obsidian = null;
    target.dispose();
    folders.dispose();
    await temporary.delete(recursive: true);
  });
  Future<void> start({bool overlap = false}) async {
    if (overlap) {
      obsidian = ObsidianVault(watchDirectory: (_) => const Stream.empty());
      await obsidian!.openVault(temporary.path);
    }
    storage = GraphStorageRepository(
      target: target,
      vaultFolders: folders,
      beforeSwitch: () async {},
      obsidian: obsidian,
      onResourceFolderMoved: (_, _) async {
        if (fail) throw StateError('callback failure');
      },
    );
    await storage.start();
  }

  test(
    'renaming a real Notes folder updates Markdown and .link associations, rollback preserves originals',
    () async {
      await start();
      final outside = await storage.createNote(
        'Index',
        '[Child](Research/Child.md)',
      );
      final folder = await storage.createNotesFolder(
        p.dirname(outside.absolutePath),
        'Research',
      );
      final child = await storage.createNoteInFolder(
        folder,
        'Child',
        '[Index](../Index.md) [self](Child.md)',
      );
      await storage.refreshLinks();
      await storage.createLink(
        storage.linksState.rootPath,
        LinkMetadata(
          url: 'https://example.com',
          title: 'Link',
          notes: ['Research/Child.md'],
        ),
      );
      fail = true;
      await expectLater(
        storage.renameResourceFolder(
          ResourceFolderKind.notes,
          folder,
          'Failed',
        ),
        throwsStateError,
      );
      expect(
        await File(outside.absolutePath).readAsString(),
        '[Child](Research/Child.md)',
      );
      expect(
        await File(child.absolutePath).readAsString(),
        '[Index](../Index.md) [self](Child.md)',
      );
      fail = false;
      final next = await storage.renameResourceFolder(
        ResourceFolderKind.notes,
        folder,
        'Renamed',
      );
      expect(
        await File(outside.absolutePath).readAsString(),
        '[Child](Renamed/Child.md)',
      );
      expect(
        await File(p.join(next, 'Child.md')).readAsString(),
        '[Index](../Index.md) [self](Child.md)',
      );
      expect(storage.linksState.links.single.metadata!.notes, [
        'Renamed/Child.md',
      ]);
    },
  );

  test(
    'overlapping Pulse and Obsidian roots rebase a moved note exactly once',
    () async {
      await start(overlap: true);
      final note = await storage.createNote('Source', '[Target](Target.md)');
      await storage.createNote('Target', '[Source](Source.md)');
      final folder = await storage.createNotesFolder(
        p.dirname(note.absolutePath),
        'Research',
      );
      final path = await storage.moveMarkdownNote(note.absolutePath, folder);
      expect(await File(path).readAsString(), '[Target](../Target.md)');
      expect(
        await File(
          p.join(p.dirname(note.absolutePath), 'Target.md'),
        ).readAsString(),
        '[Source](Research/Source.md)',
      );
    },
  );
}
