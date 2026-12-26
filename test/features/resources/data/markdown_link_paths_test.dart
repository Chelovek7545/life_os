import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

class _ConflictingFiles extends LocalVaultFiles {
  bool conflict = false;
  int replacements = 0;
  String? externallyEdited;
  @override
  Future<bool> replace(
    String path,
    String content, {
    required String? expected,
  }) async {
    if (conflict && content.contains('(Renamed.md)') && ++replacements == 2) {
      externallyEdited = path;
      await File(path).writeAsString('external edit');
      return false;
    }
    return super.replace(path, content, expected: expected);
  }
}

void main() {
  final root = p.absolute('Vault');
  final source = p.join(root, 'Notes', 'Source.md');
  final oldTarget = p.join(root, 'Notes', 'Target.md');
  final newTarget = p.join(root, 'Notes', 'Folder', 'Новое #1 (x) %.md');
  String rewrite(String text, {String? from, String? to, String? note}) =>
      rewriteLocalMarkdownLinks(
        text,
        notePath: note ?? source,
        previousPath: from ?? oldTarget,
        path: to ?? newTarget,
      ).text;

  test(
    'destinations, images and reference definitions keep labels, titles and URI suffixes',
    () {
      final address =
          'Folder/%D0%9D%D0%BE%D0%B2%D0%BE%D0%B5%20%231%20%28x%29%20%25.md';
      expect(
        rewrite(
          '[Original](Target.md#heading) ![image](Target.md "title")\n'
          '[ref]: <Target.md?mode=1#heading> "Title"\n[reference][ref]',
        ),
        '[Original]($address#heading) ![image]($address "title")\n'
        '[ref]: <$address?mode=1#heading> "Title"\n[reference][ref]',
      );
      expect(localMarkdownPath('$address?mode=1#heading', source), newTarget);
      final fileUri = p.toUri(oldTarget).toString();
      final updated = rewrite('[File]($fileUri#anchor)');
      expect(
        updated,
        contains(
          p
              .toUri(newTarget)
              .toString()
              .replaceAll('(', '%28')
              .replaceAll(')', '%29'),
        ),
      );
      expect(localMarkdownPath('$fileUri?mode=1#anchor', source), oldTarget);
    },
  );

  test(
    'moving the source rebases its outgoing paths and moving folders preserves internal links',
    () {
      final folder = p.join(root, 'Notes', 'Folder');
      expect(
        rewrite(
          '[t](Target.md) [self](Source.md#h) [web](https://a.com/Target.md)',
          from: source,
          to: p.join(folder, 'Source.md'),
        ),
        '[t](../Target.md) [self](Source.md#h) [web](https://a.com/Target.md)',
      );
      final parent = p.join(root, 'Notes');
      final moved = p.join(root, 'Research');
      expect(
        rewrite(
          '[t](Target.md) ![file](../Attachments/photo.png)',
          from: parent,
          to: moved,
        ),
        '[t](Target.md) ![file](../Attachments/photo.png)',
      );
      expect(
        rewrite(
          '[t](Notes/Target.md)',
          from: parent,
          to: moved,
          note: p.join(root, 'Index.md'),
        ),
        '[t](Research/Target.md)',
      );
    },
  );

  test(
    'YAML, code, comments, web and shared references remain byte-for-byte unchanged',
    () {
      const text =
          '---\nexample: "[t](Target.md)"\n---\n'
          '`[t](Target.md)`\n``[t](Target.md)``\n'
          '```markdown\n[t](Target.md)\n```\n'
          '~~~\n[t](Target.md)\n~~~\n'
          '    [t](Target.md)\n<!-- [t](Target.md) -->\n'
          '[web](https://example.com/Target.md) [shared](pulse-link:abc) [anchor](#Target.md)';
      expect(rewrite(text), text);
    },
  );

  test(
    'nested lists are rewritten, quoted code and malformed links are left alone',
    () {
      final next =
          'Folder/%D0%9D%D0%BE%D0%B2%D0%BE%D0%B5%20%231%20%28x%29%20%25.md';
      expect(
        rewrite(
          '- parent\n    - [t](Target.md)\n      [continued](Target.md)\n',
        ),
        '- parent\n    - [t]($next)\n      [continued]($next)\n',
      );
      const unchanged =
          '> ```\n> [t](Target.md)\n> ```\n[t](Target.md "unterminated)\n[t](Target.md\njust ](Target.md)';
      expect(rewrite(unchanged), unchanged);
    },
  );

  test(
    'rewrites encoded special characters once, observes path boundaries and maps selections',
    () {
      final text = '[target](Target.md) tail';
      final result = rewriteLocalMarkdownLinks(
        text,
        notePath: source,
        previousPath: oldTarget,
        path: newTarget,
      );
      expect(
        result.mapOffset(text.indexOf('tail')),
        result.text.indexOf('tail'),
      );
      expect(result.mapOffset(-1), -1);
      final again = rewrite(result.text, from: newTarget, to: oldTarget);
      expect(again, text);
      expect(rewrite('[similar](Target.md.bak)'), '[similar](Target.md.bak)');
      expect(rewrite('[malformed](bad%ZZ.md)'), '[malformed](bad%ZZ.md)');
    },
  );

  group('on-disk remapping', () {
    late Directory directory;
    late ObsidianVault vault;
    late _ConflictingFiles files;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp('pulse_link_paths_');
      files = _ConflictingFiles();
      vault = ObsidianVault(
        files: files,
        watchDirectory: (_) => const Stream.empty(),
      );
      await vault.openVault(directory.path);
    });
    tearDown(() async {
      await vault.dispose();
      await directory.delete(recursive: true);
    });

    test(
      'rename then move updates incoming/outgoing/self links and survives reopening',
      () async {
        final target = await vault.createNote(
          'Target',
          '[source](Source.md) [self](Target.md#h)',
        );
        final source = await vault.createNote(
          'Source',
          '[target](Target.md#h)',
        );
        final renamed = await vault.renameMarkdownNote(
          target.absolutePath,
          'Renamed',
        );
        final folder = await vault.createNotesFolder(
          p.dirname(renamed),
          'Research',
        );
        final moved = await vault.moveMarkdownNote(renamed, folder);
        expect(
          await File(source.absolutePath).readAsString(),
          '[target](Research/Renamed.md#h)',
        );
        expect(
          await File(moved).readAsString(),
          '[source](../Source.md) [self](Renamed.md#h)',
        );
        expect(
          vault.graphMarkdownState.notes
              .firstWhere((n) => n.title == 'Source')
              .content,
          '[target](Research/Renamed.md#h)',
        );
        await vault.openVault(directory.path);
        expect(
          await vault.readContent(source.absolutePath),
          '[target](Research/Renamed.md#h)',
        );
        expect(
          await vault.readContent(moved),
          '[source](../Source.md) [self](Renamed.md#h)',
        );
      },
    );

    test(
      'a save queued during rename does not restore obsolete incoming links',
      () async {
        final target = await vault.createNote('Target', 'body');
        final source = await vault.createNote('Source', '[t](Target.md)');
        final entered = Completer<void>();
        final gate = Completer<void>();
        final rename = vault.renameMarkdownNote(
          target.absolutePath,
          'Renamed',
          updateReferences: (_, _) async {
            entered.complete();
            await gate.future;
          },
        );
        await entered.future;
        final save = vault.writeContent(
          source.absolutePath,
          '[t](Target.md) edited',
        );
        gate.complete();
        await rename;
        await save;
        expect(
          await File(source.absolutePath).readAsString(),
          '[t](Renamed.md) edited',
        );
      },
    );

    test(
      'physical folder moves and attachment moves update Markdown without relying on watchers',
      () async {
        final note = await vault.createNote(
          'Source',
          '[photo](../Attachments/old.png)',
        );
        final notes = p.dirname(note.absolutePath);
        final folder = await vault.createNotesFolder(notes, 'Folder');
        final child = await vault.createNoteInFolder(
          folder,
          'Child',
          '[outside](../Source.md)',
        );
        await vault.writeContent(
          note.absolutePath,
          '[child](Folder/Child.md) [photo](../Attachments/old.png)',
        );
        final newFolder = p.normalize(p.join(folder, '..', 'Renamed'));
        await Directory(folder).rename(newFolder);
        await vault.remapNoteReferences(folder, p.normalize(newFolder));
        expect(
          await File(note.absolutePath).readAsString(),
          '[child](Renamed/Child.md) [photo](../Attachments/old.png)',
        );
        expect(
          await File(
            p.join(newFolder, p.basename(child.absolutePath)),
          ).readAsString(),
          '[outside](../Source.md)',
        );
        final previous = p.join(p.dirname(notes), 'Attachments', 'old.png');
        final next = p.join(
          p.dirname(notes),
          'Attachments',
          'Images',
          'new.png',
        );
        await vault.remapNoteReferences(previous, next);
        expect(
          await File(note.absolutePath).readAsString(),
          '[child](Renamed/Child.md) [photo](../Attachments/Images/new.png)',
        );
      },
    );

    test(
      'later rename failure restores edited referring notes without losing external edits',
      () async {
        final target = await vault.createNote('Target', 'original');
        final source = await vault.createNote('Source', '[t](Target.md)');
        await expectLater(
          vault.renameMarkdownNote(
            target.absolutePath,
            'New',
            updateReferences: (_, _) async {
              throw StateError('failed callback');
            },
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(
          await File(source.absolutePath).readAsString(),
          '[t](Target.md)',
        );
        expect(await File(target.absolutePath).readAsString(), 'original');
      },
    );

    test(
      'a referring-file CAS conflict restores earlier updates and preserves the external version',
      () async {
        final target = await vault.createNote('Target', 'body');
        final a = await vault.createNote('A', '[t](Target.md)');
        final b = await vault.createNote('B', '[t](Target.md)');
        files.conflict = true;
        await expectLater(
          vault.renameMarkdownNote(target.absolutePath, 'Renamed'),
          throwsA(isA<FileSystemException>()),
        );
        for (final note in [a, b]) {
          expect(
            await File(note.absolutePath).readAsString(),
            note.absolutePath == files.externallyEdited
                ? 'external edit'
                : '[t](Target.md)',
          );
        }
        expect(await File(target.absolutePath).readAsString(), 'body');
        expect(vault.resolveNotePath(target.absolutePath), target.absolutePath);
      },
    );
  });
}
