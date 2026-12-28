import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  const period = DatePeriod.week;
  testWidgets('duration drag creates, moves and reloads a task in $period', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false),
    ))!;
    try {
      app.tasksViewModel.updateFilter(
        (f) => f.copyWith(anchorDate: DateTime(2026, 12, 23), period: period),
      );
      app.tasksViewModel.toggleEventMode();
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('tasks');
      await pumpStorage(tester);
      final strip = tester.widget<DurationTaskStrip>(
        find.byType(DurationTaskStrip),
      );
      final surface = tester.getTopLeft(
        find.byKey(const ValueKey('duration.create-surface')),
      );
      final firstVisible = (strip.viewportOffset / strip.columnWidth).round();
      final from = firstVisible + 1, to = firstVisible + 3;
      final gesture = await tester.startGesture(
        surface + Offset((from + .5) * strip.columnWidth, 12),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveTo(surface + Offset((to + .5) * strip.columnWidth, 12));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('duration.create-ghost')),
        findsOneWidget,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('duration.create-title'));
      expect(field.hitTestable(), findsOneWidget);
      await tester.enterText(field, 'Created by duration drag');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('duration.create-save')));
      await pumpStorage(tester);
      final tasks = (await tester.runAsync(app.tasksRepository.getAllTasks))!;
      final task = tasks.single;
      expect(task.title, 'Created by duration drag');
      expect(find.text(task.title), findsOneWidget);
      final start = DateUtils.addDaysToDate(strip.firstDay, from);
      final end = DateUtils.addDaysToDate(strip.firstDay, to);
      expect(
        task.startsAt,
        DateTime(start.year, start.month, start.day, 0, 0, 0, 1),
      );
      expect(task.endsAt, DateTime(end.year, end.month, end.day, 0, 0, 0, 1));
      expect(task.selectedDates, isEmpty);
      expect(find.byKey(const ValueKey('duration.create-ghost')), findsNothing);
      final move = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey(('duration.move', task.id)))),
        kind: PointerDeviceKind.mouse,
      );
      await move.moveBy(Offset(strip.columnWidth, 0));
      await tester.pump();
      await move.up();
      await pumpStorage(tester);
      final reloaded = (await tester.runAsync(
        app.tasksRepository.getAllTasks,
      ))!;
      expect(reloaded, hasLength(1));
      expect(reloaded.single.id, task.id);
      expect(
        reloaded.single.startsAt,
        task.startsAt!.add(const Duration(days: 1)),
      );
      expect(reloaded.single.endsAt, task.endsAt!.add(const Duration(days: 1)));
      expect(find.text(task.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await disposeTestApp(tester, app);
    }
  });
}
