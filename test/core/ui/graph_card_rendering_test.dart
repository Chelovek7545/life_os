import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';

void main() {
  testWidgets(
    'camera zoom preserves all card content and actions',
    (tester) async {
      final scale = ValueNotifier(1.0);
      addTearDown(scale.dispose);
      var selected = false;
      var detailsBuilds = 0;
      var taps = 0;
      var drags = 0;
      Widget app() => MaterialApp(
        home: Center(
          child: GraphNodeCard(
            node: GraphNodeData(
              id: 'a',
              kind: 'test',
              title: 'Card title',
              color: '#4488ff',
            ),
            spec: GraphNodeComponentSpec(
              kind: 'test',
              label: 'KIND',
              icon: Icons.task,
              size: const Size(200, 140),
              editTitle: 'Edit',
              createTitle: 'Create',
              details: (_, _, _) {
                detailsBuilds++;
                return const Text('Details');
              },
            ),
            state: GraphNodeInteraction(
              size: const Size(200, 140),
              selected: selected,
              hasChildren: false,
              collapsed: false,
              hiddenCount: 0,
              accent: Colors.blue,
              viewportScale: scale,
              select: () => taps++,
              toggleCollapse: () {},
              dragStart: (_) => drags++,
              dragUpdate: (_) {},
              dragEnd: (_) {},
            ),
            onTap: null,
            onAddChild: null,
            onDelete: null,
          ),
        ),
      );
      await tester.pumpWidget(app());
      expect(find.text('Details'), findsOneWidget);
      expect(
        tester.renderObject(find.text('Card title')).runtimeType.toString(),
        '_RenderCardText',
      );
      final builds = detailsBuilds;
      scale.value = .8;
      await tester.pump();
      expect(detailsBuilds, builds);
      scale.value = .4;
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Card title'), findsOneWidget);
      scale.value = .49;
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);
      scale.value = .53;
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);
      scale.value = .49;
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);
      scale.value = .1;
      await tester.pump();
      expect(find.text('Card title'), findsOneWidget);
      expect(find.semantics.byLabel('Card title'), findsWidgets);
      await tester.tap(find.byType(GraphNodeCard));
      await tester.drag(
        find.byType(GraphNodeCard),
        const Offset(30, 20),
        kind: PointerDeviceKind.touch,
      );
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(drags, 1);
      selected = true;
      await tester.pumpWidget(app());
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Card title'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      scale.value = 1; // Detached presentations must release their listener.
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('painted titles support RTL, scaling and live text changes', (
    tester,
  ) async {
    Widget app(String title, double factor, Color color) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(factor)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: GraphNodeCard(
              node: GraphNodeData(
                id: 'a',
                kind: 'test',
                title: title,
                color: '#4488ff',
              ),
              spec: const GraphNodeComponentSpec(
                kind: 'test',
                label: 'TYPE',
                icon: Icons.task,
                size: Size(120, 80),
                editTitle: 'Edit',
                createTitle: 'Create',
              ),
              state: GraphNodeInteraction(
                size: const Size(120, 80),
                selected: false,
                hasChildren: false,
                collapsed: false,
                hiddenCount: 0,
                accent: color,
                select: () {},
                toggleCollapse: () {},
                dragStart: (_) {},
                dragUpdate: (_) {},
                dragEnd: (_) {},
              ),
              onTap: null,
              onAddChild: null,
              onDelete: null,
            ),
          ),
        ),
      ),
    );
    const title = 'عنوان طويل مع كلمات متعددة';
    await tester.pumpWidget(app(title, 1, Colors.blue));
    expect(find.semantics.byLabel(title), findsOne);
    await tester.pumpWidget(app('Updated title', 2, Colors.red));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(title), findsNothing);
    expect(find.semantics.byLabel('Updated title'), findsOne);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
