import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_search.dart';
import 'package:life_os/l10n/app_localizations.dart';

const cards = <CanvasSearchResult>[
  (id: 'p', kind: 'project', title: 'Pulse', details: ''),
  (id: 't', kind: 'task', title: 'Pulse search', details: ''),
  (id: 'n', kind: 'note', title: 'Ideas', details: 'Pulse plans'),
];

Widget searchApp(
  CanvasSearchController controller, {
  ValueChanged<CanvasSearchResult>? onSelected,
  List<CanvasSearchResult> data = cards,
  double textScale = 1,
  double keyboard = 0,
  VoidCallback? onBackground,
}) => MaterialApp(
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: ThemeData.dark(),
  scrollBehavior: const AppScrollBehavior(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: child!,
  ),
  home: Scaffold(
    resizeToAvoidBottomInset: false,
    body: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('background'),
            behavior: HitTestBehavior.opaque,
            onTap: onBackground,
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          left: 16,
          child: Align(
            alignment: Alignment.topRight,
            child: CanvasSearchControl(
              controller: controller,
              cards: data,
              onSelected: onSelected ?? (_) {},
            ),
          ),
        ),
      ],
    ),
  ),
);

final control = find.byKey(const ValueKey('canvas-search-control'));
final field = find.byKey(const ValueKey('canvas-search-field'));
final results = find.byKey(const ValueKey('canvas-search-results'));

void main() {
  testWidgets(
    'button expands in place; results appear below only after typing',
    (tester) async {
      final controller = CanvasSearchController();
      addTearDown(controller.dispose);
      CanvasSearchResult? selected;
      await tester.pumpWidget(
        searchApp(controller, onSelected: (card) => selected = card),
      );
      await tester.pumpAndSettle();
      final initial = tester.getRect(control);
      expect(initial.width, 38);
      expect(results, findsNothing);
      await tester.tap(find.byTooltip('Поиск по канвасу'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getSize(control).width, greaterThan(38));
      expect(tester.getSize(control).width, lessThan(320));
      await tester.pumpAndSettle();
      expect(tester.getRect(control).right, initial.right);
      expect(tester.getSize(control).width, 320);
      expect(results, findsNothing);
      await tester.enterText(field, 'pulse');
      await tester.pumpAndSettle();
      expect(results, findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        tester.getTopLeft(results).dy,
        closeTo(tester.getBottomLeft(control).dy + 8, .01),
      );
      expect(
        find.byKey(const ValueKey('canvas-search-result-p')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('canvas-search-result-n')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('canvas-search-result-t')));
      await tester.pumpAndSettle();
      expect(selected?.id, 't');
      expect(controller.isExpanded, isFalse);
      expect(results, findsNothing);
      expect(tester.getSize(control).width, 38);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keyboard selects suggestions; Escape and clearing hide the panel',
    (tester) async {
      final controller = CanvasSearchController();
      addTearDown(controller.dispose);
      CanvasSearchResult? selected;
      await tester.pumpWidget(
        searchApp(controller, onSelected: (card) => selected = card),
      );
      controller.open();
      await tester.pumpAndSettle();
      await tester.enterText(field, 'pulse');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(selected?.id, 't');
      controller.open();
      await tester.pumpAndSettle();
      await tester.enterText(field, 'missing');
      await tester.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
      await tester.enterText(field, '  ');
      await tester.pumpAndSettle();
      expect(results, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isExpanded, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('outside click collapses search and still reaches the canvas', (
    tester,
  ) async {
    final controller = CanvasSearchController();
    addTearDown(controller.dispose);
    var clicked = false;
    await tester.pumpWidget(
      searchApp(controller, onBackground: () => clicked = true),
    );
    controller.open(notesOnly: true);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'pulse');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('canvas-search-result-p')), findsNothing);
    expect(
      find.byKey(const ValueKey('canvas-search-result-n')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(100, 450));
    await tester.pumpAndSettle();
    expect(clicked, isTrue);
    expect(controller.isExpanded, isFalse);
    expect(results, findsNothing);
  });

  testWidgets('results fit a narrow screen, large text and a keyboard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = CanvasSearchController();
    addTearDown(controller.dispose);
    final data = List.generate(
      40,
      (i) => (id: '$i', kind: 'task', title: 'Pulse $i', details: ''),
    );
    await tester.pumpWidget(
      searchApp(controller, data: data, textScale: 1.8, keyboard: 260),
    );
    controller.open();
    await tester.pumpAndSettle();
    await tester.enterText(field, 'pulse');
    await tester.pumpAndSettle();
    final bounds = tester.getRect(results);
    expect(bounds.left, greaterThanOrEqualTo(16));
    expect(bounds.right, lessThanOrEqualTo(344));
    expect(bounds.bottom, lessThanOrEqualTo(380));
    final list = find.descendant(
      of: results,
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(list).position.maxScrollExtent,
      greaterThan(0),
    );
    await tester.drag(results, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search focus reveals, centers and zooms a node; large notes fit',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final camera = graph.GraphViewCamera();
      final states = <String, graph.NodeState>{};
      const noteSize = Size(1600, 1100);
      final notes = Stream.value([
        graph.GraphNote(
          id: 'note',
          index: 0,
          position: const Offset(2000, 400),
          size: noteSize,
          text: 'Note',
        ),
      ]);
      final nodes = Stream.value([
        graph.GraphNode(
          id: 'root',
          label: 'Root',
          index: 0,
          depth: 0,
          parentId: null,
          position: const Offset(100, 100),
          size: const Size(140, 80),
        ),
        graph.GraphNode(
          id: 'child',
          label: 'Child',
          index: 1,
          depth: 1,
          parentId: 'root',
          position: const Offset(1000, 100),
          size: const Size(140, 80),
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: graph.GraphView(
              camera: camera,
              nodes: nodes,
              notes: notes,
              unbounded: true,
              initiallyCollapsed: const {'root'},
              nodeBuilder: (_, state) {
                states[state.node.id] = state;
                return Text(state.node.label);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      camera.zoomBy(.2 / camera.scale.value);
      await tester.pumpAndSettle();
      camera.focusCard('child', zoom: true);
      await tester.pumpAndSettle();
      expect(camera.isCollapsed('root'), isFalse);
      expect(states['child']!.selected, isTrue);
      expect(camera.scale.value, closeTo(1, .001));
      final center = camera.screenBoundsOfNode('child')!.center;
      expect(center.dx, closeTo(500, .01));
      expect(center.dy, closeTo(350, .01));
      camera.focusCard('child', zoom: true, zoomScale: .65);
      await tester.pumpAndSettle();
      expect(camera.scale.value, closeTo(.65, .001));
      camera.focusCard('child');
      await tester.pumpAndSettle();
      expect(camera.scale.value, closeTo(.65, .001));
      camera.focusCard('note', note: true, zoom: true);
      await tester.pumpAndSettle();
      final scale = camera.scale.value;
      expect(noteSize.width * scale, lessThan(1000));
      expect(noteSize.height * scale, lessThan(700));
      expect(tester.takeException(), isNull);
    },
  );
}
