import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/features/tasks/presentation/tasks_graph_components.dart';
import 'package:tasks_api/tasks_api.dart';

void main() {
  testWidgets(
    'checkbox animates both directions and settles with reduced motion',
    (tester) async {
      final camera = GraphViewCamera();
      final nodes = Stream.value([
        GraphNode(
          id: 'check',
          label: 'Animated check',
          index: 0,
          depth: 0,
          parentId: null,
          position: Offset.zero,
          size: const Size(160, 120),
        ),
      ]);
      var done = false;
      var reduced = false;
      late StateSetter update;
      final progress = <double>[];
      final spec = taskGraphComponent(
        setStatus: (_, status) async {
          update(() => done = status == TaskStatus.done);
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: GraphView(
                  nodes: nodes,
                  camera: camera,
                  unbounded: true,
                  showControls: false,
                  initialViewport: (center: const Offset(80, 60), scale: 1),
                  nodeContentRevision: (_) => done,
                  nodePainterBuilder: (context, s) => paintGraphCard(
                    context,
                    GraphNodeData(
                      id: 'check',
                      kind: 'task',
                      title: 'Animated check',
                      color: '#34D3A6',
                      attributes: {'taskStatus': done ? 'done' : 'inProgress'},
                    ),
                    GraphNodeInteraction(
                      size: s.size,
                      selected: s.selected,
                      hasChildren: false,
                      collapsed: false,
                      hiddenCount: 0,
                      accent: s.accent,
                      select: s.select,
                      toggleCollapse: s.toggleCollapse,
                      dragStart: s.dragStart,
                      dragUpdate: s.dragUpdate,
                      dragEnd: s.dragEnd,
                    ),
                    spec,
                  ),
                  sceneCardAdapter: (painter) {
                    final p = painter as GraphCardPainter;
                    return GraphSceneCard(
                      paint: p.paintInteractive,
                      regions: p.interactiveRegions,
                      checked: p.node.attributes['taskStatus'] == 'done',
                      setCheckProgress: (value) {
                        progress.add(value);
                        p.checkProgress = value;
                      },
                    );
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final point =
          camera.screenBoundsOfNode('check')!.centerLeft + const Offset(22, -4);
      await tester.tapAt(point);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(done, isTrue);
      expect(progress.last, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(progress.last, 1);
      await tester.tapAt(point);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(done, isFalse);
      expect(progress.last, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(progress.last, 0);
      update(() {
        reduced = true;
        done = true;
      });
      await tester.pumpAndSettle();
      expect(progress.last, 1);
      expect(tester.binding.transientCallbackCount, 0);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(GraphNodeCard), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a painted task can be completed with animations off', (
    tester,
  ) async {
    final camera = GraphViewCamera();
    final changes = <(String, TaskStatus)>[];
    final spec = taskGraphComponent(
      setStatus: (id, status) async {
        changes.add((id, status));
      },
    );
    final node = GraphNode(
      id: 'task',
      label: 'Задача',
      index: 0,
      depth: 0,
      parentId: null,
      position: Offset.zero,
      size: spec.size,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GraphView(
          nodes: Stream.value([node]),
          camera: camera,
          unbounded: true,
          showControls: false,
          animateTransitions: false,
          initialViewport: (center: spec.size.center(Offset.zero), scale: .5),
          nodePainterBuilder: (context, s) => paintGraphCard(
            context,
            GraphNodeData(
              id: node.id,
              kind: spec.kind,
              title: node.label,
              color: '#34D3A6',
              attributes: const {'taskStatus': 'inProgress'},
            ),
            GraphNodeInteraction(
              size: s.size,
              selected: s.selected,
              hasChildren: false,
              collapsed: false,
              hiddenCount: 0,
              accent: s.accent,
              select: s.select,
              toggleCollapse: s.toggleCollapse,
              dragStart: s.dragStart,
              dragUpdate: s.dragUpdate,
              dragEnd: s.dragEnd,
            ),
            spec,
          ),
          sceneCardAdapter: (painter) {
            final p = painter as GraphCardPainter;
            return GraphSceneCard(
              paint: p.paintInteractive,
              regions: p.interactiveRegions,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);
    final box = camera.screenBoundsOfNode(node.id)!;
    await tester.tapAt(box.centerLeft + const Offset(11, -2));
    await tester.pumpAndSettle();
    expect(changes, [('task', TaskStatus.done)]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'one interactive layer paints selected cards, animates, and routes gestures',
    (tester) async {
      final camera = GraphViewCamera();
      const center = Offset(220, 100);
      final nodes = Stream.value([
        for (var i = 0; i < 2; i++)
          GraphNode(
            id: '$i',
            label: 'Card $i',
            index: i,
            depth: i,
            parentId: i == 0 ? null : '0',
            position: Offset(20 + i * 240, 40),
            size: const Size(160, 120),
          ),
      ]);
      final links = <(String, String)>[];
      final frames = <(double, double, double)>[];
      var added = 0, removed = 0, edited = 0;
      GraphSelection? menu;
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            showControls: false,
            initialViewport: (center: center, scale: 1),
            canStartConnection: (id) => true,
            canConnect: (a, b) => a != b,
            onConnect: (a, b) => links.add((a, b)),
            onSelectionContextMenu: (selection, _) => menu = selection,
            nodeBuilder: (_, _) =>
                throw StateError('unexpected widget fallback'),
            nodePainterBuilder: (context, s) => paintGraphCard(
              context,
              GraphNodeData(
                id: s.node.id,
                kind: 'test',
                title: s.node.label,
                color: '#4488ff',
              ),
              GraphNodeInteraction(
                size: s.size,
                selected: s.selected,
                hasChildren: s.hasChildren,
                collapsed: s.collapsed,
                hiddenCount: s.hiddenCount,
                accent: s.accent,
                select: s.select,
                toggleCollapse: s.toggleCollapse,
                startConnection: s.startConnection,
                dragStart: s.dragStart,
                dragUpdate: s.dragUpdate,
                dragEnd: s.dragEnd,
                addChild: () => added++,
                remove: () => removed++,
                edit: () => edited++,
              ),
              GraphNodeComponentSpec(
                kind: 'test',
                label: 'TYPE',
                icon: Icons.task,
                size: s.size,
                editTitle: 'Edit',
                createTitle: 'Create',
                details: (_, node, _) =>
                    GraphNodeMetaChip(label: 'Meta ${node.id}'),
              ),
            ),
            sceneCardAdapter: (painter) {
              final p = painter as GraphCardPainter;
              return GraphSceneCard(
                regions: p.interactiveRegions,
                plus: p.plusBounds,
                remove: p.removeBounds,
                paint:
                    (
                      canvas,
                      size, {
                      required hover,
                      required hoverScale,
                      required selection,
                      required plusHover,
                      required plusScale,
                      required collapse,
                      required hovered,
                    }) {
                      if (p.node.id == '0') {
                        frames.add((hoverScale, selection, plusScale));
                      }
                      p.paintInteractive(
                        canvas,
                        size,
                        hover: hover,
                        hoverScale: hoverScale,
                        selection: selection,
                        plusHover: plusHover,
                        plusScale: plusScale,
                        collapse: collapse,
                        hovered: hovered,
                      );
                    },
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('graph-scene-cards')), findsOneWidget);
      expect(find.byType(GraphNodeCard), findsNothing);
      for (final scale in [.1, .35, 1.0]) {
        camera.restoreViewport((center: center, scale: scale));
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Meta 0'), findsOneWidget);
        expect(find.semantics.byLabel('Card 1'), findsOneWidget);
      }
      final first = camera.screenBoundsOfNode('0')!;
      final second = camera.screenBoundsOfNode('1')!;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(first.center);
      await tester.pumpAndSettle();
      expect(frames.last.$1, closeTo(1.03, .001));
      final press = await tester.startGesture(first.center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(frames.last.$1, lessThan(1.03));
      await press.cancel();
      await tester.pumpAndSettle();
      expect(frames.last.$1, closeTo(1.03, .001));
      await tester.tapAt(first.center);
      await tester.pumpAndSettle();
      expect(frames.any((frame) => frame.$2 > 0 && frame.$2 < 1), isTrue);
      expect(frames.last.$2, 1);
      expect(find.byType(GraphNodeCard), findsNothing);
      final plus = first.centerRight - const Offset(7, 0);
      await mouse.moveTo(plus);
      await tester.pumpAndSettle();
      expect(frames.last.$3, closeTo(1.14, .001));
      await tester.tapAt(plus);
      await tester.pumpAndSettle();
      expect(added, 1);
      await tester.dragFrom(plus, second.center - plus);
      await tester.pumpAndSettle();
      expect(links, [('0', '1')]);
      expect(added, 1);
      await tester.tapAt(first.bottomCenter);
      await tester.pumpAndSettle();
      expect(camera.isCollapsed('0'), isTrue);
      expect(find.semantics.byLabel('Card 1'), findsNothing);
      await tester.tapAt(first.bottomCenter);
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Card 1'), findsOneWidget);
      await tester.tapAt(second.center, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(menu?.nodeIds, {'1'});
      await tester.longPressAt(second.center);
      await tester.pumpAndSettle();
      expect(edited, 1);
      await mouse.moveTo(first.topRight + const Offset(-2, 2));
      await tester.pumpAndSettle();
      await tester.tapAt(first.topRight + const Offset(-2, 2));
      await tester.pumpAndSettle();
      expect(removed, 1);
      await mouse.removePointer();
      await tester.dragFrom(first.center, const Offset(40, 20));
      await tester.pumpAndSettle();
      expect(
        camera.screenBoundsOfNode('0')!.center,
        first.center + const Offset(40, 20),
      );
      expect(camera.viewportCenter, center);
      await tester.dragFrom(const Offset(20, 20), const Offset(60, 10));
      await tester.pumpAndSettle();
      expect(camera.viewportCenter, isNot(center));
      expect(tester.takeException(), isNull);
    },
  );
}
