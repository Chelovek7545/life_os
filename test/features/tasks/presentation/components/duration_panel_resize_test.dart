import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/tasks_screen.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import '../../../../test_helpers.dart';
import '../../../../presentation/tasks_screen_test.dart'
    show FakeTasksViewModel;

void main() {
  final monday = DateTime(2026, 12, 21);
  List<Task> ranges() => List.generate(
    6,
    (i) => Task.blank().copyWith(
      title: 'Range $i',
      startsAt: Wrapped(monday.startOfDay),
      endsAt: Wrapped(DateTime(2026, 12, 25).startOfDay),
    ),
  );
  for (final week in [false, true]) {
    testWidgets(
      'duration panel resizes, scrolls and keeps an 8dp gap, week $week',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 950);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final items = ranges();
        await tester.pumpWidget(
          createTestWidget(
            child: TimelineBody(
              events: const [],
              dateOnlyTasks: [
                ...items,
                Task.blank().copyWith(
                  title: 'One-off',
                  startsAt: Wrapped(monday.startOfDay),
                ),
              ],
              weekStart: week ? monday : null,
              anchorDate: monday,
              topPadding: 0,
              onToggleTask: (_) {},
              onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
              onSubmitNewTask: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final panel = find.byKey(const ValueKey('duration.panel'));
        final dayPanel = find.byKey(const ValueKey('timeline.date-only'));
        final handle = find.byKey(const ValueKey('duration.panel-resize'));
        double gap() =>
            tester.getTopLeft(dayPanel).dy - tester.getBottomLeft(panel).dy;
        expect(gap(), closeTo(8, .01));
        final initial = tester.getSize(panel).height;
        await tester.drag(handle, const Offset(0, -110));
        await tester.pumpAndSettle();
        final smaller = tester.getSize(panel).height;
        expect(smaller, lessThan(initial - 80));
        expect(gap(), closeTo(8, .01));
        await tester.drag(handle, const Offset(0, 70));
        await tester.pumpAndSettle();
        expect(tester.getSize(panel).height, greaterThan(smaller + 45));
        expect(gap(), closeTo(8, .01));
        await tester.drag(handle, const Offset(0, -140));
        await tester.pumpAndSettle();
        final scroll = tester
            .widget<SingleChildScrollView>(
              find
                  .ancestor(
                    of: find.byType(DurationTaskStrip),
                    matching: find.byType(SingleChildScrollView),
                  )
                  .first,
            )
            .controller!;
        expect(scroll.position.maxScrollExtent, greaterThan(0));
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        final strip = tester.widget<DurationTaskStrip>(
          find.byType(DurationTaskStrip),
        );
        if (week) {
          final origin = tester.getTopLeft(
            find.byKey(const ValueKey('duration.create-surface')),
          );
          final index = (strip.viewportOffset / strip.columnWidth).round();
          final y = 4.0 + items.length * 36 + 12;
          final gesture = await tester.startGesture(
            origin + Offset((index + 1.5) * strip.columnWidth, y),
          );
          await gesture.moveTo(
            origin + Offset((index + 3.5) * strip.columnWidth, y),
          );
          await gesture.up();
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('duration.create-title')).hitTestable(),
            findsOneWidget,
          );
        } else {
          expect(strip.dayCount, 1);
          expect(strip.showDayLabels, isFalse);
          expect(strip.onCreate, isNull);
          expect(
            strip.columnWidth,
            tester.getSize(find.byType(DurationTaskStrip)).width,
          );
        }
        expect(gap(), closeTo(8, .01));
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('duration panel above the task list also resizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final model = FakeTasksViewModel(
      initialFilter: TaskFilterConfig(
        anchorDate: monday,
        period: DatePeriod.week,
      ),
      initialState: TasksLoaded(
        tasks: [for (final task in ranges()) TaskWithProject(task: task)],
        selectedTasks: [],
      ),
    );
    addTearDown(model.dispose);
    await tester.pumpWidget(
      createTestWidget(
        child: TasksScreen(viewModel: model, embeddedEditor: false),
      ),
    );
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('duration.panel'));
    expect(find.text('Duration'), findsNothing);
    expect(
      find.descendant(of: panel, matching: find.byType(HeaderGlass)),
      findsOneWidget,
    );
    final initial = tester.getSize(panel).height;
    await tester.drag(
      find.byKey(const ValueKey('duration.panel-resize')),
      const Offset(0, -70),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(panel).height, lessThan(initial - 45));
    expect(tester.takeException(), isNull);
  });
}
