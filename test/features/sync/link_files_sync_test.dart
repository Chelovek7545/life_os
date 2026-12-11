import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/features/resources/data/links_sync_folder.dart';
import 'package:life_os/features/sync/data/sync_link_files.dart';
import 'package:life_os/features/sync/data/sync_markdown_files.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:projects_api/projects_api.dart';
import 'package:sync_plugin/sync_logic.dart';

import '../../support/project_resources_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final warning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(
    () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warning,
  );

  test(
    'link codec requires v15 and portable .link paths in the notes section',
    () {
      const file = SyncLinkFile(
        'Research/Paper.link',
        'url: https://example.com\n',
      );
      expect(SyncLinkFile.decode(file.encode()).text, file.text);
      expect(file.id, const SyncLinkFile('research/paper.LINK', '').id);
      expect(SyncSection.forEntity('linkNote'), SyncSection.notes);
      expect(SyncSection.notes.entityTypes, contains('linkNote'));
      expect(SyncPayload.canRestoreDeleted('linkNote'), isTrue);
      for (final path in [
        '../out.link',
        '/out.link',
        r'C:\out.link',
        'foo.md',
        'a//x.link',
        'a/../x.link',
        '.hidden/x.link',
        'CON.link',
        'x?.link',
      ]) {
        expect(SyncLinkFile.isPortable(path), isFalse, reason: path);
      }
      SyncRevision revision(int schema) => SyncRevision(
        id: 'r',
        deviceId: 'd',
        entityId: file.id,
        entityType: 'linkNote',
        parents: [],
        payload: file.encode(),
        schemaVersion: schema,
      );
      expect(revision(15).validate, returnsNormally);
      expect(revision(14).validate, throwsFormatException);
    },
  );

  group('two independent Pulse folders', () {
    late Directory temp;
    late DependencyContainer a, b;
    late Project project;
    late LinkNote original;
    Future<void> reconcile(DependencyContainer app) async {
      await SyncMarkdownFiles(
        app.taskSyncStore,
        app.graphStorageRepository,
        flushEdits: app.resourcesViewModel.flush,
      ).reconcile();
      await SyncLinkFiles(
        app.taskSyncStore,
        app.graphStorageRepository,
      ).reconcile();
    }

    Future<void> exchange() async {
      await reconcile(a);
      await reconcile(b);
      await SyncEngine().exchange(a.taskSyncStore, b.taskSyncStore);
      await reconcile(a);
      await reconcile(b);
    }

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('pulse-link-sync-');
      a = await createResourceTestApp(
        p.join(temp.path, 'computer'),
        dataset: 'dataset',
      );
      b = await createResourceTestApp(
        p.join(temp.path, 'tablet'),
        dataset: 'dataset',
      );
      project = Project.create(name: 'Research project');
      await a.projectsRepository.addProject(project);
      final storage = a.graphStorageRepository;
      final notesFolder = await storage.createNotesFolder(
        storage.graphMarkdownState.vaultPath,
        'Research',
      );
      await storage.createNoteInFolder(notesFolder, 'Plan', '# Research plan');
      final folder = await storage.createLinksFolder(
        storage.linksState.rootPath,
        'Research',
      );
      original = await storage.createLink(
        folder,
        LinkMetadata(
          title: 'Paper',
          url: 'https://example.com/paper',
          tags: ['research', 'neuroscience'],
          projects: [project.id],
          notes: ['Research/Plan.md'],
          favorite: true,
        ),
      );
      await File(
        original.path,
      ).writeAsString('${original.source}rating: 4.5\n');
      await storage.refreshLinks();
      original = storage.linksState.links.single;
    });
    tearDown(() async {
      await a.dispose();
      await b.dispose();
      expect(p.isWithin(Directory.systemTemp.path, temp.path), isTrue);
      await temp.delete(recursive: true);
    });

    test(
      'whole YAML, folders and relative relationships arrive idempotently',
      () async {
        await b.graphStorageRepository.configureFolders(
          const VaultFolders(
            boards: 'Boards',
            notes: 'Different/Notes',
            backups: 'Backups',
            exports: 'Canvases',
          ),
          copyBoards: false,
        );
        await exchange();
        final incoming = b.graphStorageRepository.linksState.links.single;
        expect(incoming.relativePath, 'Research/Paper.link');
        expect(incoming.path, isNot(original.path));
        expect(incoming.source, original.source);
        expect(incoming.metadata!.tags, original.metadata!.tags);
        expect(incoming.metadata!.projects, [project.id]);
        expect(incoming.metadata!.notes, ['Research/Plan.md']);
        expect(incoming.metadata!.favorite, isTrue);
        expect(incoming.source, contains('rating: 4.5'));
        expect(
          await File(
            p.join(
              b.graphStorageRepository.graphMarkdownState.vaultPath,
              'Research',
              'Plan.md',
            ),
          ).readAsString(),
          '# Research plan',
        );
        expect(
          (await b.projectResourcesRepository.resourcesForProject(
            project.id,
          )).single.kind,
          ResourceKind.link,
        );
        final count = (await a.taskSyncStore.state()).applied.length;
        await exchange();
        expect((await a.taskSyncStore.state()).applied.length, count);
        final source = b.graphStorageRepository.linksState.links.single;
        await b.graphStorageRepository.updateLink(
          source,
          source.metadata!.copyWith(favorite: false, tags: ['updated']),
        );
        await exchange();
        expect(
          a.graphStorageRepository.linksState.links.single.metadata!.favorite,
          isFalse,
        );
        expect(
          a.graphStorageRepository.linksState.links.single.metadata!.tags,
          ['updated'],
        );
      },
    );

    test(
      'deletion transfers with a tombstone, backup and no resurrection',
      () async {
        await exchange();
        final remote = b.graphStorageRepository.linksState.links.single;
        await b.graphStorageRepository.deleteLink(remote);
        await exchange();
        await exchange();
        expect(a.graphStorageRepository.linksState.links, isEmpty);
        expect(await File(original.path).exists(), isFalse);
        final backup = Directory(
          p.join(
            a.graphStorageRepository.state.vaultPath,
            a.graphStorageRepository.folders.backups,
            'Links',
          ),
        );
        final copies = await backup
            .list()
            .where((e) => e is File)
            .cast<File>()
            .toList();
        expect(await copies.single.readAsString(), original.source);
        final heads = (await a.taskSyncStore.state()).heads.values
            .expand((e) => e)
            .where((e) => e.entityType == 'linkNote');
        expect(heads.single.deleted, isTrue);
      },
    );

    test(
      'moving transfers the tree and keeps metadata identity and references',
      () async {
        await exchange();
        final folder = await a.graphStorageRepository.createLinksFolder(
          a.graphStorageRepository.linksState.rootPath,
          'Archive',
        );
        await a.graphStorageRepository.moveLink(original, folder);
        await exchange();
        final moved = b.graphStorageRepository.linksState.links.single;
        expect(moved.relativePath, 'Archive/Paper.link');
        expect(moved.metadata!.id, original.metadata!.id);
        expect(moved.metadata!.notes, ['Research/Plan.md']);
        expect(moved.metadata!.favorite, isTrue);
        expect(
          await File(
            p.join(
              b.graphStorageRepository.linksState.rootPath,
              'Research',
              'Paper.link',
            ),
          ).exists(),
          isFalse,
        );
      },
    );

    test(
      'offline edits keep both versions until explicit resolution',
      () async {
        await exchange();
        final one = a.graphStorageRepository.linksState.links.single;
        final two = b.graphStorageRepository.linksState.links.single;
        await a.graphStorageRepository.updateLink(
          one,
          one.metadata!.copyWith(description: 'Computer version'),
        );
        await b.graphStorageRepository.updateLink(
          two,
          two.metadata!.copyWith(description: 'Tablet version'),
        );
        await exchange();
        final conflicts = (await a.taskSyncStore.readConflicts()).values.single;
        expect(conflicts, hasLength(2));
        expect(conflicts.first.entityType, 'linkNote');
        expect(
          a
              .graphStorageRepository
              .linksState
              .links
              .single
              .metadata!
              .description,
          'Computer version',
        );
        expect(
          b
              .graphStorageRepository
              .linksState
              .links
              .single
              .metadata!
              .description,
          'Tablet version',
        );
        final chosen = conflicts.singleWhere(
          (r) =>
              SyncLinkFile.decode(r.payload!).text.contains('Tablet version'),
        );
        await a.taskSyncStore.resolve(
          chosen,
          conflicts.map((e) => e.id).toSet(),
        );
        await exchange();
        expect(await a.taskSyncStore.readConflicts(), isEmpty);
        expect(
          a.graphStorageRepository.linksState.links.single.source,
          b.graphStorageRepository.linksState.links.single.source,
        );
        expect(
          a
              .graphStorageRepository
              .linksState
              .links
              .single
              .metadata!
              .description,
          'Tablet version',
        );
      },
    );

    test(
      'disabled notes do not transfer link revisions and catch up later',
      () async {
        await reconcile(a);
        await reconcile(b);
        await SyncEngine().exchange(
          a.taskSyncStore.forSections({SyncSection.projects}),
          b.taskSyncStore.forSections({SyncSection.projects}),
        );
        await reconcile(b);
        expect(b.graphStorageRepository.linksState.links, isEmpty);
        await exchange();
        expect(b.graphStorageRepository.linksState.links, hasLength(1));
      },
    );
  });

  test(
    'sync writer rejects traversal, occupied paths and concurrent edits',
    () async {
      final temp = await Directory.systemTemp.createTemp('pulse-link-write-');
      final root = p.join(temp.path, 'Links');
      final backup = p.join(temp.path, 'Backups', 'Links');
      try {
        final folder = LinksSyncFolder(
          files: const LocalVaultFiles(),
          vaultRoot: temp.path,
          root: root,
          backups: backup,
          check: () {},
        );
        expect(
          () => LinksSyncFolder(
            files: const LocalVaultFiles(),
            vaultRoot: temp.path,
            root: root,
            backups: p.join(root, 'Backups'),
            check: () {},
          ),
          throwsFormatException,
        );
        await expectLater(
          folder.write('../escape.link', 'text', expected: null),
          throwsFormatException,
        );
        await folder.write('Research/Paper.link', 'Original', expected: null);
        await File(
          p.join(root, 'Research', 'Paper.link'),
        ).writeAsString('External');
        await expectLater(
          folder.write('Research/Paper.link', 'Received', expected: 'Original'),
          throwsA(isA<FileSystemException>()),
        );
        expect(
          await File(p.join(root, 'Research', 'Paper.link')).readAsString(),
          'External',
        );
        await Directory(p.join(root, 'Occupied.link')).create();
        await expectLater(
          folder.write('Occupied.link', 'Received', expected: null),
          throwsA(isA<FileSystemException>()),
        );
      } finally {
        expect(p.isWithin(Directory.systemTemp.path, temp.path), isTrue);
        await temp.delete(recursive: true);
      }
    },
  );
}
