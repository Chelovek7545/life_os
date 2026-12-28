import '../support/task_view_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/features/tasks/presentation/components/collapsible_task_form.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets('kanban header spacing stays consistent after calendar mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1800, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false),
    ))!;
    await tester.runAsync(
      () => app.tasksRepository.addTask(
        Task.blank().copyWith(
          title: 'Task without a time',
          startsAt: Wrapped(DateTime.now().startOfDay),
        ),
      ),
    );
    await tester.pumpWidget(MyApp(diContainer: app));
    app.navigation.open('tasks');
    await pumpStorage(tester);
    await tester.tap(find.text('Week'));
    await pumpStorage(tester);
    await expandTaskViews(tester);
    await expandTaskViews(tester);
    await tester.tap(find.byIcon(Icons.view_kanban_outlined));
    await pumpStorage(tester);
    final board = find.byKey(const ValueKey('tasks.kanban'));
    final weekTop = tester.getTopLeft(board).dy;
    double headerGap() =>
        tester.getTopLeft(board).dy -
        tester.getBottomLeft(find.byType(TaskScheduleFilters)).dy;
    final weekGap = headerGap();

    await expandTaskViews(tester);

    await expandTaskViews(tester);
    await tester.tap(find.byIcon(Icons.event));
    await pumpStorage(tester);
    expect(app.tasksViewModel.currentFilterValue.period, DatePeriod.week);
    final panel = find.byKey(const ValueKey('timeline.date-only'));
    expect(panel, findsOneWidget);
    expect(find.byTooltip('Hide tasks without a time'), findsNothing);
    expect(find.byTooltip('Zoom in'), findsNothing);
    final once = find.byKey(
      const ValueKey<(String, TaskSchedule?)>((
        'tasks.type',
        TaskSchedule.once,
      )),
    );
    await tester.ensureVisible(once);
    await tester.tap(once);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.tap(once);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await expandTaskViews(tester);
    await expandTaskViews(tester);
    await tester.tap(find.byIcon(Icons.view_kanban_outlined));
    await pumpStorage(tester);
    expect(tester.getTopLeft(board).dy, weekTop);

    await tester.tap(find.text('Day'));
    await pumpStorage(tester);
    expect(tester.getTopLeft(board).dy, greaterThan(weekTop));
    expect(headerGap(), closeTo(weekGap, .01));
    await tester.tap(find.text('Week'));
    await pumpStorage(tester);
    expect(tester.getTopLeft(board).dy, weekTop);
    await tester.tap(find.text('Month'));
    await pumpStorage(tester);
    expect(headerGap(), closeTo(weekGap, .01));
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  testWidgets(
    'new task form uses the chosen day after calendar week navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1800, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      final monday = DateTime(2026, 11, 2);
      final chosen = DateTime(2026, 11, 4);
      app.tasksViewModel.updateFilter(
        (old) => old.copyWith(anchorDate: monday, period: DatePeriod.week),
      );
      app.tasksViewModel.toggleEventMode();
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('tasks');
      await pumpStorage(tester);
      await tester.tap(find.byKey(ValueKey(('timeline.day', chosen))));
      await pumpStorage(tester);
      await tester.tap(find.byTooltip('Next week'));
      await pumpStorage(tester);
      app.tasksViewModel.showForm();
      await pumpStorage(tester);
      expect(
        tester
            .widget<CollapsibleTaskForm>(find.byType(CollapsibleTaskForm))
            .task
            .startsAt,
        chosen.startOfDay,
      );
      await tester.tap(find.byKey(const ValueKey('task-editor.close')));
      await pumpStorage(tester);
      final displayedDay = app.tasksViewModel.currentFilterValue.anchorDate;
      expect(displayedDay, isNot(chosen));
      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('List'));
      await pumpStorage(tester);
      await tester.tap(find.text('Day'));
      await pumpStorage(tester);
      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('Calendar'));
      await pumpStorage(tester);
      await tester.tap(find.byIcon(Icons.add));
      await pumpStorage(tester);
      expect(
        tester
            .widget<CollapsibleTaskForm>(find.byType(CollapsibleTaskForm))
            .task
            .startsAt,
        displayedDay.startOfDay,
      );
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );

  testWidgets(
    'kanban filters undated tasks, moves status, opens editor and scrolls on mobile',
    (tester) async {
      tester.view.physicalSize = const Size(1800, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      final day = DateTime.now().startOfDay;
      final scheduled = Task.blank().copyWith(
        title: 'Dated kanban task',
        status: TaskStatus.notStarted,
        startsAt: Wrapped(day),
      );
      final unscheduled = Task.blank().copyWith(
        title: 'Undated kanban task',
        status: TaskStatus.open,
      );
      final deadlineOnly = Task.blank().copyWith(
        title: 'Deadline-only kanban task',
        status: TaskStatus.open,
        dueDate: Wrapped(day),
      );
      final outsidePeriod = Task.blank().copyWith(
        title: 'Outside the selected period',
        startsAt: Wrapped(day.add(const Duration(days: 40))),
      );
      await tester.runAsync(() async {
        await app.tasksRepository.addTask(scheduled);
        await app.tasksRepository.addTask(unscheduled);
        await app.tasksRepository.addTask(deadlineOnly);
        await app.tasksRepository.addTask(outsidePeriod);
        await app.workLogsRepository.addWorkLog(
          WorkLog(
            id: 'kanban-log',
            taskId: scheduled.id,
            status: 1,
            date: day,
            description: 'Конспект канбан',
            startedAt: DateTime(day.year, day.month, day.day, 14, 10),
            endedAt: DateTime(day.year, day.month, day.day, 15, 30),
          ),
        );
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('tasks');
      await pumpStorage(tester);
      await expandTaskViews(tester);
      await expandTaskViews(tester);
      await tester.tap(find.byIcon(Icons.view_kanban_outlined));
      await pumpStorage(tester);
      final board = find.byKey(const ValueKey('tasks.kanban'));
      final filter = find.byKey(const ValueKey('tasks.kanban-filters'));
      final anchorBeforeFilter =
          app.tasksViewModel.currentFilterValue.anchorDate;
      Future<void> toggleUndated({required bool wasChecked}) async {
        await tester.tap(filter);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CheckedPopupMenuItem<bool>>(
                find.byType(CheckedPopupMenuItem<bool>),
              )
              .checked,
          wasChecked,
        );
        await tester.tap(find.byType(CheckedPopupMenuItem<bool>));
        await pumpStorage(tester);
      }

      expect(board, findsOneWidget);
      expect(filter.hitTestable(), findsOneWidget);
      expect(find.text('Dated kanban task'), findsOneWidget);
      expect(find.text(unscheduled.title), findsNothing);
      expect(find.text(deadlineOnly.title), findsNothing);
      await tester.tap(find.text('Week'));
      await pumpStorage(tester);
      expect(find.text(unscheduled.title), findsNothing);
      expect(find.text(deadlineOnly.title), findsNothing);
      await toggleUndated(wasChecked: false);
      expect(find.text(unscheduled.title), findsOneWidget);
      expect(find.text(deadlineOnly.title), findsOneWidget);
      expect(find.text(outsidePeriod.title), findsNothing);
      expect(app.tasksViewModel.currentFilterValue.period, DatePeriod.week);
      expect(
        app.tasksViewModel.currentFilterValue.anchorDate,
        anchorBeforeFilter,
      );
      await tester.tap(find.text('Month'));
      await pumpStorage(tester);
      expect(find.text(unscheduled.title), findsOneWidget);
      await tester.tap(find.text('Day'));
      await pumpStorage(tester);
      expect(find.text(unscheduled.title), findsOneWidget);
      expect(find.text(deadlineOnly.title), findsOneWidget);
      await toggleUndated(wasChecked: true);
      expect(find.text(unscheduled.title), findsNothing);
      expect(find.text(deadlineOnly.title), findsNothing);
      final task = find.byKey(ValueKey(('kanban.task', scheduled.id)));
      final target = find.byKey(
        const ValueKey(('kanban.column', TaskStatus.inProgress)),
      );
      await tester.tap(
        find.descendant(
          of: task,
          matching: find.byKey(const ValueKey('task.worklogs.toggle')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Конспект канбан'), findsOneWidget);
      final originalRect = tester.getRect(task);
      final gesture = await tester.startGesture(
        tester.getCenter(task),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      final feedback = find.byKey(ValueKey(('kanban.feedback', scheduled.id)));
      expect(tester.getSize(feedback), originalRect.size);
      expect(
        tester.getTopLeft(feedback),
        originalRect.topLeft + const Offset(40, 0),
      );
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump();
      await gesture.up();
      await pumpStorage(tester);
      expect(
        (await tester.runAsync(
          () => app.tasksRepository.getById(scheduled.id),
        ))!.status,
        TaskStatus.inProgress,
      );
      expect(find.descendant(of: target, matching: task), findsOneWidget);
      await tester.tap(
        find.descendant(of: task, matching: find.text(scheduled.title)),
      );
      await pumpStorage(tester);
      expect(find.text('Edit task'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('task-editor.close')));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await tester.drag(board, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(
        find
            .byKey(const ValueKey(('kanban.column', TaskStatus.done)))
            .hitTestable(),
        findsOneWidget,
      );
      await toggleUndated(wasChecked: false);
      List<String> visibleIds() => tester
          .widget<TaskKanbanBoard>(find.byType(TaskKanbanBoard))
          .items
          .map((item) => item.task.id)
          .toList();
      expect(visibleIds(), containsAll([unscheduled.id, deadlineOnly.id]));
      await expandTaskViews(tester);
      await expandTaskViews(tester);
      await tester.tap(find.byIcon(Icons.check_box));
      await pumpStorage(tester);
      expect(board, findsNothing);
      expect(filter, findsNothing);
      expect(find.text(unscheduled.title), findsNothing);
      await expandTaskViews(tester);
      await expandTaskViews(tester);
      await tester.tap(find.byIcon(Icons.view_kanban_outlined));
      await pumpStorage(tester);
      expect(visibleIds(), containsAll([unscheduled.id, deadlineOnly.id]));
      await toggleUndated(wasChecked: true);
      expect(visibleIds(), isNot(contains(unscheduled.id)));
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );
}
