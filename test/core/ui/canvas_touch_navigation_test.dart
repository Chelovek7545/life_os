import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/features/tasks/presentation/tasks_graph_components.dart';

void main() {
  for (final overNote in [false, true]) {
    testWidgets(
      'two touches navigate over ${overNote ? 'note' : 'background'} and survive cancellation',
      (tester) async {
        final camera = GraphViewCamera();
        final actions = <GraphAction>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GraphView(
                nodes: Stream.value(const <GraphNode>[]),
                notes: Stream.value([
                  GraphNote(
                    id: 'note',
                    text: 'Touch note',
                    index: 0,
                    position: const Offset(-300, -200),
                    size: const Size(260, 180),
                  ),
                ]),
                camera: camera,
                unbounded: true,
                animateTransitions: false,
                showControls: false,
                initialViewport: (center: const Offset(-170, -110), scale: 1),
                onAction: actions.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final box = camera.screenViewport!;
        var firstPoint = overNote
            ? box.center - const Offset(80, 65)
            : box.topLeft + const Offset(40, 100);
        final first = await tester.startGesture(firstPoint, pointer: 11);
        firstPoint += const Offset(35, 10);
        await first.moveTo(firstPoint);
        await tester.pump();
        if (overNote) expect(actions.whereType<MoveNoteAction>(), isNotEmpty);
        final second = await tester.startGesture(
          firstPoint + const Offset(70, 0),
          pointer: 12,
        );
        await tester.pump();
        final moves = actions.whereType<MoveNoteAction>().length;
        await first.moveBy(const Offset(-25, 0));
        await second.moveBy(const Offset(25, 0));
        await tester.pump();
        expect(camera.scale.value, greaterThan(1.3));
        final current = (
          center: camera.viewportCenter,
          zoom: camera.scale.value,
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect((
          center: camera.viewportCenter,
          zoom: camera.scale.value,
        ), current);
        final third = await tester.startGesture(
          firstPoint + const Offset(100, 40),
          pointer: 13,
        );
        await third.moveBy(const Offset(5, 0));
        await tester.pump();
        await third.cancel();
        final zoom = camera.scale.value;
        await first.moveBy(const Offset(-10, 0));
        await tester.pump();
        expect(camera.scale.value, greaterThan(zoom));
        await first.cancel();
        final finalView = (
          center: camera.viewportCenter,
          zoom: camera.scale.value,
        );
        await second.moveBy(const Offset(30, 0));
        await second.up();
        await tester.pumpAndSettle();
        expect(actions.whereType<MoveNoteAction>().length, moves);
        expect((
          center: camera.viewportCenter,
          zoom: camera.scale.value,
        ), finalView);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final mode in ['widgets', 'passive', 'engine2']) {
    for (final dragFirst in [false, true]) {
      testWidgets('$mode two touches take over cards, dragFirst=$dragFirst', (
        tester,
      ) async {
        final camera = GraphViewCamera();
        final actions = <GraphAction>[];
        var toggles = 0;
        final spec = taskGraphComponent(setStatus: (_, _) async => toggles++);
        final nodes = Stream.value([
          GraphNode(
            id: 'a',
            label: 'Touch card',
            index: 0,
            depth: 0,
            parentId: null,
            position: const Offset(100, 100),
            size: spec.size,
          ),
        ]);
        final presentation = graphNodePresentation(spec);
        GraphNodeData data() => GraphNodeData(
          id: 'a',
          kind: 'task',
          title: 'Touch card',
          color: '#34D3A6',
          attributes: const {'taskStatus': 'inProgress'},
        );
        GraphNodeInteraction interaction(NodeState s) => GraphNodeInteraction(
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
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GraphView(
                nodes: nodes,
                camera: camera,
                unbounded: true,
                animateTransitions: false,
                showControls: false,
                initialViewport: (center: const Offset(180, 160), scale: 1),
                onAction: actions.add,
                nodeBuilder: (context, s) =>
                    presentation.builder(context, data(), interaction(s)),
                nodePainterBuilder: mode == 'widgets'
                    ? null
                    : (context, s) =>
                          paintGraphCard(context, data(), interaction(s), spec),
                sceneCardAdapter: mode != 'engine2'
                    ? null
                    : (painter) {
                        final p = painter as GraphCardPainter;
                        return GraphSceneCard(
                          paint: p.paintInteractive,
                          regions: p.interactiveRegions,
                          checked: false,
                          setCheckProgress: (v) => p.checkProgress = v,
                        );
                      },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        var firstPoint =
            camera.screenBoundsOfNode('a')!.centerLeft + const Offset(22, -4);
        final first = await tester.startGesture(firstPoint, pointer: 1);
        if (dragFirst) {
          firstPoint += const Offset(40, 0);
          await first.moveTo(firstPoint);
          await tester.pump();
          expect(actions.whereType<MoveAction>(), isNotEmpty);
        }
        var secondPoint = firstPoint + const Offset(70, 0);
        final second = await tester.startGesture(secondPoint, pointer: 2);
        await tester.pump();
        final moves = actions.whereType<MoveAction>().length;
        final worldCenter = camera.scenePoint(
          camera.screenBoundsOfNode('a')!.center,
        )!;
        firstPoint += const Offset(-25, -10);
        secondPoint += const Offset(25, 10);
        await first.moveTo(firstPoint);
        await second.moveTo(secondPoint);
        await tester.pump();
        expect(camera.scale.value, greaterThan(1.3));
        final zoom = camera.scale.value;
        final panCenter = camera.viewportCenter!;
        firstPoint += const Offset(40, 25);
        secondPoint += const Offset(40, 25);
        await first.moveTo(firstPoint);
        await second.moveTo(secondPoint);
        await tester.pump();
        expect(camera.scale.value, closeTo(zoom, .001));
        expect(camera.viewportCenter!, panCenter - const Offset(40, 25) / zoom);
        expect(actions.whereType<MoveAction>().length, moves);
        expect(
          (camera.scenePoint(camera.screenBoundsOfNode('a')!.center)! -
                  worldCenter)
              .distance,
          lessThan(.001),
        );
        await second.up();
        final lastCenter = camera.viewportCenter!;
        await first.moveBy(const Offset(35, 10));
        await tester.pump();
        expect(camera.viewportCenter, lastCenter);
        expect(actions.whereType<MoveAction>().length, moves);
        await first.up();
        await tester.pumpAndSettle();
        expect(toggles, 0);
        await tester.dragFrom(
          camera.screenBoundsOfNode('a')!.center,
          const Offset(45, 20),
        );
        await tester.pumpAndSettle();
        expect(actions.whereType<MoveAction>().length, greaterThan(moves));
        final checkPoint =
            camera.screenBoundsOfNode('a')!.centerLeft +
            const Offset(22, -4) * camera.scale.value;
        final tap1 = await tester.startGesture(checkPoint, pointer: 21);
        final tap2 = await tester.startGesture(
          camera.screenBoundsOfNode('a')!.center,
          pointer: 22,
        );
        await tap1.up();
        await tap2.up();
        await tester.pumpAndSettle();
        expect(toggles, 0);
        await tester.tapAt(checkPoint);
        await tester.pumpAndSettle();
        expect(toggles, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
