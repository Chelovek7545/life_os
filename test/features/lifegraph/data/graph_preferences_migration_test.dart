import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:life_os/features/lifegraph/data/canvas_graph_data.dart';
import 'package:life_os/features/lifegraph/data/graph_notes_repository.dart';
import 'package:life_os/features/lifegraph/data/graph_positions_repository.dart';
import 'package:life_os/features/lifegraph/data/graph_preferences_migration.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _FaultFiles extends LocalVaultFiles {
  bool failArchive = false;
  @override
  Future<void> writeNew(String path, String content) async {
    if (failArchive && path.endsWith('.canvas')) {
      throw const FileSystemException('simulated disk failure');
    }
    await super.writeNew(path, content);
  }
}

String _notes(String text) => jsonEncode({
  'v': 1,
  'notes': {
    'sticker': {
      'text': text,
      'x': -30,
      'y': 41,
      'w': 320,
      'h': 260,
      'index': 6,
    },
    'linked': {
      'text': 'cached',
      'obsidianPath': '/unavailable/note.md',
      'sourceId': 'obsidian',
      'x': 5,
      'y': 9,
    },
  },
});

String _positions(int x) => jsonEncode({
  'v': 1,
  'entities': {
    'sphere': {'x': x, 'y': 40},
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late GraphStorageRepository storage;
  late ValueNotifier<GraphStorageTarget> target;
  late ValueNotifier<VaultFolders> folders;
  late _FaultFiles files;
  late SharedPreferences preferences;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    root = await Directory.systemTemp.createTemp('pulse_migration_');
    files = _FaultFiles();
    target = ValueNotifier(
      GraphStorageTarget(mode: GraphStorageMode.local, localPath: root.path),
    );
    folders = ValueNotifier(const VaultFolders());
    storage = GraphStorageRepository(
      target: target,
      vaultFolders: folders,
      beforeSwitch: () async {},
      files: files,
    );
    await storage.start();
  });
  tearDown(() async {
    await storage.dispose();
    target.dispose();
    folders.dispose();
    if (!p.isWithin(
      await Directory.systemTemp.resolveSymbolicLinks(),
      await root.resolveSymbolicLinks(),
    )) {
      throw StateError('Unexpected test directory');
    }
    await root.delete(recursive: true);
  });

  GraphPreferencesMigration migration({
    GraphPreferenceSource? source,
    Future<List<GraphNodeData>> Function(String, Set<String>)? project,
  }) => GraphPreferencesMigration(
    source: source ?? GraphPreferenceSource.preferences(preferences),
    files: files,
    root: root.path,
    folders: storage.folders,
    canvases: storage,
    project: project,
  );
  Future<List<File>> archives() async => [
    await for (final entity in Directory(
      p.join(root.path, 'Backups', 'LegacyGraphMigration'),
    ).list())
      if (entity is File && entity.path.endsWith('.canvas')) entity,
  ];
  Future<void> seed() async {
    await preferences.setString('graph_notes.sphere', _notes('old text'));
    await preferences.setString('graph_positions.sphere', _positions(12));
    await preferences.setString(
      'graph_positions.sphere.standalone',
      jsonEncode({
        'v': 1,
        'entities': {
          'extra': {'x': 800, 'y': -900},
        },
      }),
    );
    await preferences.setString(
      'graph_positions.sphere.removedTasks',
      jsonEncode(['removed']),
    );
    await preferences.setString('life_graph.last_sphere', 'sphere');
    await preferences.setBool('graph_show_grid', false);
  }

  test(
    'upgrade preserves stickers, geometry, links and layout, then deletes only data keys',
    () async {
      await seed();
      expect(await migration().run(), 4);
      final session = await storage.openCatalogCanvas('sphere');
      final board = CanvasBoardDocument((await session.read())!);
      final notes = board.notes(session.resolveNote);
      expect(notes.first.id, 'sticker');
      expect(notes.first.text, 'old text');
      expect(
        (
          notes.first.x,
          notes.first.y,
          notes.first.width,
          notes.first.height,
          notes.first.index,
        ),
        (-30, 41, 320, 260, 6),
      );
      expect(notes.last.document.source!.path, '/unavailable/note.md');
      expect(board.entityGeometry['sphere']!.x, 12);
      expect(board.entityGeometry['extra']!.y, -900);
      expect(board.standaloneEntityIds, {'extra'});
      expect(board.removedTaskIds, {'removed'});
      expect(preferences.getKeys(), {
        'life_graph.last_sphere',
        'graph_show_grid',
      });
      expect(await archives(), hasLength(1));
      expect(await migration().run(), 0);
      expect(await archives(), hasLength(1));

      final data = CanvasGraphData(store: storage);
      final catalog = GraphNotesRepository(data: data);
      await catalog.init();
      expect(catalog.notes.map((note) => note.id), ['sticker', 'linked']);
      await GraphPositionsRepository(
        data: data,
      ).savePositions('sphere', {'sphere': const GraphPoint(60, 70)});
      await catalog.saveNotes('sphere', [notes.first]);
      expect(preferences.getKeys(), {
        'life_graph.last_sphere',
        'graph_show_grid',
      });
      await catalog.dispose();
      await data.dispose();
    },
  );

  test(
    'existing file wins over stale preferences and the stale data has a readable archive',
    () async {
      await seed();
      final session = await storage.openCatalogCanvas('sphere');
      const current =
          '{"nodes":[],"edges":[],"pulse":{"canvasId":"sphere","title":"Newest"},"custom":{"keep":true}}';
      await session.write(current, expected: null);
      await migration().run();
      expect(await session.read(), current);
      final archive = CanvasBoardDocument(
        await (await archives()).single.readAsString(),
      );
      expect(archive.stickers.single.text, 'old text');
      expect(preferences.getKeys().where(isGraphDataPreference), isEmpty);
    },
  );

  test(
    'disk failure keeps every preference and a retry is idempotent',
    () async {
      await seed();
      files.failArchive = true;
      await expectLater(migration().run(), throwsA(isA<FileSystemException>()));
      expect(preferences.getKeys().where(isGraphDataPreference), hasLength(4));
      files.failArchive = false;
      expect(await migration().run(), 4);
      expect(await archives(), hasLength(1));
    },
  );

  test(
    'interrupted key removal resumes the complete journal without changing its projection',
    () async {
      await seed();
      var fail = true;
      var projections = 0;
      final base = GraphPreferenceSource.preferences(preferences);
      final source = GraphPreferenceSource(
        name: base.name,
        read: base.read,
        remove: (expected) async {
          if (fail) {
            fail = false;
            await preferences.remove('graph_notes.sphere');
            throw StateError('simulated interruption');
          }
          await base.remove(expected);
        },
      );
      final importer = migration(
        source: source,
        project: (_, _) async {
          projections++;
          return [];
        },
      );
      await expectLater(importer.run(), throwsStateError);
      expect(preferences.getKeys().where(isGraphDataPreference), hasLength(3));
      expect(await importer.run(), 4);
      expect(projections, 1);
      expect(await archives(), hasLength(1));
      final session = await storage.openCatalogCanvas('sphere');
      expect(
        CanvasBoardDocument((await session.read())!).stickers.single.text,
        'old text',
      );
    },
  );

  test('source changes during migration prevent cleanup', () async {
    await seed();
    await expectLater(
      migration(
        project: (_, _) async {
          await preferences.setString(
            'graph_notes.sphere',
            _notes('concurrent edit'),
          );
          return [];
        },
      ).run(),
      throwsStateError,
    );
    expect(
      preferences.getString('graph_notes.sphere'),
      contains('concurrent edit'),
    );
    expect(preferences.getKeys().where(isGraphDataPreference), hasLength(4));
  });

  test(
    'unsupported snapshots are archived verbatim before historical keys are removed',
    () async {
      const invalid = '{invalid snapshot';
      await preferences.setString('graph_notes.unknown', invalid);
      await preferences.setString('graph_positions.index', '["old"]');
      await preferences.setDouble('graph_task_card_scale_v1', 0.7);
      expect(await migration().run(), 3);
      final all = await archives();
      expect(all, hasLength(3));
      final raw = await Future.wait(all.map((file) => file.readAsString()));
      expect(raw.join(), contains(invalid));
      expect(await storage.listCanvasIds(), isEmpty);
      expect(preferences.getKeys(), isEmpty);
    },
  );

  test(
    'complete preference boards preserve frames, edges and unknown fields',
    () async {
      final raw = jsonEncode({
        'nodes': [
          {
            'id': 'frame',
            'type': 'group',
            'x': 0,
            'y': 0,
            'width': 800,
            'height': 600,
            'label': 'Frame',
          },
          {
            'id': 'alien',
            'type': 'future-node',
            'x': 50,
            'y': 50,
            'width': 80,
            'height': 90,
            'unknown': {'keep': 1},
          },
        ],
        'edges': [
          {'id': 'edge', 'fromNode': 'frame', 'toNode': 'alien', 'custom': 7},
        ],
        'custom': 'keep',
        'pulse': {'canvasId': 'board'},
      });
      await preferences.setString('lifegraph.canvas.v1.board', raw);
      await preferences.setBool('lifegraph.canvas.deleted.board', true);
      await migration().run();
      final session = await storage.openCatalogCanvas('board');
      final document = CanvasBoardDocument((await session.read())!);
      expect(document.nodes.last['unknown'], {'keep': 1});
      expect(document.edges.single['custom'], 7);
      expect(document.data['custom'], 'keep');
      expect(await session.isDeleted(), isFalse);
    },
  );

  test(
    'a file tombstone is respected and preference tombstones survive restart',
    () async {
      await seed();
      final deleted = await storage.openCatalogCanvas('sphere');
      await deleted.delete(expected: null);
      await preferences.setBool('lifegraph.canvas.deleted.other', true);
      await migration().run();
      expect(await deleted.read(), isNull);
      expect(await deleted.isDeleted(), isTrue);
      expect(
        await (await storage.openCatalogCanvas('other')).isDeleted(),
        isTrue,
      );
      expect(await archives(), hasLength(2));
    },
  );

  test(
    'old Windows preferences migrate data while preserving unrelated settings',
    () async {
      final path = p.join(root.path, 'old-shared-preferences.json');
      await files.writeNew(
        path,
        jsonEncode({
          'flutter.graph_notes.old': _notes('old profile'),
          'flutter.theme_mode': 'dark',
          'flutter.graph_storage_target_v1': 'location-setting',
        }),
      );
      await migration(source: GraphPreferenceSource.file(files, path)).run();
      final original = jsonDecode((await files.read(path))!) as Map;
      expect(original, {
        'flutter.theme_mode': 'dark',
        'flutter.graph_storage_target_v1': 'location-setting',
      });
      final session = await storage.openCatalogCanvas('old');
      expect(
        CanvasBoardDocument((await session.read())!).stickers.single.text,
        'old profile',
      );
    },
  );

  test(
    'complete boards and deletion records take priority over old mirrors',
    () async {
      await seed();
      const raw =
          '{"nodes":[],"edges":[],"pulse":{"canvasId":"sphere","title":"Newest board"}}';
      await preferences.setString('lifegraph.canvas.v1.sphere', raw);
      await preferences.setString(
        'graph_notes.deleted',
        _notes('deleted sticker'),
      );
      await preferences.setBool('lifegraph.canvas.deleted.deleted', true);
      await migration().run();
      final session = await storage.openCatalogCanvas('sphere');
      expect(
        CanvasBoardDocument((await session.read())!).data['pulse']['title'],
        'Newest board',
      );
      final deleted = await storage.openCatalogCanvas('deleted');
      expect(await deleted.read(), isNull);
      expect(await deleted.isDeleted(), isTrue);
      expect(preferences.getKeys().where(isGraphDataPreference), isEmpty);
      expect(await archives(), hasLength(4));
    },
  );
}
