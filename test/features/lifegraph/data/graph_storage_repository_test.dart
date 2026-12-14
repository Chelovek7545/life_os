import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporary;
  late ObsidianVault vault;
  late GraphStorageRepository storage;
  late ValueNotifier<GraphStorageTarget> target;
  late ValueNotifier<VaultFolders> folders;
  var closes = 0;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('pulse_root_');
    final directory = Directory(p.join(temporary.path, 'Vault'));
    await directory.create();
    vault = ObsidianVault(watchDirectory: (_) => const Stream.empty());
    await vault.openVault(directory.path);
    target = ValueNotifier(const GraphStorageTarget());
    folders = ValueNotifier(const VaultFolders());
    closes = 0;
    storage = GraphStorageRepository(
      target: target,
      vaultFolders: folders,
      obsidian: vault,
      beforeSwitch: () async {
        closes++;
      },
    );
    await storage.start();
  });
  tearDown(() async {
    await storage.dispose();
    await vault.dispose();
    target.dispose();
    folders.dispose();
    if (!p.isWithin(
      await Directory.systemTemp.resolveSymbolicLinks(),
      await temporary.resolveSymbolicLinks(),
    )) {
      throw StateError('Unexpected test directory');
    }
    await temporary.delete(recursive: true);
  });
  GraphStorageTarget local() => GraphStorageTarget(
    mode: GraphStorageMode.local,
    localPath: p.join(temporary.path, 'Pulse'),
  );

  for (final kind in ResourceFolderKind.values) {
    test(
      'rename and delete ${kind.name} folders preserve contents and references',
      () async {
        await storage.refreshLinks();
        final root = switch (kind) {
          ResourceFolderKind.notes => storage.graphMarkdownState.vaultPath,
          ResourceFolderKind.links => storage.linksState.rootPath,
          ResourceFolderKind.attachments => storage.attachmentsPath,
        };
        await storage.files.createDirectory(root);
        final original = p.join(root, 'Original');
        final nested = p.join(original, 'Nested');
        final empty = p.join(nested, 'Empty');
        await storage.files.createDirectory(empty);
        final file = p.join(nested, 'Item.md');
        await storage.files.writeNew(file, '# Kept content');
        if (kind == ResourceFolderKind.notes) {
          await storage.createLink(
            storage.linksState.rootPath,
            const LinkMetadata(
              title: 'Related',
              url: 'https://example.com',
              notes: ['Original/Nested/Item.md'],
            ),
          );
        }
        final board = await storage.openCanvasBoard('folder-board');
        await board.write(
          jsonEncode({
            'nodes': [
              {
                'id': 'file',
                'type': 'file',
                'file': p
                    .relative(file, from: storage.state.vaultPath)
                    .replaceAll('\\', '/'),
                'x': 0,
                'y': 0,
                'width': 300,
                'height': 200,
              },
            ],
            'edges': [],
          }),
          expected: null,
        );
        await storage.refresh();
        final moved = await storage.renameResourceFolder(
          kind,
          original,
          'Renamed',
        );
        expect(
          await storage.files.type(original),
          FileSystemEntityType.notFound,
        );
        expect(
          await storage.files.read(p.join(moved, 'Nested', 'Item.md')),
          '# Kept content',
        );
        expect(
          await storage.files.type(p.join(moved, 'Nested', 'Empty')),
          FileSystemEntityType.directory,
        );
        expect(
          storage.resolveNotePath(file),
          p.join(moved, 'Nested', 'Item.md'),
        );
        expect(await board.read(), contains('/Renamed/Nested/Item.md'));
        if (kind == ResourceFolderKind.notes) {
          expect(storage.linksState.links.single.metadata!.notes, [
            'Renamed/Nested/Item.md',
          ]);
        }
        final collision = p.join(root, 'Occupied');
        await storage.files.createDirectory(collision);
        await expectLater(
          storage.renameResourceFolder(kind, moved, 'Occupied'),
          throwsA(isA<MarkdownNoteNameConflict>()),
        );
        await expectLater(
          storage.renameResourceFolder(kind, root, 'Escape'),
          throwsArgumentError,
        );
        await expectLater(
          storage.renameResourceFolder(kind, moved, '../Escape'),
          throwsArgumentError,
        );
        final backup = await storage.deleteResourceFolder(kind, moved);
        expect(await storage.files.type(moved), FileSystemEntityType.notFound);
        expect(
          p.isWithin(
            p.join(
              storage.state.vaultPath,
              storage.folders.backups,
              'ResourceFolders',
            ),
            backup,
          ),
          isTrue,
        );
        expect(
          await storage.files.read(p.join(backup, 'Nested', 'Item.md')),
          '# Kept content',
        );
        expect(
          await storage.files.type(p.join(backup, 'Nested', 'Empty')),
          FileSystemEntityType.directory,
        );
        expect(storage.state.notes.any((note) => p.isWithin(backup, note.absolutePath)), isFalse);
      },
    );
  }

  test(
    'a failed folder reference update restores the original folder and redirects',
    () async {
      await storage.dispose();
      storage = GraphStorageRepository(
        target: target,
        vaultFolders: folders,
        obsidian: vault,
        beforeSwitch: () async {},
        onResourceFolderMoved: (_, _) async =>
            throw StateError('Reference update failed'),
      );
      await storage.start();
      final root = storage.graphMarkdownState.vaultPath;
      await storage.files.createDirectory(p.join(root, 'Original'));
      final path = p.join(root, 'Original', 'Kept.md');
      await storage.files.writeNew(path, 'Kept');
      await storage.refresh();
      final snapshot = storage.graphMarkdownState;
      expect(identical(snapshot, storage.graphMarkdownState), isTrue);
      await expectLater(
        storage.renameResourceFolder(
          ResourceFolderKind.notes,
          p.dirname(path),
          'Renamed',
        ),
        throwsStateError,
      );
      expect(await storage.files.read(path), 'Kept');
      expect(storage.resolveNotePath(path), path);
      expect(
        await storage.files.type(p.join(root, 'Renamed')),
        FileSystemEntityType.notFound,
      );
      expect(storage.graphMarkdownState.notes.single.absolutePath, path);
    },
  );

  test(
    'failed attachment reference updates retain the original and the new copy',
    () async {
      await storage.dispose();
      storage = GraphStorageRepository(
        target: target,
        vaultFolders: folders,
        obsidian: vault,
        beforeSwitch: () async {},
        onAttachmentMoved: (_, _) async =>
            throw StateError('Reference update failed'),
      );
      await storage.start();
      final bytes = Uint8List.fromList([7, 42, 99]);
      final original = await storage.importAttachment('Original.bin', bytes);
      final folder = await storage.createAttachmentFolder(
        storage.attachmentsPath,
        'Research',
      );
      await expectLater(
        storage.moveAttachment(original, folder),
        throwsA(isA<FileSystemException>()),
      );
      expect(await storage.readAttachment(original.path), bytes);
      expect(
        await storage.readAttachment(p.join(folder, original.name)),
        bytes,
      );
      expect(await storage.listAttachments(), hasLength(2));
    },
  );

  test('Links files and empty folders follow a Pulse root change', () async {
    await storage.refreshLinks();
    final oldRoot = storage.linksState.rootPath;
    final folder = await storage.createLinksFolder(oldRoot, 'Research');
    await storage.createLinksFolder(folder, 'Empty');
    final original = await storage.createLink(
      folder,
      const LinkMetadata(
        title: 'Paper',
        url: 'https://example.com',
        tags: ['research'],
        notes: ['Plan.md'],
      ),
    );
    await storage.selectTarget(local());
    await storage.refreshLinks();
    final current = storage.linksState.links.single;
    expect(
      current.path,
      p.join(local().localPath, 'Links', 'Research', 'Paper.link'),
    );
    expect(current.source, original.source);
    expect(current.metadata!.id, original.metadata!.id);
    expect(await File(original.path).exists(), isTrue);
    expect(
      storage.linksState.directories,
      contains(p.join(local().localPath, 'Links', 'Research', 'Empty')),
    );
  });

  test(
    'file links survive root changes without reading or copying their targets',
    () async {
      final path = p.join(temporary.path, 'outside', 'missing.png');
      final linked = await storage.linkAttachment('missing.png', path);
      expect(linked.linked, isTrue);
      final session = await storage.openCanvasBoard('linked-files');
      await session.write(
        jsonEncode({
          'nodes': [
            {
              'id': 'linked',
              'type': 'text',
              'text': 'missing.png',
              'x': 0,
              'y': 0,
              'width': 300,
              'height': 220,
              'pulse': {'sourceId': 'attachment-link', 'externalPath': path},
            },
          ],
          'edges': [],
          'pulse': {'canvasId': 'linked-files'},
        }),
        expected: null,
      );
      await storage.selectTarget(local());
      final saved = (await storage.listAttachments()).single;
      expect(saved.linked, isTrue);
      expect(saved.path, path);
      expect(
        await File(p.join(storage.attachmentsPath, 'missing.png')).exists(),
        isFalse,
      );
      expect(await File(path).exists(), isFalse);
      final reopened = await storage.openCanvasBoard('linked-files');
      final document = CanvasBoardDocument((await reopened.read())!);
      final source = document
          .notes(reopened.resolveNote)
          .single
          .document
          .source!;
      expect(source.sourceId, 'attachment-link');
      expect(source.path, path);
    },
  );

  test(
    'changing the graph root copies attachments and rebases their cards',
    () async {
      final bytes = Uint8List.fromList([1, 0, 255, 42]);
      final imported = await storage.importAttachment('photo.png', bytes);
      final session = await storage.openCanvasBoard('files-board');
      await session.write(
        jsonEncode({
          'nodes': [
            {
              'id': 'photo',
              'type': 'file',
              'file': session.notePath(imported.path),
              'x': 0,
              'y': 0,
              'width': 300,
              'height': 220,
              'pulse': {'sourceId': 'attachment'},
            },
          ],
          'edges': [],
          'pulse': {'canvasId': 'files-board'},
        }),
        expected: null,
      );
      await storage.selectTarget(local());
      final copied = (await storage.listAttachments()).single;
      expect(await storage.readAttachment(copied.path), bytes);
      expect(copied.path, startsWith(local().localPath));
      final reopened = await storage.openCanvasBoard('files-board');
      final document = CanvasBoardDocument((await reopened.read())!);
      expect(document.nodes.single['file'], 'Attachments/photo.png');
      expect(
        document.notes(reopened.resolveNote).single.document.source!.path,
        copied.path,
      );
    },
  );

  test(
    'concurrent renames in both roots complete and preserve both files',
    () async {
      final obsidian = await vault.createNote('Vault note', 'vault text');
      await storage.selectTarget(local());
      final markdown = await storage.createNote('Local note', 'local text');

      final paths = await Future.wait([
        storage.renameMarkdownNote(obsidian.absolutePath, 'New vault name'),
        storage.renameMarkdownNote(markdown.absolutePath, 'New local name'),
      ]).timeout(const Duration(seconds: 5));

      expect(await File(obsidian.absolutePath).exists(), isFalse);
      expect(await File(markdown.absolutePath).exists(), isFalse);
      expect(await File(paths[0]).readAsString(), 'vault text');
      expect(await File(paths[1]).readAsString(), 'local text');
      expect(storage.obsidianState!.notes.single.absolutePath, paths[0]);
      expect(storage.graphMarkdownState.notes.single.absolutePath, paths[1]);
    },
  );

  test(
    'one local root controls boards, markdown, backups and exports',
    () async {
      await storage.selectTarget(local());
      final root = local().localPath;
      final note = await storage.createNote('Local', 'body');
      expect(note.absolutePath, p.join(root, 'Notes', 'Local.md'));
      final board = await storage.openCanvasBoard('sphere');
      await board.write('{"nodes":[],"edges":[]}', expected: null);
      expect(board.path, p.join(root, 'Boards', 'sphere.canvas'));
      expect(await Directory(p.join(root, 'Backups')).exists(), isTrue);
      expect(
        p.dirname(await storage.createCanvas('sphere', {'nodes': []})),
        p.join(root, 'Exports'),
      );
      expect(closes, 1);
    },
  );
  test('an unwritable board folder leaves the active graph open', () async {
    final board = await storage.openCanvasBoard('sphere');
    final root = await Directory(local().localPath).create();
    final blocked = File(p.join(root.path, 'Boards'));
    await blocked.writeAsString('keep');

    await expectLater(
      storage.selectTarget(local()),
      throwsA(isA<FileSystemException>()),
    );

    expect(closes, 0);
    expect(storage.state.vaultPath, vault.state.vaultPath);
    expect(await blocked.readAsString(), 'keep');
    const data = '{"nodes":[],"edges":[]}';
    await board.write(data, expected: null);
    expect(await board.read(), data);
  });
  test(
    'shared folder copies existing Notes and keeps Canvas links relative',
    () async {
      await storage.selectTarget(local());
      final note = await storage.createNote('Original', 'keep');
      final board = await storage.openCanvasBoard('sphere');
      final document = jsonEncode({
        'nodes': [
          {
            'id': 'md',
            'type': 'file',
            'file': board.notePath(note.absolutePath),
            'x': 10,
            'y': 20,
            'width': 200,
            'height': 150,
          },
        ],
        'edges': [],
      });
      await board.write(document, expected: null);
      final selected = GraphStorageTarget(
        mode: GraphStorageMode.sharedFolder,
        localPath: p.join(temporary.path, 'Shared'),
        folderName: 'Shared',
      );

      await storage.selectTarget(selected);
      final destination = await storage.openCanvasBoard('sphere');
      final data = CanvasBoardDocument((await destination.read())!);
      final linked = data.notes(destination.resolveNote).single;
      final sharedNote = p.join(selected.localPath, 'Notes', 'Original.md');
      expect(data.nodes.single['file'], 'Notes/Original.md');
      expect(linked.document.source?.path, sharedNote);
      expect(await storage.readContent(sharedNote), 'keep');
      expect(storage.graphMarkdownState.notes.single.absolutePath, sharedNote);
      await storage.writeContent(sharedNote, 'updated');
      expect(await File(sharedNote).readAsString(), 'updated');
      expect(await File(note.absolutePath).readAsString(), 'keep');
      expect(await File(board.path).readAsString(), document);
    },
  );
  test(
    'switching saves the board and keeps existing markdown in its original vault',
    () async {
      final note = await vault.createNote('Referenced', 'keep me');
      final relative = vault.canvasNotePath(note.absolutePath);
      final board = await vault.openCanvasBoard('sphere');
      final document = jsonEncode({
        'nodes': [
          {
            'id': 'file',
            'type': 'file',
            'file': relative,
            'x': 10,
            'y': 20,
            'width': 250,
            'height': 180,
          },
        ],
        'edges': [],
      });
      await board.write(document, expected: null);
      final oldPath = board.path;
      await storage.selectTarget(local());
      final saved = await storage.openCanvasBoard('sphere');
      final parsed = CanvasBoardDocument((await saved.read())!);
      final linked = parsed.notes(saved.resolveNote).single;
      expect(linked.document.source!.path, note.absolutePath);
      expect(linked.text, 'keep me');
      expect(linked.x, 10);
      expect(
        await File(
          p.join(local().localPath, 'Notes', 'Referenced.md'),
        ).exists(),
        isFalse,
      );
      expect(await storage.readContent(note.absolutePath), 'keep me');
      expect(await File(oldPath).readAsString(), document);
      expect(await File(note.absolutePath).readAsString(), 'keep me');
    },
  );
  test(
    'Obsidian and local notes stay visible and receive source updates',
    () async {
      final original = await vault.createNote('Existing', 'vault body');
      await storage.selectTarget(local());
      final added = await storage.createNote('New', 'local body');
      expect(
        storage.obsidianState!.notes.single.absolutePath,
        original.absolutePath,
      );
      expect(
        storage.graphMarkdownState.notes.single.absolutePath,
        added.absolutePath,
      );
      expect(
        storage.state.notes.map((note) => note.absolutePath),
        unorderedEquals([original.absolutePath, added.absolutePath]),
      );
      final update = storage.watch().firstWhere(
        (state) => state.notes.any(
          (note) =>
              note.absolutePath == original.absolutePath &&
              note.content == 'changed outside',
        ),
      );
      await vault.writeContent(original.absolutePath, 'changed outside');
      await update;
      await storage.writeContent(original.absolutePath, 'edit original');
      expect(vault.state.notes.single.content, 'edit original');
      expect(await File(original.absolutePath).readAsString(), 'edit original');
      await storage.refresh();
      expect(storage.state.notes, hasLength(2));
      expect(
        await Directory(p.join(local().localPath, 'Pulse')).exists(),
        isFalse,
      );
    },
  );
  test('overlapping roots show the same file once', () async {
    final note = await vault.createNote('Existing', 'body');
    await storage.selectTarget(
      GraphStorageTarget(
        mode: GraphStorageMode.local,
        localPath: vault.state.vaultPath,
      ),
    );
    expect(storage.state.notes.map((value) => value.absolutePath), [
      note.absolutePath,
    ]);
  });
  test(
    'the graph Markdown panel follows its notes folder without moving existing files',
    () async {
      final old = await storage.createNote('Old folder', 'keep');
      final update = storage.watch().firstWhere(
        (_) =>
            storage.graphMarkdownState.vaultPath ==
            p.join(vault.state.vaultPath, 'New Notes'),
      );
      await storage.configureFolders(const VaultFolders(notes: 'New Notes'));
      await update;
      expect(storage.graphMarkdownState.notes, isEmpty);
      final next = await storage.createNote('New folder', 'new');
      expect(
        storage.graphMarkdownState.notes.single.absolutePath,
        next.absolutePath,
      );
      expect(
        storage.obsidianState!.notes.map((note) => note.absolutePath),
        unorderedEquals([old.absolutePath, next.absolutePath]),
      );
      expect(await File(old.absolutePath).readAsString(), 'keep');
    },
  );
  test(
    'a destination collision keeps the active source and both versions',
    () async {
      final board = await vault.openCanvasBoard('sphere');
      await board.write('{"nodes":[],"edges":[]}', expected: null);
      final destination = File(
        p.join(local().localPath, 'Boards', 'sphere.canvas'),
      );
      await destination.parent.create(recursive: true);
      await destination.writeAsString('other version');
      await expectLater(
        storage.selectTarget(local()),
        throwsA(isA<FileSystemException>()),
      );
      expect(storage.state.vaultPath, vault.state.vaultPath);
      expect(await destination.readAsString(), 'other version');
      expect(await board.read(), '{"nodes":[],"edges":[]}');
    },
  );
  test(
    'copies work without any configured root and finish before storage stops',
    () async {
      final independent = GraphStorageRepository(
        target: target,
        vaultFolders: folders,
        beforeSwitch: () async {},
      );
      await independent.start();
      try {
        await expectLater(
          independent.configureFolders(
            const VaultFolders(boards: '../outside'),
          ),
          throwsArgumentError,
        );
        final saving = independent.saveMarkdownCopy(
          temporary.path,
          'Standalone',
          'copy only',
        );
        await independent.stop();
        expect(await File(await saving).readAsString(), 'copy only');
        expect(
          () => independent.saveMarkdownCopy(temporary.path, 'Stale', 'text'),
          throwsStateError,
        );
      } finally {
        await independent.dispose();
      }
    },
  );
  test('invalid roots are rejected before closing open graphs', () async {
    await expectLater(
      storage.selectTarget(
        const GraphStorageTarget(
          mode: GraphStorageMode.local,
          localPath: 'relative',
        ),
      ),
      throwsArgumentError,
    );
    expect(closes, 0);
    expect(storage.state.vaultPath, vault.state.vaultPath);
  });
  test(
    'sessions from the previous root cannot mutate archived boards after switching',
    () async {
      final old = await storage.openCanvasBoard('sphere');
      const original = '{"nodes":[],"edges":[]}';
      await old.write(original, expected: null);
      final path = old.path;
      await storage.selectTarget(local());
      await expectLater(
        old.write('stale', expected: original),
        throwsStateError,
      );
      expect(await File(path).readAsString(), original);
      expect(await (await storage.openCanvasBoard('sphere')).read(), original);
    },
  );
  test(
    'custom copies can be written outside the active root and cannot overwrite files',
    () async {
      final outside = Directory(p.join(temporary.path, 'Outside'));
      await outside.create();
      final path = await storage.saveMarkdownCopy(
        outside.path,
        'Copy.md',
        '# Unicode Привет',
      );
      expect(path, p.join(outside.path, 'Copy.md'));
      expect(await File(path).readAsString(), '# Unicode Привет');
      await expectLater(
        storage.saveMarkdownCopy(outside.path, 'Copy', 'replace'),
        throwsA(isA<MarkdownNoteNameConflict>()),
      );
      expect(await File(path).readAsString(), '# Unicode Привет');
    },
  );
}
