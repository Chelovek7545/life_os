// flutter run -d windows --profile --no-pub -t tool/performance/canvas_frame_benchmark.dart
// Synthetic scene only. Does not initialize app storage, settings or sync.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';

void main() => runApp(const MaterialApp(home: _Benchmark()));

class _Benchmark extends StatefulWidget {
  const _Benchmark();
  @override
  State<_Benchmark> createState() => _BenchmarkState();
}

class _BenchmarkState extends State<_Benchmark>
    with SingleTickerProviderStateMixin {
  final _camera = GraphViewCamera();
  final _cache = CanvasAttachmentCache();
  final _frames = <ui.FrameTiming>[];
  late final _nodes = Stream.value([
    for (var index = 0; index < 80; index++)
      GraphNode(
        id: 'n$index',
        label: 'Project / task $index',
        index: index,
        depth: index ~/ 10,
        parentId: index < 10 ? null : 'n${index - 10}',
        predecessorIds: index % 4 == 1 ? ['n${index - 1}'] : const [],
        position: Offset(500 + (index % 10) * 190, (index ~/ 10) * 110),
        size: const Size(160, 84),
      ),
  ]);
  late final _notes = Stream.value([
    for (var index = 0; index < 3; index++)
      GraphNote(
        id: 'table$index',
        index: index,
        text: 'Table $index',
        position: Offset(0, index * 270),
        size: const Size(420, 250),
        isReadOnly: true,
      ),
  ]);
  late final _csv = Uint8List.fromList(
    utf8.encode(
      [
        for (var row = 0; row < 100; row++)
          [for (var col = 0; col < 12; col++) 'Cell $row:$col'].join(','),
      ].join('\n'),
    ),
  );
  late final Ticker _ticker;
  var _start = 0;
  var _end = 0;
  var _running = false;
  Offset _cursor = Offset.zero;

  Future<Uint8List> _read(String _) async => _csv;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_record);
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      _camera.fitView(animate: false);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      _cursor = _camera.screenViewport!.center;
      _start = developer.Timeline.now;
      _running = true;
      GestureBinding.instance.handlePointerEvent(
        PointerPanZoomStartEvent(pointer: 77, position: _cursor),
      );
      _ticker.start();
    });
  }

  void _record(List<ui.FrameTiming> frames) => _frames.addAll(frames);

  void _tick(Duration elapsed) {
    if (!_running) return;
    if (elapsed >= const Duration(seconds: 5)) {
      _running = false;
      _end = developer.Timeline.now;
      _ticker.stop();
      GestureBinding.instance.handlePointerEvent(
        PointerPanZoomEndEvent(pointer: 77, position: _cursor),
      );
      unawaited(_finish());
      return;
    }
    final phase = elapsed.inMicroseconds / 1000000 * math.pi;
    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomUpdateEvent(
        pointer: 77,
        position: _cursor,
        pan: Offset(math.sin(phase) * 130, math.cos(phase) * 65),
      ),
    );
  }

  Future<void> _finish() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final frames = _frames.where((frame) {
      final time = frame.timestampInMicroseconds(ui.FramePhase.buildStart);
      return time >= _start && time <= _end;
    }).toList();
    double percentile(Iterable<int> values, double fraction) {
      final sorted = values.toList()..sort();
      return sorted.isEmpty
          ? 0
          : sorted[((sorted.length - 1) * fraction).round()] / 1000;
    }

    final report = {
      'mode': const bool.fromEnvironment('dart.vm.profile')
          ? 'profile'
          : const bool.fromEnvironment('dart.vm.product')
          ? 'release'
          : 'debug',
      'scene_nodes': 80,
      'scene_tables': 3,
      'display_hz':
          ui.PlatformDispatcher.instance.views.first.display.refreshRate,
      'frames': frames.length,
      'seconds': (_end - _start) / 1000000,
      'fps': frames.length / ((_end - _start) / 1000000),
      'ui_p50_ms': percentile(
        frames.map((frame) => frame.buildDuration.inMicroseconds),
        .5,
      ),
      'ui_p95_ms': percentile(
        frames.map((frame) => frame.buildDuration.inMicroseconds),
        .95,
      ),
      'raster_p50_ms': percentile(
        frames.map((frame) => frame.rasterDuration.inMicroseconds),
        .5,
      ),
      'raster_p95_ms': percentile(
        frames.map((frame) => frame.rasterDuration.inMicroseconds),
        .95,
      ),
      'over_16_7ms': frames
          .where(
            (frame) =>
                frame.buildDuration.inMicroseconds > 16667 ||
                frame.rasterDuration.inMicroseconds > 16667,
          )
          .length,
    };
    final file = File(
      const String.fromEnvironment(
        'CANVAS_BENCH_OUTPUT',
        defaultValue: '.dart_tool/canvas-frame-benchmark.json',
      ),
    );
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(report),
      flush: true,
    );
    // Exits only this synthetic runner, which never opens user data.
    exit(frames.isEmpty ? 1 : 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_record);
    _ticker.dispose();
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Canvas benchmark — synthetic data only')),
    body: GraphView(
      nodes: _nodes,
      notes: _notes,
      camera: _camera,
      unbounded: true,
      animateTransitions: false,
      showControls: false,
      onAction: (_) {},
      noteBuilder: (context, state) => DefaultNoteCard(
        state: state,
        theme: GraphViewTheme.deep,
        title: state.text,
        interactivePreview: true,
        preview: CanvasAttachmentPreview(
          path: '${state.note.id}.csv',
          read: _read,
          cache: _cache,
          scrollableTable: true,
        ),
      ),
    ),
  );
}
