import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late ObsidianVault vault;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('pulse_note_folders_');
    vault = ObsidianVault(watchDirectory: (_) => const Stream.empty());
    await vault.openVault(root.path);
  });
  tearDown(() async {
    await vault.dispose();
    if (!p.isWithin(
      await Directory.systemTemp.resolveSymbolicLinks(),
      await root.resolveSymbolicLinks(),
    )) {
      throw StateError('Invalid test directory');
    }
    await root.delete(recursive: true);
  });
  String notesRoot() => p.join(root.path, 'Pulse', 'Notes');

  test('real nested and empty folders survive scanning and reopen', () async {
    final study = await vault.createNotesFolder(notesRoot(), 'Учёба');
    final nested = await vault.createNotesFolder(study, 'Микробиология');
    final empty = await vault.createNotesFolder(study, 'Пустая');
    final note = await vault.createNoteInFolder(nested, 'Лекция', '# Contents');
    expect(await File(note.absolutePath).readAsString(), '# Contents');
    expect(p.dirname(note.absolutePath), nested);
    expect(
      vault.graphMarkdownState.directories,
      containsAll([study, nested, empty]),
    );
    final external = Directory(p.join(notesRoot(), 'From Explorer'));
    await external.create();
    await vault.refresh();
    expect(vault.graphMarkdownState.directories, contains(external.path));
    await vault.openVault(root.path);
    expect(
      vault.graphMarkdownState.directories,
      containsAll([study, nested, empty, external.path]),
    );
    expect(vault.graphMarkdownState.notes.single.content, '# Contents');
  });

  test(
    'note names are scoped to their folder and moves never overwrite',
    () async {
      final folder = await vault.createNotesFolder(notesRoot(), 'Folder');
      final original = await vault.createNote('Same', 'root content');
      expect(await vault.noteTitleExistsInFolder(folder, 'Same'), isFalse);
      final other = await vault.createNoteInFolder(
        folder,
        'Same',
        'folder content',
      );
      expect(await vault.noteTitleExistsInFolder(folder, 'Same'), isTrue);
      await expectLater(
        vault.moveMarkdownNote(original.absolutePath, folder),
        throwsA(isA<MarkdownNoteNameConflict>()),
      );
      expect(await File(original.absolutePath).readAsString(), 'root content');
      expect(await File(other.absolutePath).readAsString(), 'folder content');
      final destination = await vault.createNotesFolder(
        notesRoot(),
        'Destination',
      );
      final moved = await vault.moveMarkdownNote(
        original.absolutePath,
        destination,
      );
      expect(moved, p.join(destination, 'Same.md'));
      expect(await File(original.absolutePath).exists(), isFalse);
      expect(await File(moved).readAsString(), 'root content');
      expect(vault.resolveNotePath(original.absolutePath), moved);
      expect(vault.graphMarkdownState.directories, contains(folder));
    },
  );

  test(
    'folder operations reject traversal, outside destinations and stale roots',
    () async {
      await vault.createNote('Original', 'keep');
      for (final name in [
        '..',
        '../outside',
        r'Folder\child',
        '.hidden',
        'bad:name',
      ]) {
        await expectLater(
          vault.createNotesFolder(notesRoot(), name),
          throwsArgumentError,
        );
      }
      final outside = await Directory(p.join(root.path, 'Outside')).create();
      await expectLater(
        vault.createNoteInFolder(outside.path, 'No', 'no'),
        throwsArgumentError,
      );
      final original = vault.graphMarkdownState.notes.single;
      await expectLater(
        vault.moveMarkdownNote(original.absolutePath, outside.path),
        throwsArgumentError,
      );
      expect(await File(original.absolutePath).readAsString(), 'keep');
      final creating = vault.createNotesFolder(notesRoot(), 'Stale');
      final checked = expectLater(creating, throwsStateError);
      await vault.openVault(root.path);
      await checked;
      expect(await Directory(p.join(notesRoot(), 'Stale')).exists(), isFalse);
    },
  );
}
