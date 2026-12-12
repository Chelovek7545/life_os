import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:rxdart/rxdart.dart';

void main() {
  for (final reducedMotion in [false, true]) {
    testWidgets(
      'camera zoom ignores card animation toggle and respects reduced motion ($reducedMotion)',
      (tester) async {
        final nodes = BehaviorSubject<List<GraphNode>>.seeded([]);
        final animations = ValueNotifier(false);
        addTearDown(nodes.close);
        addTearDown(animations.dispose);
        final camera = GraphViewCamera();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reducedMotion),
              child: ValueListenableBuilder<bool>(
                valueListenable: animations,
                builder: (_, enabled, _) => GraphView(
                  nodes: nodes,
                  camera: camera,
                  unbounded: true,
                  initialViewport: (center: Offset.zero, scale: 1),
                  animateTransitions: enabled,
                  showControls: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        camera.zoomBy(1.25);
        if (reducedMotion) {
          expect(camera.scale.value, closeTo(1.25, 1e-10));
        } else {
          expect(camera.scale.value, closeTo(1, 1e-10));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(camera.scale.value, greaterThan(1));
          expect(camera.scale.value, lessThan(1.25));
        }
        await tester.pumpAndSettle();
        expect(camera.scale.value, closeTo(1.25, 1e-10));
        animations.value = true;
        await tester.pumpAndSettle();
        camera.zoomBy(.8);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        animations.value = false;
        await tester.pump();
        if (!reducedMotion) {
          expect(camera.scale.value, greaterThan(1));
        }
        await tester.pumpAndSettle();
        expect(camera.scale.value, closeTo(1, 1e-10));
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'restores small zoom on an empty canvas and keeps it when data arrives',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 800);
      addTearDown(tester.view.reset);
      final nodes = BehaviorSubject<List<GraphNode>>.seeded([]);
      addTearDown(nodes.close);
      final camera = GraphViewCamera();
      final changes = <GraphCameraViewport>[];
      const saved = (center: Offset(-123456, 234567), scale: .003);
      await tester.pumpWidget(
        MaterialApp(
          home: GraphView(
            nodes: nodes,
            camera: camera,
            initialViewport: saved,
            onViewportChanged: changes.add,
            unbounded: true,
            animateTransitions: false,
            showControls: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(camera.viewportCenter!.dx, closeTo(saved.center.dx, .001));
      expect(camera.viewportCenter!.dy, closeTo(saved.center.dy, .001));
      expect(camera.scale.value, saved.scale);
      expect(changes, isNotEmpty);
      expect(changes.every((value) => value.scale == saved.scale), isTrue);
      nodes.add([
        GraphNode(
          id: 'late',
          label: 'Late card',
          position: Offset.zero,
          index: 0,
          depth: 0,
          parentId: null,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(camera.scale.value, saved.scale);
      expect(camera.viewportCenter!.dx, closeTo(saved.center.dx, .001));
      final count = changes.length;
      tester.view.physicalSize = const Size(900, 650);
      await tester.pumpAndSettle();
      expect(changes.length, greaterThan(count));
      expect(changes.last.center.dx, closeTo(camera.viewportCenter!.dx, .001));
      expect(changes.last.center.dy, closeTo(camera.viewportCenter!.dy, .001));
      camera.restoreViewport((center: const Offset(-500, -600), scale: .5));
      await tester.pumpAndSettle();
      expect(camera.scale.value, .5);
      expect(camera.viewportCenter, const Offset(-500, -600));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
