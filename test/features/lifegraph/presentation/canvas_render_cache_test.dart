import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide SelectAction;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:rxdart/rxdart.dart';

void main() {
  testWidgets(
    'small zoom steps reuse cards while frame resize handles track scale',
    (tester) async {
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([
        for (var i = 0; i < 80; i++)
          GraphNode(
            id: 'n$i',
            label: 'Card $i',
            index: i,
            depth: 0,
            parentId: null,
            position: Offset((i % 10) * 35.0, (i ~/ 10) * 25.0),
            size: const Size(32, 22),
          ),
      ]);
      final notes = BehaviorSubject<List<GraphNote>>.seeded([
        GraphNote(
          id: 'note',
          text: 'Note',
          index: 0,
          position: const Offset(380, 100),
          size: const Size(100, 100),
        ),
      ]);
      final frames = ValueNotifier([
        const GraphFrame(
          id: 'group',
          label: 'Group',
          bounds: Rect.fromLTWH(-50, -50, 550, 300),
        ),
      ]);
      addTearDown(nodes.close);
      addTearDown(notes.close);
      addTearDown(frames.dispose);
      final camera = GraphViewCamera();
      var checks = 0;
      var nodeBuilds = 0;
      var noteBuilds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            notes: notes,
            frames: frames,
            camera: camera,
            initialViewport: (center: const Offset(170, 100), scale: 1),
            unbounded: true,
            animateTransitions: false,
            showControls: false,
            startFrameResize: (_, _) => null,
            nodeContentRevision: (_) {
              checks++;
              return 0;
            },
            nodeBuilder: (_, _) {
              nodeBuilds++;
              return const ColoredBox(color: Colors.blue);
            },
            noteBuilder: (_, _) {
              noteBuilds++;
              return const ColoredBox(color: Colors.green);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      checks = nodeBuilds = noteBuilds = 0;
      for (var step = 1; step <= 20; step++) {
        final scale = 1 + .002 * step;
        camera.restoreViewport((center: const Offset(170, 100), scale: scale));
        await tester.pump();
        final handle = find.byKey(
          const ValueKey(('group', Alignment.centerRight)),
        );
        expect(tester.getSize(handle).width * scale, closeTo(9, .001));
        expect(camera.scale.value, closeTo(scale, 1e-10));
      }
      expect(checks, 0);
      expect(nodeBuilds, 0);
      expect(noteBuilds, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'grid density updates during a cached zoom across its spacing threshold',
    (tester) async {
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([]);
      addTearDown(nodes.close);
      final camera = GraphViewCamera();
      final key = GlobalKey();
      Widget buildGraph() => MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: GraphView(
            nodes: nodes,
            camera: camera,
            initialViewport: (center: const Offset(-170, -100), scale: .189),
            unbounded: true,
            animateTransitions: false,
            showControls: false,
          ),
        ),
      );
      await tester.pumpWidget(buildGraph());
      await tester.pumpAndSettle();
      camera.restoreViewport((center: const Offset(-170, -100), scale: .192));
      await tester.pumpAndSettle();
      Future<List<int>> pixels() async => (await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          return data.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      }))!;
      final cached = await pixels();
      // Rebuilding at the same camera position must produce identical pixels.
      await tester.pumpWidget(buildGraph());
      await tester.pumpAndSettle();
      expect(listEquals(cached, await pixels()), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'zooming in replaces the large buffered scene with nearby cards',
    (tester) async {
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([
        for (var i = 0; i < 2; i++)
          GraphNode(
            id: '$i',
            label: 'Card $i',
            index: i,
            depth: 0,
            parentId: null,
            position: Offset(i * 100000.0, 0),
            size: const Size(150, 100),
          ),
      ]);
      addTearDown(nodes.close);
      final camera = GraphViewCamera();
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            showControls: false,
            animateTransitions: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Card 1'), findsOneWidget);
      camera.restoreViewport((center: const Offset(75, 50), scale: 1));
      await tester.pumpAndSettle();
      expect(find.text('Card 0'), findsOneWidget);
      expect(find.text('Card 1'), findsNothing);
      camera.restoreViewport((center: const Offset(75, 50), scale: .003));
      await tester.pumpAndSettle();
      expect(find.text('Card 0'), findsOneWidget);
      expect(find.text('Card 1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('cached edges follow moved nodes and camera translation', (
    tester,
  ) async {
    final nodes = BehaviorSubject<List<GraphNode>>.seeded([
      GraphNode(
        id: 'a',
        label: '',
        index: 0,
        depth: 0,
        parentId: null,
        position: const Offset(100, 150),
        size: const Size(80, 50),
      ),
      GraphNode(
        id: 'b',
        label: '',
        index: 1,
        depth: 1,
        parentId: 'a',
        position: const Offset(420, 150),
        size: const Size(80, 50),
      ),
    ]);
    addTearDown(nodes.close);
    final key = GlobalKey();
    final camera = GraphViewCamera();
    var builds = 0;
    var layouts = 0;
    final actions = <GraphAction>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            animateTransitions: false,
            showControls: false,
            showGrid: false,
            straightEdges: true,
            onAction: actions.add,
            nodeBuilder: (_, state) {
              builds++;
              return GestureDetector(
                key: ValueKey('body-${state.node.id}'),
                supportedDevices: const {
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.touch,
                },
                dragStartBehavior: DragStartBehavior.down,
                onPanStart: state.dragStart,
                onPanUpdate: state.dragUpdate,
                onPanEnd: state.dragEnd,
                onTap: state.select,
                child: LayoutBuilder(
                  builder: (_, _) {
                    layouts++;
                    return const ColoredBox(color: Colors.blue);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    camera.focusCard('a');
    await tester.pumpAndSettle();
    Offset middle() {
      final a = camera.screenBoundsOfNode('a')!;
      final b = camera.screenBoundsOfNode('b')!;
      return (Offset(a.right + 18 * camera.scale.value, a.center.dy) +
              Offset(b.left - 8 * camera.scale.value, b.center.dy)) /
          2;
    }

    Future<bool> hasEdge(
      Offset point,
    ) async => (await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final picture = await boundary.toImage(pixelRatio: 1);
      try {
        final bytes = (await picture.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final local = boundary.globalToLocal(point);
        final index = (local.dy.round() * picture.width + local.dx.round()) * 4;
        final canvas = GraphViewTheme.deep.canvas;
        return (bytes.getUint8(index) - (canvas.r * 255).round()).abs() +
                (bytes.getUint8(index + 1) - (canvas.g * 255).round()).abs() +
                (bytes.getUint8(index + 2) - (canvas.b * 255).round()).abs() >
            30;
      } finally {
        picture.dispose();
      }
    }))!;
    final old = middle();
    expect(await hasEdge(old), isTrue);
    nodes.add([
      nodes.value.first,
      GraphNode(
        id: 'b',
        label: '',
        index: 1,
        depth: 1,
        parentId: 'a',
        position: const Offset(420, 270),
        size: const Size(80, 50),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(await hasEdge(middle()), isTrue);
    expect(await hasEdge(old), isFalse);
    final trackpad = TestPointer(51, PointerDeviceKind.trackpad);
    const cursor = Offset(400, 300);
    await tester.sendEventToBinding(trackpad.panZoomStart(cursor));
    await tester.sendEventToBinding(
      trackpad.panZoomUpdate(cursor, pan: const Offset(36, 18)),
    );
    await tester.sendEventToBinding(
      trackpad.panZoomUpdate(cursor, pan: const Offset(65, 30)),
    );
    await tester.sendEventToBinding(trackpad.panZoomEnd());
    await tester.pumpAndSettle();
    expect(await hasEdge(middle()), isTrue);

    // Let selection and pinning settle, then inspect the scene before release.
    expect(actions.whereType<MoveAction>(), isEmpty);
    final card = find.byKey(const ValueKey('body-a'));
    final drag = await tester.startGesture(
      tester.getCenter(card),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(0, 50));
    await tester.pumpAndSettle();
    expect(actions.whereType<MoveAction>(), isNotEmpty);
    final before = tester.getCenter(card);
    final previousEdge = middle();
    builds = layouts = 0;
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(const Offset(0, 20));
      await tester.pump();
    }
    expect(tester.getCenter(card).dy, closeTo(before.dy + 100, .01));
    expect(await hasEdge(previousEdge), isFalse);
    expect(await hasEdge(middle()), isTrue);
    expect(builds, 0);
    expect(layouts, 0);
    await drag.up();
    await tester.pumpAndSettle();
    expect(actions.whereType<MoveEndAction>().single.id, 'a');
    actions.clear();
    await tester.tapAt(before + const Offset(0, 100));
    await tester.pump();
    expect(actions.whereType<SelectAction>().last.id, 'a');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'folding the top card exposes the hit target and semantics below',
    (tester) async {
      final camera = GraphViewCamera();
      final taps = <String>[];
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([
        for (final id in ['root', 'back', 'front'])
          GraphNode(
            id: id,
            label: id,
            index: 0,
            depth: id == 'front' ? 1 : 0,
            parentId: id == 'front' ? 'root' : null,
            position: Offset(id == 'root' ? -260 : -80, -40),
          ),
      ]);
      addTearDown(nodes.close);
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            showControls: false,
            animateTransitions: true,
            initialViewport: (center: Offset.zero, scale: 1.25),
            nodeBuilder: (_, state) => GestureDetector(
              onTap: () => taps.add(state.node.id),
              child: ColoredBox(
                color: Colors.blue,
                child: Text(state.node.label),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final point = camera.screenBoundsOfNode('front')!.center;
      await tester.tapAt(point);
      expect(taps, ['front']);
      camera.toggleBranch('root');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(taps, ['front', 'back']);
      expect(find.semantics.byLabel('front'), findsNothing);
      await tester.tapAt(point);
      expect(taps.last, 'back');
      camera.toggleBranch('root');
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('front'), findsOne);
      await tester.tapAt(point);
      expect(taps, ['front', 'back', 'back', 'front']);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('cached note builders still receive inherited theme changes', (
    tester,
  ) async {
    final nodes = BehaviorSubject<List<GraphNode>>.seeded([]);
    final notes = BehaviorSubject<List<GraphNote>>.seeded([
      GraphNote(
        id: 'sheet',
        index: 0,
        text: '',
        position: const Offset(100, 100),
        size: const Size(300, 180),
      ),
    ]);
    final dark = ValueNotifier(false);
    addTearDown(nodes.close);
    addTearDown(notes.close);
    addTearDown(dark.dispose);
    final graph = GraphView(
      nodes: nodes,
      notes: notes,
      unbounded: true,
      animateTransitions: false,
      onAction: (_) {},
      noteBuilder: (context, state) => Text(Theme.of(context).brightness.name),
    );
    await tester.pumpWidget(
      ValueListenableBuilder<bool>(
        valueListenable: dark,
        child: graph,
        builder: (context, value, child) => MaterialApp(
          theme: value ? ThemeData.dark() : ThemeData.light(),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('light'), findsOneWidget);
    dark.value = true;
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
  });

  testWidgets('camera movement reuses note content and data updates rebuild it', (
    tester,
  ) async {
    final nodes = BehaviorSubject<List<GraphNode>>.seeded([
      GraphNode(
        id: 'node',
        label: 'Node before',
        parentId: null,
        index: 0,
        depth: 0,
        position: const Offset(600, 200),
        size: const Size(100, 100),
      ),
    ]);
    final notes = BehaviorSubject<List<GraphNote>>.seeded([
      GraphNote(
        id: 'sheet',
        index: 0,
        text: 'Before',
        position: const Offset(200, 200),
        size: const Size(400, 300),
      ),
    ]);
    addTearDown(nodes.close);
    addTearDown(notes.close);
    final camera = GraphViewCamera();
    var builds = 0;
    var nodeBuilds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: GraphView(
          nodes: nodes,
          notes: notes,
          camera: camera,
          unbounded: true,
          animateTransitions: false,
          onAction: (_) {},
          nodeBuilder: (context, state) {
            nodeBuilds++;
            return GestureDetector(
              onTap: state.select,
              child: Text('${state.node.label}:${state.selected}'),
            );
          },
          noteBuilder: (context, state) {
            builds++;
            return DefaultNoteCard(
              state: state,
              theme: GraphViewTheme.deep,
              preview: Text(state.text),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    camera.focusCard('sheet', note: true);
    await tester.pumpAndSettle();
    builds = 0;
    nodeBuilds = 0;
    final before = camera.viewportCenter!;
    final cursor = tester.getCenter(find.byType(DefaultNoteCard));
    final pointer = TestPointer(3, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pointer.panZoomStart(cursor));
    for (var index = 1; index <= 20; index++) {
      await tester.sendEventToBinding(
        pointer.panZoomUpdate(cursor, pan: Offset(index * 3, index * 2)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.sendEventToBinding(pointer.panZoomEnd());
    await tester.pumpAndSettle();
    expect(camera.viewportCenter!.dx, lessThan(before.dx));
    // A work-count check, independent of host timing or the selected build mode.
    debugPrint('note builds during 20 camera updates: $builds');
    expect(builds, 0);
    expect(nodeBuilds, 0);
    nodes.add([
      GraphNode(
        id: 'node',
        label: 'Node after',
        parentId: null,
        index: 0,
        depth: 0,
        position: const Offset(600, 200),
        size: const Size(100, 100),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Node after:false'), findsOneWidget);
    expect(nodeBuilds, greaterThan(0));
    await tester.tap(find.text('Node after:false'));
    await tester.pumpAndSettle();
    expect(find.text('Node after:true'), findsOneWidget);
    notes.add([
      GraphNote(
        id: 'sheet',
        index: 0,
        text: 'After',
        position: const Offset(200, 200),
        size: const Size(400, 300),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('After'), findsOneWidget);
    expect(builds, greaterThan(0));
  });

  testWidgets(
    'selection, data changes and dragging reuse unrelated card content',
    (tester) async {
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([
        for (var i = 0; i < 3; i++)
          GraphNode(
            id: '$i',
            label: 'Card $i',
            index: i,
            depth: 0,
            parentId: null,
            position: Offset(100 + i * 230.0, 200),
            size: const Size(150, 100),
          ),
      ]);
      addTearDown(nodes.close);
      final camera = GraphViewCamera();
      final builds = <String, int>{};
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            animateTransitions: false,
            showControls: false,
            nodeBuilder: (_, state) {
              builds.update(
                state.node.id,
                (value) => value + 1,
                ifAbsent: () => 1,
              );
              return GestureDetector(
                key: ValueKey('content-${state.node.id}'),
                onTap: state.select,
                onPanStart: state.dragStart,
                onPanUpdate: state.dragUpdate,
                onPanEnd: state.dragEnd,
                child: ColoredBox(
                  color: state.selected ? Colors.red : Colors.blue,
                  child: Text(state.node.label),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      camera.focusCard('1', zoom: true);
      await tester.pumpAndSettle();
      builds.clear();
      await tester.tap(find.byKey(const ValueKey('content-0')));
      await tester.pumpAndSettle();
      expect(builds['0'], greaterThan(0));
      expect(builds['2'] ?? 0, 0);
      builds.clear();
      await tester.tap(find.byKey(const ValueKey('content-1')));
      await tester.pumpAndSettle();
      expect(builds['2'] ?? 0, 0);
      builds.clear();
      nodes.add([
        for (final node in nodes.value)
          GraphNode(
            id: node.id,
            label: node.id == '1' ? 'Updated' : node.label,
            index: node.index,
            depth: node.depth,
            parentId: node.parentId,
            size: node.size,
            position: node.position,
          ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Updated'), findsOneWidget);
      expect(builds['2'] ?? 0, 0);
      builds.clear();
      await tester.drag(
        find.byKey(const ValueKey('content-1')),
        const Offset(30, 20),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(builds['1'], greaterThan(0));
      expect(builds['2'] ?? 0, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
