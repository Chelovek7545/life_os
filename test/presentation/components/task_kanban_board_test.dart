import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';
import '../../test_helpers.dart';

void main() {
  testWidgets('short column scales only tasks and keeps its header fixed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final task = Task.blank().copyWith(
      title: 'Short column',
      status: TaskStatus.notStarted,
    );
    await tester.pumpWidget(
      createTestWidget(
        child: TaskKanbanBoard(
          items: [TaskWithProject(task: task)],
          topPadding: 0,
          onOpen: (_) {},
          onToggle: (_) {},
          onMove: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byKey(
      const ValueKey(('kanban.list', TaskStatus.notStarted)),
    );
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    final card = find.byKey(ValueKey(('kanban.task', task.id)));
    Rect cardRect() =>
        Rect.fromPoints(tester.getTopLeft(card), tester.getBottomRight(card));
    final original = cardRect();
    final header = find.byKey(
      const ValueKey(('kanban.header', TaskStatus.notStarted)),
    );
    final title = find.text('К выполнению');
    final headerRect = tester.getRect(header);
    final titleRect = tester.getRect(title);
    expect(scroll.position.maxScrollExtent, 0);

    for (final delta in [const Offset(0, 120), const Offset(0, -120)]) {
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(delta);
      await tester.pump(const Duration(milliseconds: 100));
      expect(scroll.position.pixels, 0);
      expect(
        cardRect().height,
        delta.dy > 0 ? greaterThan(original.height) : lessThan(original.height),
      );
      expect(tester.getRect(header), headerRect);
      expect(tester.getRect(title), titleRect);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(cardRect(), original);
      expect(tester.getRect(header), headerRect);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'drag feedback preserves the grab point and drops using the cursor position',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final task = Task.blank().copyWith(
        title: 'Keep the grabbed point',
        status: TaskStatus.notStarted,
      );
      final moves = <TaskStatus>[];
      await tester.pumpWidget(
        createTestWidget(
          child: TaskKanbanBoard(
            items: [TaskWithProject(task: task)],
            topPadding: 0,
            onOpen: (_) {},
            onToggle: (_) {},
            onMove: (_, status) => moves.add(status),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final source = find.byKey(ValueKey(('kanban.task', task.id)));
      final feedback = find.byKey(ValueKey(('kanban.feedback', task.id)));
      final sourceRect = tester.getRect(source);
      for (final grabPoint in [
        sourceRect.center,
        sourceRect.topLeft + const Offset(30, 20),
      ]) {
        final gesture = await tester.startGesture(
          grabPoint,
          kind: PointerDeviceKind.mouse,
        );
        expect(feedback, findsNothing);
        await gesture.moveBy(const Offset(50, 70));
        await tester.pump();
        expect(tester.getSize(feedback), sourceRect.size);
        expect(
          tester.getRect(feedback).topLeft,
          sourceRect.topLeft + const Offset(50, 70),
        );
        // The feedback's top-left is outside the target: drop must follow the pointer.
        final target = tester.getRect(
          find.byKey(const ValueKey(('kanban.column', TaskStatus.inProgress))),
        );
        await gesture.moveTo(Offset(target.left + 5, target.center.dy));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(feedback, findsNothing);
      }
      expect(moves, [TaskStatus.inProgress, TaskStatus.inProgress]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cards have space below the header and the header stays fixed while scrolling',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final items = [
        for (var i = 0; i < 20; i++)
          TaskWithProject(
            task: Task.blank().copyWith(
              title: 'Task $i',
              status: TaskStatus.notStarted,
            ),
          ),
      ];
      await tester.pumpWidget(
        createTestWidget(
          child: TaskKanbanBoard(
            items: items,
            topPadding: 0,
            onOpen: (_) {},
            onToggle: (_) {},
            onMove: (_, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byKey(
        const ValueKey(('kanban.header', TaskStatus.notStarted)),
      );
      final list = find.byKey(
        const ValueKey(('kanban.list', TaskStatus.notStarted)),
      );
      final first = find.byKey(ValueKey(('kanban.task', items.first.task.id)));
      final headerRect = tester.getRect(header);
      final fade = find.descendant(
        of: find.byKey(
          const ValueKey(('kanban.header-fade', TaskStatus.notStarted)),
        ),
        matching: find.byType(Opacity),
      );
      double fadeOpacity() => tester.widget<Opacity>(fade).opacity;
      expect(fadeOpacity(), 0);
      expect(
        tester.getTopLeft(first).dy,
        greaterThanOrEqualTo(headerRect.bottom + 8),
      );
      final gesture = await tester.startGesture(tester.getCenter(first));
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.pixels, greaterThan(0));
      expect(fadeOpacity(), 1);
      expect(tester.getRect(header), headerRect);
      expect(tester.getRect(list).top, lessThan(headerRect.bottom));
      expect(tester.getTopLeft(first).dy, lessThan(headerRect.bottom));
      await gesture.up();
      await tester.pumpAndSettle();
      // The header remains clickable instead of being covered by list contents.
      expect(find.text('К выполнению').hitTestable(), findsOneWidget);
      scroll.position.jumpTo(8);
      await tester.pump();
      expect(fadeOpacity(), allOf(greaterThan(0), lessThan(1)));
      scroll.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(fadeOpacity(), 0);
      expect(tester.getRect(header), headerRect);
      expect(tester.takeException(), isNull);
    },
  );
}
