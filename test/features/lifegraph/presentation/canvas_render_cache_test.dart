import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:rxdart/rxdart.dart';

void main() {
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
            onAction: (_) {},
            nodeBuilder: (_, _) => const ColoredBox(color: Colors.blue),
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
  });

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
}
