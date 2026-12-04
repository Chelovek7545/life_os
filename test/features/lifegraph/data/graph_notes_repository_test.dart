import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_api/notes_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_os/features/lifegraph/data/graph_notes_repository.dart';
import 'package:life_os/features/lifegraph/data/canvas_graph_data.dart';
import 'package:life_os/features/lifegraph/data/memory_canvas_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('rename normalizes subsequent stale snapshots before close', () async {
    SharedPreferences.setMockInitialValues({});
    final catalog = MemoryCanvasCatalog();
    final data = CanvasGraphData(store: catalog);
    final store = GraphNotesRepository(data: data);
    const note = CanvasNote(
      document: NoteDocument(
        id: 'id',
        text: 'body',
        source: NoteReference(sourceId: 'obsidian', path: '/Notes/Old.md'),
      ),
      x: 1,
      y: 2,
      width: 250,
      height: 180,
      index: 3,
    );
    await store.saveNotes('one', [note]);
    await store.saveNotes('two', [note]);
    await store.renameSource('/Notes/Old.md', '/Notes/New.md');
    await store.saveNotes('one', [note]);
    final saving = store.saveNotes('two', [note]);
    await store.dispose();
    await saving;
    final reopened = GraphNotesRepository(
      data: CanvasGraphData(store: catalog),
    );
    for (final scope in ['one', 'two']) {
      final restored = (await reopened.loadNotes(scope))!.single;
      expect(restored.document.source!.path, '/Notes/New.md');
      expect(restored.id, 'id');
      expect(restored.text, 'body');
      expect(restored.x, 1);
      expect(restored.index, 3);
    }
    await reopened.dispose();
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
  test(
    'catalog reads Canvas files on startup without preference snapshots',
    () async {
      SharedPreferences.setMockInitialValues({});
      final catalog = MemoryCanvasCatalog();
      final session = await catalog.openCatalogCanvas('sphere');
      await session.write(
        jsonEncode({
          'nodes': [
            {
              'id': 'local',
              'type': 'text',
              'text': 'local text',
              'x': 3,
              'y': 4,
              'width': 210,
              'height': 120,
            },
            {
              'id': 'external',
              'type': 'text',
              'text': '',
              'x': 10,
              'y': 20,
              'width': 212,
              'height': 150,
              'custom': 'keep',
              'pulse': {'externalPath': '/unavailable/note.md'},
            },
          ],
          'edges': [],
          'pulse': {'canvasId': 'sphere'},
        }),
        expected: null,
      );
      final store = GraphNotesRepository(data: CanvasGraphData(store: catalog));
      final loaded = (await store.loadNotes('sphere'))!;
      expect(loaded.first.text, 'local text');
      expect(loaded.last.document.source!.sourceId, 'obsidian');
      expect(loaded.last.document.source!.path, '/unavailable/note.md');
      expect(() => loaded.clear(), throwsUnsupportedError);
      await store.saveNotes('sphere', [
        loaded.first,
        CanvasNote(
          document: NoteDocument(
            id: 'external',
            text: 'cached external text',
            source: loaded.last.document.source,
          ),
          x: 10,
          y: 20,
          width: 212,
          height: 150,
          index: 2,
        ),
      ]);
      final reopened = GraphNotesRepository(
        data: CanvasGraphData(store: catalog),
      );
      final restored = (await reopened.loadNotes('sphere'))!;
      expect(restored.last.text, 'cached external text');
      expect(restored.last.document.source!.path, '/unavailable/note.md');
      expect(
        (await store.watchNotes().first).last.text,
        'cached external text',
      );
      expect(
        (jsonDecode((await session.read())!)['nodes'] as List).last['custom'],
        'keep',
      );
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      await reopened.dispose();
      await store.dispose();
    },
  );
  test('unknown snapshots remain available for recovery', () async {
    const raw = '{invalid snapshot';
    SharedPreferences.setMockInitialValues({'graph_notes.old': raw});
    final store = GraphNotesRepository();
    await store.init();
    expect(
      (await SharedPreferences.getInstance()).getString('graph_notes.old'),
      raw,
    );
    expect(store.notes, isEmpty);
    await store.dispose();
  });
}
