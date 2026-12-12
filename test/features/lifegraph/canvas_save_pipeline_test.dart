import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:lifegraph_plugin/canvas_document.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:notes_api/notes_api.dart';

import '../../support/memory_graph_sources.dart';

class _Board implements CanvasBoardSession {
  _Board(this.content);
  String content;
  int writes = 0;
  Completer<void>? pause;
  Completer<void>? entered;
  @override
  String get path => 'synthetic.canvas';
  @override
  String notePath(String path) => path;
  @override
  String resolveNote(String path) => path;
  @override
  Future<String?> read() async => content;
  @override
  Future<bool> isDeleted() async => false;
  @override
  Future<void> delete({required String? expected}) async {}
  @override
  Future<void> write(
    String value, {
    required String? expected,
    bool backupPrevious = false,
  }) async {
    entered?.complete();
    entered = null;
    await pause?.future;
    if (expected != content) throw StateError('Concurrent edit');
    content = value;
    writes++;
  }
}

class _Catalog extends MemoryCanvasNotes implements CanvasNotesCatalog {
  int refreshes = 0;
  bool failNext = false;
  @override
  Future<void> refreshCanvasNotes(String scopeId) async {
    refreshes++;
    if (failNext) {
      failNext = false;
      throw StateError('Catalog temporarily unavailable');
    }
  }
}

Future<(LifeGraphViewModel, _Board, _Catalog)> _open() async {
  final registry = GraphContributorRegistry();
  final builder = GraphBuilder(registry: registry, rootKind: 'sphere');
  final cards = GraphNodePresentationRegistry();
  final editors = GraphEditorRegistry();
  final commands = GraphCommandRegistry();
  final catalog = _Catalog();
  final data = createCanvasDocument(
    entities: [
      for (var i = 0; i < 2; i++)
        CanvasEntity(
          node: GraphNodeData(
            id: 'n$i',
            kind: 'task',
            title: 'Card $i',
            color: '#b8a8ca',
          ),
          position: GraphPoint(i * 200.0, 0),
          width: 176,
          height: 68,
        ),
    ],
    notes: [
      const CanvasNote(
        document: NoteDocument(id: 'note', text: 'Original'),
        x: 10,
        y: 120,
        width: 200,
        height: 100,
        index: 0,
      ),
    ],
    filePath: (path) => path,
    metadata: {'version': 1, 'canvasId': 'board', 'title': 'Board'},
  );
  data['foreign'] = {'preserved': true};
  final board = _Board(jsonEncode(data));
  final model = LifeGraphViewModel(
    spheresRepository: MemorySpheres(),
    positionsRepository: MemoryPositions(),
    notesRepository: catalog,
    graphBuilder: builder,
    nodePresentations: cards,
    nodeEditors: editors,
    commands: commands,
    obsidianRepository: null,
  );
  addTearDown(() async {
    if (board.pause case final gate? when !gate.isCompleted) gate.complete();
    await model.dispose();
    await builder.dispose();
    await registry.dispose();
    await commands.dispose();
    cards.dispose();
    editors.dispose();
  });
  await model.openCanvas(CanvasSummary.read('board', board.content)!, board);
  await model.flush();
  return (model, board, catalog);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'coalesces requests and saves camera without rebuilding notes or placements',
    () async {
      final (model, board, catalog) = await _open();
      model.setCanvasDisplayOptions(const CanvasDisplayOptions());
      await model.flush();
      final original = jsonDecode(board.content);
      final writes = board.writes;
      for (var i = 0; i < 30; i++) {
        model.commitMove('n0', -i.toDouble(), i.toDouble());
        model.setCanvasDisplayOptions(CanvasDisplayOptions(grid: i.isEven));
      }
      expect(board.writes, writes);
      await model.flush();
      expect(board.writes, writes + 1);
      final placed = jsonDecode(board.content);
      expect(placed['nodes'][0]['x'], -29);
      expect(placed['nodes'][0]['y'], 29);
      const camera = CanvasCameraState(centerX: -500, centerY: 400, zoom: .4);
      model.updateCanvasCamera(camera);
      await model.flush();
      final moved = jsonDecode(board.content);
      expect(moved['nodes'], placed['nodes']);
      expect(moved['edges'], original['edges']);
      expect(moved['foreign'], {'preserved': true});
      expect(moved['pulse']['displaySettings']['camera'], camera.toJson());
      expect(catalog.refreshes, 0);
      await model.updateNoteText('note', 'Changed');
      await model.flush();
      expect(catalog.refreshes, 1);
    },
  );

  test(
    'keeps content changes queued while a previous background write is in flight',
    () async {
      final (model, board, _) = await _open();
      board.pause = Completer<void>();
      board.entered = Completer<void>();
      model.commitMove('n0', 50, 60);
      final saving = model.flush();
      await board.entered!.future;
      model.commitMove('n1', -800, -900);
      model.setCanvasDisplayOptions(const CanvasDisplayOptions(grid: false));
      board.pause!.complete();
      await saving;
      await model.flush();
      final saved = jsonDecode(board.content);
      expect(saved['nodes'][0]['x'], 50);
      expect(saved['nodes'][1]['x'], -800);
      expect(saved['nodes'][1]['y'], -900);
      expect(saved['pulse']['displaySettings']['grid'], isFalse);
    },
  );

  test(
    'retries a failed note catalog refresh after the file was committed',
    () async {
      final (model, _, catalog) = await _open();
      catalog.failNext = true;
      await model.updateNoteText('note', 'Must be indexed');
      await expectLater(model.flush(), throwsStateError);
      expect(catalog.refreshes, 1);
      await model.flush();
      expect(catalog.refreshes, 2);
    },
  );
}
