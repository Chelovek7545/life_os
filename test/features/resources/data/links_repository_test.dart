import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/data/links_repository.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late String root;
  late LinksRepository repository;
  late StreamController<Object?> roots;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pulse-links-');
    root = p.join(temp.path, 'Pulse', 'Links');
    roots = StreamController.broadcast();
    repository = LinksRepository(
      files: const LocalVaultFiles(),
      rootPath: () => root,
      rootChanges: roots.stream,
    );
    await repository.refreshLinks();
  });
  tearDown(() async {
    await repository.close();
    await roots.close();
    expect(p.isWithin(Directory.systemTemp.path, temp.path), isTrue);
    await temp.delete(recursive: true);
  });

  test('unchanged refreshes do not rebuild library subscribers', () async {
    final events = <LinksState>[];
    final subscription = repository.watchLinks().listen(events.add);
    addTearDown(subscription.cancel);
    await Future<void>.delayed(Duration.zero);
    await repository.refreshLinks();
    await repository.refreshLinks();
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(1));
    await repository.createLink(
      root,
      const LinkMetadata(title: 'New', url: 'https://example.com'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(2));
  });

  test('YAML round trip preserves unknown fields, tags and note references', () {
    const source =
        '# Keep this\ntitle: Research\nurl: https://example.com/paper\nrating: 4.5\ntags: ["#dev", research]\nprojects: [p1]\nnotes: [Research/Idea.md]\n';
    final metadata = LinkMetadata.parse(source);
    expect(metadata.tags, ['dev', 'research']);
    final text = metadata.copyWith(favorite: true).toYaml(source: source);
    expect(text, contains('# Keep this'));
    expect(text, contains('rating: 4.5'));
    final parsed = LinkMetadata.parse(text);
    expect(parsed.favorite, isTrue);
    expect(parsed.projects, ['p1']);
    expect(parsed.notes, ['Research/Idea.md']);
    for (final url in [
      'javascript:alert(1)',
      'file:///secret',
      'https://u:p@example.com',
    ]) {
      expect(LinkMetadata.validUrl(url), isFalse);
    }
  });

  test(
    'indexes nested folders and malformed files without losing valid links',
    () async {
      final folder = await repository.createLinksFolder(root, 'Research');
      await repository.createLinksFolder(folder, 'Empty');
      final note = await repository.createLink(
        folder,
        const LinkMetadata(
          title: 'Neural organoids: research',
          url: 'https://example.com/paper',
          tags: ['research'],
          projects: ['p1'],
          notes: ['Research/Idea.md'],
        ),
      );
      await File(p.join(root, 'broken.link')).writeAsString('url: [broken');
      await File(p.join(root, 'binary.link')).writeAsBytes([255, 254, 128]);
      await repository.refreshLinks();
      expect(repository.linksState.links, hasLength(3));
      expect(
        repository.linksState.links.where((e) => e.error != null),
        hasLength(2),
      );
      expect(
        repository.linksState.directories,
        contains(p.join(folder, 'Empty')),
      );
      expect(note.relativePath, startsWith('Research/'));
      expect(note.metadata!.id, isNotEmpty);
      expect(repository.linksState.tags, ['research']);
      expect(File(note.path).readAsStringSync(), contains('projects:'));
    },
  );

  test(
    'external edits are observed and stale updates cannot overwrite them',
    () async {
      final note = await repository.createLink(
        root,
        const LinkMetadata(title: 'Example', url: 'https://example.com'),
      );
      final external = note.metadata!
          .copyWith(title: 'External edit')
          .toYaml(source: note.source);
      final observed = repository.watchLinks().firstWhere(
        (s) => s.links.any((e) => e.metadata?.title == 'External edit'),
      );
      await File(note.path).writeAsString(external, flush: true);
      await observed.timeout(const Duration(seconds: 5));
      await expectLater(
        repository.updateLink(note, note.metadata!.copyWith(title: 'Stale')),
        throwsStateError,
      );
      expect(await File(note.path).readAsString(), external);
    },
  );

  test(
    'moving keeps identity and related notes; conflicts keep the source',
    () async {
      final folder = await repository.createLinksFolder(root, 'Research');
      final note = await repository.createLink(
        root,
        const LinkMetadata(
          title: 'Paper',
          url: 'https://example.com',
          notes: ['Plan.md'],
        ),
      );
      final moved = await repository.moveLink(note, folder);
      expect(await File(note.path).exists(), isFalse);
      final current = repository.linksState.links.single;
      expect(current.path, moved);
      expect(current.metadata!.id, note.metadata!.id);
      expect(current.metadata!.notes, ['Plan.md']);
      await repository.createLink(
        root,
        const LinkMetadata(title: 'Paper', url: 'https://other.example'),
      );
      await expectLater(
        repository.moveLink(current, root),
        throwsA(isA<FileSystemException>()),
      );
      expect(await File(moved).exists(), isTrue);
      await expectLater(
        repository.createLinksFolder(root, '../escape'),
        throwsArgumentError,
      );
      await expectLater(
        repository.createLink(
          temp.path,
          const LinkMetadata(title: 'Escape', url: 'https://example.com'),
        ),
        throwsStateError,
      );
    },
  );

  test(
    'a root change replaces the index and does not leave old files visible',
    () async {
      await repository.createLink(
        root,
        const LinkMetadata(title: 'Old', url: 'https://example.com'),
      );
      root = p.join(temp.path, 'Other', 'Links');
      roots.add(null);
      await repository.refreshLinks();
      expect(repository.linksState.rootPath, root);
      expect(repository.linksState.links, isEmpty);
      expect(await Directory(root).exists(), isTrue);
    },
  );

  test(
    'note renames update relative references and preserve YAML metadata',
    () async {
      final note = await repository.createLink(
        root,
        const LinkMetadata(
          title: 'Paper',
          url: 'https://example.com',
          notes: ['Old.md'],
          tags: ['dev'],
        ),
      );
      final notes = p.join(p.dirname(root), 'Notes');
      await repository.remapNote(
        p.join(notes, 'Old.md'),
        p.join(notes, 'Research', 'New.md'),
        notes,
      );
      final result = repository.linksState.links.single;
      expect(result.metadata!.notes, ['Research/New.md']);
      expect(result.metadata!.tags, ['dev']);
      expect(result.metadata!.id, note.metadata!.id);
    },
  );
}
