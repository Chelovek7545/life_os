// flutter test --no-pub tool/performance/canvas_save_benchmark_test.dart
// Synthetic in-memory board; never opens app storage or sync.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:lifegraph_plugin/canvas_document.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:notes_api/notes_api.dart';
import '../../test/support/memory_graph_sources.dart';

class Board implements CanvasBoardSession {
  Board(this.raw);
  String raw;
  int writes = 0;
  @override
  String get path => 'synthetic.canvas';
  @override
  String notePath(String path) => path;
  @override
  String resolveNote(String path) => path;
  @override
  Future<String?> read() async => raw;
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
    if (expected != raw) throw StateError('Conflict');
    raw = value;
    writes++;
  }
}

class _EventLoopProbe {
  _EventLoopProbe() {
    timer = Timer.periodic(const Duration(milliseconds: 2), (_) => sample());
  }
  final clock = Stopwatch()..start();
  late final Timer timer;
  int previous = 0;
  int maxGap = 0;
  void sample() {
    final now = clock.elapsedMicroseconds;
    final gap = now - previous;
    if (gap > maxGap) maxGap = gap;
    previous = now;
  }

  double finish() {
    sample();
    timer.cancel();
    return maxGap / 1000;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('in-memory canvas costs without storage or rendering', () async {
    final results = <Map<String, Object?>>[];
    for (final count in [200, 1000, 3000, 6000]) {
      final registry = GraphContributorRegistry();
      final builder = GraphBuilder(registry: registry, rootKind: 'sphere');
      final presentations = GraphNodePresentationRegistry();
      final editors = GraphEditorRegistry();
      final commands = GraphCommandRegistry();
      final data = createCanvasDocument(
        entities: [
          for (var i = 0; i < count; i++)
            CanvasEntity(
              node: GraphNodeData(
                id: 'n$i',
                kind: 'task',
                title: 'Card $i',
                color: '#b8a8ca',
                parentId: i == 0 ? null : 'n${(i - 1) ~/ 4}',
              ),
              position: GraphPoint((i % 80) * 200.0, (i ~/ 80) * 100.0),
              width: 176,
              height: 68,
            ),
        ],
        notes: [],
        filePath: (path) => path,
        metadata: {'version': 1, 'canvasId': 'bench', 'title': 'Synthetic'},
      );
      final board = Board(jsonEncode(data));
      final model = LifeGraphViewModel(
        spheresRepository: MemorySpheres(),
        positionsRepository: MemoryPositions(),
        notesRepository: MemoryCanvasNotes(),
        graphBuilder: builder,
        nodePresentations: presentations,
        nodeEditors: editors,
        commands: commands,
        obsidianRepository: null,
      );
      await model.openCanvas(CanvasSummary.read('bench', board.raw)!, board);
      for (var warm = 0; warm < 4; warm++) {
        model.setCanvasDisplayOptions(const CanvasDisplayOptions());
        await model.flush();
      }
      final schedule = <int>[];
      final persist = <int>[];
      final metadataGaps = <double>[];
      for (var pass = 0; pass < 9; pass++) {
        final probe = _EventLoopProbe();
        final clock = Stopwatch()..start();
        model.setCanvasDisplayOptions(CanvasDisplayOptions(grid: pass.isEven));
        schedule.add(clock.elapsedMicroseconds);
        clock.reset();
        await model.flush();
        persist.add(clock.elapsedMicroseconds);
        metadataGaps.add(probe.finish());
      }
      schedule.sort();
      persist.sort();
      final contentSchedule = <int>[];
      final contentPersist = <int>[];
      final contentGaps = <double>[];
      for (var pass = 0; pass < 9; pass++) {
        final probe = _EventLoopProbe();
        final clock = Stopwatch()..start();
        model.commitMove('n0', -pass.toDouble(), pass.toDouble());
        contentSchedule.add(clock.elapsedMicroseconds);
        clock.reset();
        await model.flush();
        contentPersist.add(clock.elapsedMicroseconds);
        contentGaps.add(probe.finish());
      }
      contentSchedule.sort();
      contentPersist.sort();
      metadataGaps.sort();
      contentGaps.sort();
      final row = <String, Object?>{
        'cards': count,
        'schedule_median_ms': schedule[schedule.length ~/ 2] / 1000,
        'persist_median_ms': persist[persist.length ~/ 2] / 1000,
        'schedule_max_ms': schedule.last / 1000,
        'persist_max_ms': persist.last / 1000,
        'file_bytes': board.raw.length,
        'content_schedule_median_ms':
            contentSchedule[contentSchedule.length ~/ 2] / 1000,
        'content_persist_median_ms':
            contentPersist[contentPersist.length ~/ 2] / 1000,
        'metadata_event_loop_gap_p50_ms':
            metadataGaps[metadataGaps.length ~/ 2],
        'content_event_loop_gap_p50_ms': contentGaps[contentGaps.length ~/ 2],
      };
      results.add(row);
      stdout.writeln(jsonEncode(row));
      await model.dispose();
      await builder.dispose();
      await registry.dispose();
      await commands.dispose();
      editors.dispose();
      presentations.dispose();
    }
    await File(
      const String.fromEnvironment(
        'CANVAS_SAVE_BENCH_OUTPUT',
        defaultValue: '.dart_tool/canvas-save-benchmark.json',
      ),
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(results));
  });
}
