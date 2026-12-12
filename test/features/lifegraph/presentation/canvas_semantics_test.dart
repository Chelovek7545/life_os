import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_api/graph_api.dart' show GraphNodeData;
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:rxdart/rxdart.dart';
import '../../../support/test_app.dart';
import 'canvas_display_menu_test.dart' show displayApp;
import 'package:lifegraph_plugin/lifegraph_logic.dart'
    show CanvasDisplayOptions;

void main() {
  final binding = _SemanticsBinding();

  for (final businessCards in [false, true]) {
    for (final animations in [false, true]) {
      testWidgets(
        'canvas hover and camera changes publish connected semantics (businessCards=$businessCards, animations=$animations)',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            binding.tree.clear();
            binding.orphans.clear();
            binding.missing.clear();
            final nodes = BehaviorSubject<List<GraphNode>>.seeded([
              for (var i = 0; i < 12; i++)
                GraphNode(
                  id: 'n$i',
                  label: 'Card $i',
                  index: i,
                  depth: 0,
                  parentId: i.isOdd ? 'n${i - 1}' : null,
                  position: Offset(i * 220.0, 100),
                  size: const Size(170, 100),
                ),
            ]);
            addTearDown(nodes.close);
            final camera = GraphViewCamera();
            await tester.pumpWidget(
              MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: GraphView(
                  nodes: nodes,
                  camera: camera,
                  unbounded: true,
                  initialViewport: (center: const Offset(350, 200), scale: 1),
                  animateTransitions: animations,
                  nodeBuilder: businessCards
                      ? (_, state) => GraphNodeCard(
                          node: GraphNodeData(
                            id: state.node.id,
                            kind: 'task',
                            title: state.node.label,
                            color: '#58A6FF',
                          ),
                          spec: const GraphNodeComponentSpec(
                            kind: 'task',
                            label: 'Task',
                            icon: Icons.task,
                            size: Size(170, 100),
                            editTitle: 'Edit',
                            createTitle: 'Create',
                          ),
                          state: GraphNodeInteraction(
                            size: state.size,
                            selected: state.selected,
                            hasChildren: state.hasChildren,
                            collapsed: state.collapsed,
                            hiddenCount: state.hiddenCount,
                            accent: state.accent,
                            select: state.select,
                            toggleCollapse: state.toggleCollapse,
                            dragStart: state.dragStart,
                            dragUpdate: state.dragUpdate,
                            dragEnd: state.dragEnd,
                          ),
                          onTap: () {},
                          onAddChild: state.addChild,
                          onDelete: null,
                        )
                      : null,
                ),
              ),
            );
            await tester.pumpAndSettle();
            for (var pass = 0; pass < 3; pass++) {
              for (final tooltip
                  in tester
                      .stateList<TooltipState>(find.byType(Tooltip))
                      .toList()) {
                if (!tester
                    .getRect(find.byType(GraphView))
                    .contains(
                      tester.getCenter(find.byWidget(tooltip.widget)),
                    )) {
                  continue;
                }
                tooltip.ensureTooltipVisible();
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 180));
              }
              camera.restoreViewport((
                center: Offset(350 + pass * 350.0, 200),
                scale: 1.1 + pass * .1,
              ));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 180));
            }
            await tester.pumpAndSettle();
            expect(binding.orphans, isEmpty);
            expect(binding.missing, isEmpty);
            expect(binding.tree, isNotEmpty);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          } finally {
            semantics.dispose();
          }
        },
      );
    }
  }

  for (final note in [false, true]) {
    testWidgets(
      'card hints stay hidden through a paused group drag and recover on cancel (note=$note)',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final nodes = BehaviorSubject<List<GraphNode>>.seeded([
          GraphNode(
            id: 'card',
            label: 'Card',
            index: 0,
            depth: 0,
            parentId: null,
            position: const Offset(100, 100),
            size: const Size(170, 100),
          ),
        ]);
        final notes = BehaviorSubject<List<GraphNote>>.seeded([
          GraphNote(
            id: 'sticky',
            text: 'Body',
            index: 0,
            position: const Offset(350, 100),
            size: const Size(200, 150),
          ),
        ]);
        addTearDown(nodes.close);
        addTearDown(notes.close);
        try {
          binding.tree.clear();
          binding.orphans.clear();
          binding.missing.clear();
          final actions = <GraphAction>[];
          await tester.pumpWidget(
            MaterialApp(
              home: GraphView(
                nodes: nodes,
                notes: notes,
                onAction: actions.add,
                unbounded: true,
                animateTransitions: false,
                showControls: false,
                initialViewport: (center: const Offset(350, 250), scale: 1),
                noteBuilder: (_, state) => DefaultNoteCard(
                  state: state,
                  theme: GraphViewTheme.deep,
                  title: 'Sticky',
                  preview: const Text('Body'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final card = find.byType(DefaultNodeCard);
          final sticky = find.byType(DefaultNoteCard);
          await tester.tap(card);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tap(sticky);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pumpAndSettle();
          final hints = find.descendant(
            of: find.byType(GraphView),
            matching: find.byType(RawTooltip),
          );
          expect(hints, findsWidgets);
          tester
              .state<TooltipState>(find.byType(Tooltip).first)
              .ensureTooltipVisible();
          await tester.pumpAndSettle();
          final gesture = await tester.startGesture(
            tester.getCenter(note ? sticky : card),
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveBy(const Offset(40, 30));
          await tester.pump();
          expect(hints, findsNothing);
          await tester.pump(const Duration(seconds: 1));
          expect(hints, findsNothing);
          await gesture.moveBy(const Offset(15, 5));
          await tester.pump();
          expect(hints, findsNothing);
          await gesture.cancel();
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpAndSettle();
          expect(hints, findsWidgets);
          expect(actions.whereType<MoveAction>(), isNotEmpty);
          expect(actions.whereType<MoveNoteAction>(), isNotEmpty);
          expect(binding.orphans, isEmpty);
          expect(binding.missing, isEmpty);
          await tester.pumpWidget(const SizedBox.shrink());
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets(
    'project canvas remains connected through repeated trackpad pans',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        binding.tree.clear();
        binding.orphans.clear();
        binding.missing.clear();
        final (app, model) = (await tester.runAsync(() async {
          final app = await createTestApp(enableObsidian: false);
          final tasks = <Task>[];
          for (var i = 0; i < 24; i++) {
            final task = Task.blank().copyWith(title: 'Task $i');
            await app.tasksRepository.addTask(task);
            tasks.add(task);
          }
          final board = await app.pulseScreenViewModel.createCanvas(
            title: 'Semantics',
          );
          final model = await app.pulseScreenViewModel.openCanvas(board);
          for (var i = 0; i < 24; i++) {
            await model.addCanvasEntity(
              tasks[i].id,
              Offset((i % 6) * 240.0, (i ~/ 6) * 150.0),
            );
          }
          for (var i = 0; i < 6; i++) {
            await model.createNote(position: Offset(i * 300.0, 650));
          }
          await model.flush();
          return (app, model);
        }))!;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LifeGraphScreen(viewModel: model),
          ),
        );
        await tester.pumpAndSettle();
        final camera = tester.widget<GraphView>(find.byType(GraphView)).camera!;
        camera.restoreViewport((center: const Offset(450, 350), scale: 1));
        await tester.pumpAndSettle();
        const cursor = Offset(400, 300);
        final pointer = TestPointer(61, PointerDeviceKind.trackpad);
        for (var pass = 0; pass < 8; pass++) {
          for (final tooltip
              in tester
                  .stateList<TooltipState>(find.byType(Tooltip))
                  .toList()) {
            if (!tester
                .getRect(find.byType(GraphView))
                .contains(tester.getCenter(find.byWidget(tooltip.widget)))) {
              continue;
            }
            tooltip.ensureTooltipVisible();
            await tester.pump(const Duration(milliseconds: 220));
            break;
          }
          await tester.sendEventToBinding(pointer.panZoomStart(cursor));
          for (var step = 1; step <= 20; step++) {
            await tester.sendEventToBinding(
              pointer.panZoomUpdate(
                cursor,
                pan: Offset((pass.isEven ? -1 : 1) * step * 25.0, -step * 4.0),
              ),
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.sendEventToBinding(pointer.panZoomEnd());
          await tester.pumpAndSettle();
        }
        final orphaned = binding.orphans.toList();
        final pending = binding.missing.toList();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        var closed = false;
        final closing = model
            .dispose()
            .then((_) => app.dispose())
            .whenComplete(() => closed = true);
        for (var i = 0; i < 100 && !closed; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(closed, isTrue, reason: 'Canvas and test database must close');
        await closing;
        expect(orphaned, isEmpty);
        expect(pending, isEmpty);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'display settings sliders and scrolling publish connected semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final options = ValueNotifier(const CanvasDisplayOptions());
      addTearDown(options.dispose);
      try {
        binding.tree.clear();
        binding.orphans.clear();
        binding.missing.clear();
        await tester.pumpWidget(
          displayApp(options: options, controller: MenuController()),
        );
        await tester.tap(find.byKey(const ValueKey('canvas-display-button')));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(const ValueKey('canvas-focus-zoom')),
          const Offset(30, 0),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(const ValueKey('canvas-display-scroll')),
          const Offset(0, -350),
        );
        await tester.pumpAndSettle();
        expect(binding.orphans, isEmpty);
        expect(binding.missing, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        semantics.dispose();
      }
    },
  );
}

// Inspect the incremental payload sent to the engine. A valid Dart-side
// semantics tree alone does not catch updates for orphan OverlayPortal nodes.
class _SemanticsBinding extends AutomatedTestWidgetsFlutterBinding {
  final tree = <int, List<int>>{};
  final orphans = <int>[];
  final missing = <int>[];

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() => _RecordingUpdate((
    nodes,
  ) {
    final parents = <int, int>{
      for (final entry in tree.entries)
        for (final child in entry.value) child: entry.key,
    };
    void removeSubtree(int id) {
      for (final child in tree[id]?.toList() ?? const <int>[]) {
        removeSubtree(child);
      }
      tree.remove(id);
    }

    final moved = <int>{
      for (final entry in nodes.entries)
        for (final child in entry.value)
          if (parents.containsKey(child) && parents[child] != entry.key) child,
    };
    for (final child in moved) {
      tree[parents[child]]?.remove(child);
      removeSubtree(child);
    }
    tree.addAll(nodes);
    final reachable = <int>{};
    void visit(int id) {
      if (!reachable.add(id)) return;
      for (final child in tree[id] ?? const <int>[]) {
        visit(child);
      }
    }

    visit(0);
    missing.addAll(reachable.where((id) => !tree.containsKey(id)));
    orphans.addAll(nodes.keys.where((id) => !reachable.contains(id)));
    tree.removeWhere((id, _) => !reachable.contains(id));
  });
}

class _RecordingUpdate extends Fake implements ui.SemanticsUpdateBuilder {
  _RecordingUpdate(this.onBuild);
  final void Function(Map<int, List<int>>) onBuild;
  final nodes = <int, List<int>>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #updateNode) {
      final arguments = invocation.namedArguments;
      nodes[arguments[#id] as int] = List<int>.of(
        arguments[#childrenInTraversalOrder] as Iterable<int>,
      );
      return null;
    }
    return super.noSuchMethod(invocation);
  }

  @override
  void updateCustomAction({
    required int id,
    String? label,
    String? hint,
    int overrideId = -1,
  }) {}

  @override
  ui.SemanticsUpdate build() {
    onBuild(nodes);
    return ui.SemanticsUpdateBuilder().build();
  }
}
