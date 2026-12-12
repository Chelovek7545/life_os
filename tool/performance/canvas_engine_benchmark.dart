// flutter build windows --profile --no-pub -t tool/performance/canvas_engine_benchmark.dart
// Runs synthetic data only. No app startup, database, preferences or sync.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/features/goals/presentation/goals_graph_ui.dart';
import 'package:life_os/features/projects/presentation/projects_graph_ui.dart';
import 'package:life_os/features/spheres/presentation/spheres_graph_ui.dart';
import 'package:life_os/features/tasks/presentation/tasks_graph_components.dart';
import 'package:life_os/l10n/app_localizations.dart';

void main() => runApp(
  MaterialApp(
    theme: AppTheme.darkTheme,
    locale: const Locale('ru'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const _EngineBenchmark(),
  ),
);

typedef _Trial = ({int nodes, int engine, int repeat});
final _counts =
    (Platform.environment['CANVAS_ENGINE_BENCH_COUNTS'] ?? '100,500,1000')
        .split(',')
        .map(int.parse)
        .toList();
final _seconds = int.parse(
  Platform.environment['CANVAS_ENGINE_BENCH_SECONDS'] ?? '6',
);

class _EngineBenchmark extends StatefulWidget {
  const _EngineBenchmark();
  @override
  State<_EngineBenchmark> createState() => _EngineBenchmarkState();
}

class _EngineBenchmarkState extends State<_EngineBenchmark>
    with SingleTickerProviderStateMixin {
  var _camera = GraphViewCamera();
  final _frames = <ui.FrameTiming>[];
  final _reports = <Map<String, Object?>>[];
  final _trials = <_Trial>[
    for (final count in _counts)
      for (var repeat = 0; repeat < 3; repeat++)
        // Alternate ordering to reduce warm-cache and thermal bias.
        for (final engine in repeat.isEven ? [1, 2] : [2, 1])
          (nodes: count, engine: engine, repeat: repeat + 1),
  ];
  late final Ticker _ticker = createTicker(_tick);
  late Stream<List<GraphNode>> _nodes;
  final _specs = [
    sphereGraphComponent,
    goalGraphComponent,
    projectGraphComponent,
    taskGraphComponent(setStatus: (_, _) async {}),
  ];
  int _trial = 0, _start = 0, _end = 0;
  bool _running = false;
  Offset _cursor = Offset.zero;
  double _initialZoom = 1;
  _Trial get current => _trials[_trial];
  final _output = File(
    Platform.environment['CANVAS_ENGINE_BENCH_OUTPUT'] ??
        '.dart_tool/canvas-engine-results.json',
  );

  GraphNodeComponentSpec spec(GraphNode node) =>
      _specs[node.index % _specs.length];

  void _makeNodes() {
    final columns = math.sqrt(current.nodes).ceil();
    _nodes = Stream.value([
      for (var i = 0; i < current.nodes; i++)
        GraphNode(
          id: 'n$i',
          label: 'Карточка $i — план на неделю',
          index: i,
          depth: i % 4,
          parentId: i < columns ? null : 'n${i - columns}',
          predecessorIds: i % 4 == 1 ? ['n${i - 1}'] : const [],
          position: Offset((i % columns) * 220, (i ~/ columns) * 180),
          size: _specs[i % 4].size,
        ),
    ]);
  }

  GraphNodeData data(NodeState s) => GraphNodeData(
    id: s.node.id,
    kind: spec(s.node).kind,
    title: s.node.label,
    color: ['#FF5C00', '#B78AFF', '#58A6FF', '#34D3A6'][s.node.depth],
    attributes: {
      'taskStatus': s.node.index % 8 == 3 ? 'done' : 'inProgress',
      'durationMinutes': 75,
      'dueDate': DateTime(2026, 12, 25),
    },
  );

  GraphNodeInteraction interaction(NodeState s) => GraphNodeInteraction(
    size: s.size,
    selected: s.selected,
    hasChildren: s.hasChildren,
    collapsed: s.collapsed,
    hiddenCount: s.hiddenCount,
    accent: s.accent,
    select: s.select,
    toggleCollapse: s.toggleCollapse,
    dragStart: s.dragStart,
    dragUpdate: s.dragUpdate,
    dragEnd: s.dragEnd,
    addChild: s.addChild,
    startConnection: s.startConnection,
    descendantProgress: (completed: 2, total: 5),
  );

  @override
  void initState() {
    super.initState();
    _makeNodes();
    WidgetsBinding.instance.addTimingsCallback(_record);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_prepare()));
  }

  void _record(List<ui.FrameTiming> frames) => _frames.addAll(frames);

  Future<void> _prepare() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    _camera.fitView(animate: false);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    _cursor = _camera.screenViewport!.center;
    _initialZoom = _camera.scale.value;
    _frames.clear();
    _start = _end = 0;
    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomStartEvent(pointer: 77, position: _cursor),
    );
    _running = true;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    if (!_running) return;
    // Two seconds of the same motion warm up text, paths and raster caches.
    if (_start == 0 && elapsed >= const Duration(seconds: 2)) {
      _start = developer.Timeline.now;
    }
    if (_start > 0 && developer.Timeline.now - _start >= _seconds * 1000000) {
      _end = developer.Timeline.now;
      _running = false;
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
        pan: Offset(math.sin(phase) * 100, math.cos(phase) * 50),
        scale: 1 + .18 * math.sin(phase / 2),
      ),
    );
  }

  Future<void> _finish() async {
    // FrameTiming arrives in batches. Include raster work completed later.
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    final frames = _frames.where((frame) {
      final start = frame.timestampInMicroseconds(ui.FramePhase.buildStart);
      return start >= _start && start < _end;
    }).toList();
    double percentile(Iterable<int> values, double fraction) {
      final sorted = values.toList()..sort();
      return sorted.isEmpty
          ? 0
          : sorted[((sorted.length - 1) * fraction).round()] / 1000;
    }

    final hz = ui.PlatformDispatcher.instance.views.first.display.refreshRate;
    final budget = 1000000 / hz;
    final seconds = (_end - _start) / 1000000;
    final view = View.of(context);
    final report = <String, Object?>{
      'engine': current.engine,
      'nodes': current.nodes,
      'repeat': current.repeat,
      'valid':
          _start > 0 &&
          frames.length >= 15 &&
          seconds >= _seconds &&
          seconds < _seconds + 3,
      'seconds': seconds,
      'frames': frames.length,
      'produced_fps': frames.length / seconds,
      'display_hz': hz,
      'physical_viewport': [view.physicalSize.width, view.physicalSize.height],
      'device_pixel_ratio': view.devicePixelRatio,
      'initial_zoom': _initialZoom,
      'ui_p50_ms': percentile(
        frames.map((f) => f.buildDuration.inMicroseconds),
        .5,
      ),
      'ui_p95_ms': percentile(
        frames.map((f) => f.buildDuration.inMicroseconds),
        .95,
      ),
      'raster_p50_ms': percentile(
        frames.map((f) => f.rasterDuration.inMicroseconds),
        .5,
      ),
      'raster_p95_ms': percentile(
        frames.map((f) => f.rasterDuration.inMicroseconds),
        .95,
      ),
      'frames_over_refresh_budget': frames
          .where(
            (f) =>
                f.buildDuration.inMicroseconds > budget ||
                f.rasterDuration.inMicroseconds > budget,
          )
          .length,
      'raster_over_16_7ms': frames
          .where((f) => f.rasterDuration.inMicroseconds > 16667)
          .length,
    };
    _reports.add(report);
    await _output.parent.create(recursive: true);
    await _output.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'mode': const bool.fromEnvironment('dart.vm.profile')
            ? 'profile'
            : 'other',
        'scenario':
            'pan and zoom, fit all nodes, no attachments, animations disabled',
        'warmup_motion_seconds': 2,
        'requested_seconds': _seconds,
        'complete': _trial == _trials.length - 1,
        'trials': _reports,
      }),
      flush: true,
    );
    if (_trial == _trials.length - 1) {
      exit(_reports.every((r) => r['valid'] == true) ? 0 : 1);
    }
    setState(() {
      _trial++;
      _camera = GraphViewCamera();
      _makeNodes();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_prepare()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_record);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Canvas Profile · Engine ${current.engine} · ${current.nodes} cards · ${current.repeat}/3',
      ),
    ),
    body: GraphView(
      key: ValueKey(_trial),
      nodes: _nodes,
      camera: _camera,
      unbounded: true,
      animateTransitions: false,
      showControls: false,
      canStartConnection: (_) => true,
      canConnect: (a, b) => a != b,
      onConnect: (_, _) {},
      nodeBuilder: (context, s) => graphNodePresentation(
        spec(s.node),
      ).builder(context, data(s), interaction(s)),
      nodePainterBuilder: current.engine == 1
          ? null
          : (context, s) =>
                paintGraphCard(context, data(s), interaction(s), spec(s.node)),
      sceneCardAdapter: current.engine == 1
          ? null
          : (painter) {
              final p = painter as GraphCardPainter;
              return GraphSceneCard(
                checked: p.node.attributes['taskStatus'] == 'done',
                setCheckProgress: (value) => p.checkProgress = value,
                paint: p.paintInteractive,
                regions: p.interactiveRegions,
                plus: p.plusBounds,
                remove: p.removeBounds,
              );
            },
    ),
  );
}
