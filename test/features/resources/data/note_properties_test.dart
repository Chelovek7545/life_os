import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'properties and project links survive saving and reopening real Markdown',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'pulse_note_properties_',
      );
      final vault = ObsidianVault(watchDirectory: (_) => const Stream.empty());
      try {
        await vault.openVault(root.path);
        final note = await vault.createNote('Linked', '# Body');
        final tagged = NoteProperties.parse(note.content).withTags(['study']);
        final linked = NoteProperties.parse(tagged).withProjects(['stable-id']);
        await vault.writeContent(note.absolutePath, linked);
        expect(await File(note.absolutePath).readAsString(), linked);
        await vault.openVault(root.path);
        final index = NotePropertiesIndex()
          ..replace(vault.graphMarkdownState.notes);
        final restored = index.forProject('stable-id').single;
        expect(index.properties(restored).tags, ['study']);
        expect(index.properties(restored).body, '# Body');
      } finally {
        await vault.dispose();
        final resolved = await root.resolveSymbolicLinks();
        if (!p.isWithin(
          await Directory.systemTemp.resolveSymbolicLinks(),
          resolved,
        )) {
          throw StateError('Invalid test directory');
        }
        await Directory(resolved).delete(recursive: true);
      }
    },
  );
  test('plain notes gain portable properties without changing their body', () {
    const body = '# Title\n\nText with --- in the body\n';
    final tagged = NoteProperties.parse(
      body,
    ).withTags(['obsidian', 'заметки', 'obsidian']);
    final linked = NoteProperties.parse(tagged).withProjects(['project-id']);
    final result = NoteProperties.parse(linked);
    expect(result.tags, ['obsidian', 'заметки']);
    expect(result.projects, ['project-id']);
    expect(result.body, body);
  });

  test('editing properties retains unknown fields, comments, and CRLF body', () {
    const source =
        '\uFEFF---\r\n# Keep this comment\r\nrating: 4.5\r\ncustom:\r\n  nested: true\r\ntags: [old] # Tag comment\r\nprojects:\r\n  - first\r\n---\r\n# Body\r\n';
    final tags = NoteProperties.parse(
      source,
    ).withTags(['новый', 'yes', 'a: b']);
    final updated = NoteProperties.parse(
      tags,
    ).withProjects(['second', 'third']);
    final result = NoteProperties.parse(updated);
    expect(result.error, isNull);
    expect(updated, contains('# Keep this comment'));
    expect(updated, contains('# Tag comment'));
    expect(updated, contains('rating: 4.5\r\ncustom:\r\n  nested: true'));
    expect(result.projects, ['second', 'third']);
    expect(result.tags, containsAll(['новый', 'yes']));
    expect(result.body, '# Body\r\n');
    expect(updated.startsWith('\uFEFF---\r\n'), isTrue);
  });

  test('flow mappings and scalar properties can be edited and cleared', () {
    final original = NoteProperties.parse(
      '---\n{tags: old, projects: first, rating: 4.5}\n---\nText',
    );
    final linked = NoteProperties.parse(original.withProjects(['second']));
    final cleared = NoteProperties.parse(linked.withTags([]));
    expect(cleared.error, isNull);
    expect(cleared.tags, isEmpty);
    expect(cleared.projects, ['second']);
    expect(cleared.source, contains('rating: 4.5'));
    expect(cleared.body, 'Text');
  });

  test('invalid YAML and incompatible properties retain the source', () {
    for (final text in [
      '---\ntags: [bad\n---\nBody',
      '---\ntags: [1]\n---\nBody',
      '---\nprojects: {bad: map}\n---\nBody',
      '---\ntags: x',
    ]) {
      final properties = NoteProperties.parse(text);
      expect(properties.error, isNotNull);
      expect(() => properties.withTags(['new']), throwsFormatException);
      expect(properties.source, text);
    }
  });

  test('project index reuses unchanged properties and removes stale links', () {
    VaultNote note(String path, String content) => VaultNote(
      absolutePath: path,
      relativePath: path,
      title: path,
      modifiedAt: DateTime(2026),
      content: content,
    );
    final first = note(
      'one.md',
      '---\nprojects: [first, second]\ntags: [x]\n---\nBody',
    );
    final index = NotePropertiesIndex()..replace([first]);
    final parsed = index.properties(first);
    expect(index.tags, ['x']);
    index.replace([note(first.absolutePath, first.content)]);
    expect(identical(index.properties(first), parsed), isTrue);
    expect(index.forProject('second').single.absolutePath, first.absolutePath);
    index.replace([note('moved.md', '---\nprojects: [second]\n---\nBody')]);
    expect(index.forProject('first'), isEmpty);
    expect(index.forProject('second').single.absolutePath, 'moved.md');
    expect(index.tags, isEmpty);
    index.replace([]);
    expect(index.forProject('second'), isEmpty);
  });
}
