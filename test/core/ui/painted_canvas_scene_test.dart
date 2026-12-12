import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';

void main() {
  testWidgets(
    'scene paints passive content at every zoom and activates on tap',
    (tester) async {
      final camera = GraphViewCamera();
      final painters = <CustomPainter>[];
      var widgetBuilds = 0;
      final node = GraphNode(
        id: 'a',
        label: 'Painted title',
        index: 0,
        depth: 0,
        parentId: null,
        position: const Offset(100, 100),
        size: const Size(180, 120),
      );
      final nodes = Stream.value([node]);
      final presentation = graphNodePresentation(
        GraphNodeComponentSpec(
          kind: 'test',
          label: 'TYPE',
          icon: Icons.task,
          size: node.size,
          editTitle: 'Edit',
          createTitle: 'Create',
          details: (_, _, _) =>
              const GraphNodeMetaChip(label: 'Always visible'),
        ),
      );
      GraphNodeData data() => GraphNodeData(
        id: 'a',
        kind: 'test',
        title: 'Painted title',
        color: '#4488ff',
      );
      GraphNodeInteraction interaction(NodeState state) => GraphNodeInteraction(
        size: state.size,
        selected: state.selected,
        hasChildren: false,
        collapsed: false,
        hiddenCount: 0,
        accent: Colors.blue,
        select: state.select,
        toggleCollapse: state.toggleCollapse,
        dragStart: state.dragStart,
        dragUpdate: state.dragUpdate,
        dragEnd: state.dragEnd,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            unbounded: true,
            initialViewport: (center: const Offset(190, 160), scale: 1),
            animateTransitions: false,
            showControls: false,
            nodePainterBuilder: (context, state) {
              final painter = presentation.scenePainter!(
                context,
                data(),
                interaction(state),
              )!;
              painters.add(painter);
              return painter;
            },
            nodeBuilder: (context, state) {
              widgetBuilds++;
              return presentation.builder(context, data(), interaction(state));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(widgetBuilds, 0);
      for (final scale in [.1, .35, 1.0]) {
        camera.restoreViewport((center: const Offset(190, 160), scale: scale));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Always visible'), findsWidgets);
        expect(
          painters.last.semanticsBuilder!(node.size).map(
            (s) => s.properties.label,
          ),
          containsAll(['Painted title', 'Always visible']),
        );
        expect(widgetBuilds, 0);
      }
      await tester.tapAt(camera.screenBoundsOfNode('a')!.center);
      await tester.pumpAndSettle();
      expect(widgetBuilds, greaterThan(0));
      expect(find.text('Painted title'), findsOneWidget);
      expect(find.text('Always visible'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'custom fields without a paint representation keep their widget',
    (tester) async {
      CustomPainter? painter;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              final presentation = graphNodePresentation(
                GraphNodeComponentSpec(
                  kind: 'custom',
                  label: 'Custom',
                  icon: Icons.task,
                  size: const Size(180, 120),
                  editTitle: 'Edit',
                  createTitle: 'Create',
                  details: (_, _, _) => const ColoredBox(color: Colors.red),
                ),
              );
              painter = presentation.scenePainter!(
                context,
                GraphNodeData(
                  id: 'custom',
                  kind: 'custom',
                  title: 'Custom',
                  color: '#4488ff',
                ),
                GraphNodeInteraction(
                  size: const Size(180, 120),
                  selected: false,
                  hasChildren: false,
                  collapsed: false,
                  hiddenCount: 0,
                  accent: Colors.blue,
                  select: () {},
                  toggleCollapse: () {},
                  dragStart: (_) {},
                  dragUpdate: (_) {},
                  dragEnd: (_) {},
                ),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(painter, isNull);
    },
  );
}
