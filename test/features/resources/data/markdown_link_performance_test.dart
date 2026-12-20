import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

class _CountingFiles extends LocalVaultFiles {
  final reads = <String, int>{};
  var listings = 0;
  @override
  Future<String?> read(String path) {
    reads.update(
      p.normalize(path).toLowerCase(),
      (value) => value + 1,
      ifAbsent: () => 1,
    );
    return super.read(path);
  }

  @override
  Future<List<VaultEntry>> list(String path) {
    listings++;
    return super.list(path);
  }

  void reset() {
    reads.clear();
    listings = 0;
  }
}

void main() {
  late Directory root;
  late ObsidianVault vault;
  late _CountingFiles files;
  final watchers = <String, StreamController<FileSystemEvent>>{};
  late String notes;
  String note(String name) => p.join(notes, '$name.md');
  Future<void> modify(String path, String content) async {
    await File(path).writeAsString(content);
    watchers[p.dirname(path)]!.add(FileSystemModifyEvent(path, false, true));
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pulse_link_performance_');
    notes = p.join(root.path, 'Pulse', 'Notes');
    await Directory(notes).create(recursive: true);
    await Future.wait([
      for (var index = 0; index < 250; index++)
        File(note('Unrelated-$index')).writeAsString('# Unrelated note $index'),
      File(note('Reference')).writeAsString('[Image](../Attachments/old.png)'),
    ]);
    files = _CountingFiles();
    vault = ObsidianVault(
      files: files,
      watchDirectory: (directory) => watchers
          .putIfAbsent(
            directory.path,
            () => StreamController<FileSystemEvent>.broadcast(sync: true),
          )
          .stream,
    );
    await vault.openVault(root.path);
    files.reset();
  });
  tearDown(() async {
    await vault.dispose();
    for (final watcher in watchers.values) {
      await watcher.close();
    }
    watchers.clear();
    await root.delete(recursive: true);
  });

  test(
    'moves read only referrers, including an external link added immediately before moving',
    () async {
      String image(String name) =>
          p.join(root.path, 'Pulse', 'Attachments', name);
      await vault.remapNoteReferences(image('old.png'), image('next.png'));
      expect(
        files.listings,
        0,
        reason:
            'Moving an attachment must not enumerate the entire vault again.',
      );
      expect(files.reads.keys, everyElement(endsWith('reference.md')));
      expect(
        await File(note('Reference')).readAsString(),
        '[Image](../Attachments/next.png)',
      );

      await modify(note('Unrelated-12'), '[External](../Attachments/next.png)');
      files.reset();
      await vault.remapNoteReferences(image('next.png'), image('final.png'));
      expect(files.listings, 0);
      expect(
        files.reads.keys,
        unorderedEquals([
          note('Reference').toLowerCase(),
          note('Unrelated-12').toLowerCase(),
        ]),
      );
      expect(
        await File(note('Reference')).readAsString(),
        '[Image](../Attachments/final.png)',
      );
      expect(
        await File(note('Unrelated-12')).readAsString(),
        '[External](../Attachments/final.png)',
      );
    },
  );

  test(
    'watcher refresh reads changed notes without scanning unrelated folders and preserves filename case',
    () async {
      final updated = vault.watch().firstWhere(
        (state) => state.notes.any(
          (n) =>
              p.equals(n.absolutePath, note('Unrelated-12')) &&
              n.content == 'External change',
        ),
      );
      await modify(note('Unrelated-12'), 'External change');
      final state = await updated.timeout(const Duration(seconds: 5));
      expect(
        state.notes
            .firstWhere((n) => p.equals(n.absolutePath, note('Unrelated-12')))
            .title,
        'Unrelated-12',
      );
      expect(files.listings, 0);
      expect(files.reads.keys, [note('Unrelated-12').toLowerCase()]);
    },
  );

  test(
    'source moves rebase outgoing paths without rereading 250 unrelated notes',
    () async {
      final folder = await vault.createNotesFolder(notes, 'Folder');
      files.reset();
      final path = await vault.moveMarkdownNote(note('Reference'), folder);
      expect(
        await File(path).readAsString(),
        '[Image](../../Attachments/old.png)',
      );
      expect(files.listings, 0);
      expect(files.reads.keys, everyElement(endsWith('reference.md')));
    },
  );
}
