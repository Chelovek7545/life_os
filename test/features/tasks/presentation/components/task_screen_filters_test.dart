import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/features/tasks/presentation/tasks_screen.dart';
import 'package:life_os/features/tasks/presentation/components/task_calendar.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import '../../../../presentation/tasks_screen_test.dart'
    show FakeTasksViewModel;

class _CalendarModel extends FakeTasksViewModel {
  _CalendarModel(this.items, DatePeriod period)
    : super(
        initialFilter: TaskFilterConfig(
          anchorDate: DateTime(2026, 12, 23),
          period: period,
        ),
        initialState: TasksLoaded(tasks: items, selectedTasks: []),
      );
  final List<TaskWithProject> items;
  @override
  Stream<List<TaskWithProject>> watchCalendarTasks({
    int bufferDays = 0,
    DatePeriod? period,
  }) => Stream.value(items);
}

void main() {
  testWidgets(
    'day time block excludes duration ranges outside the selected day',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Task duration(String title, int start, int end) => Task.blank().copyWith(
        id: title,
        title: title,
        startsAt: Wrapped(DateTime(2026, 12, start).startOfDay),
        endsAt: Wrapped(DateTime(2026, 12, end).startOfDay),
      );
      final model = _CalendarModel([
        for (final task in [
          duration('Ended', 20, 22),
          duration('Ending today', 21, 23),
          duration('Spanning', 21, 26),
          duration('Starting today', 23, 25),
          duration('Future', 24, 26),
        ])
          TaskWithProject(task: task),
      ], DatePeriod.day)..toggleEventMode();
      addTearDown(model.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TasksScreen(viewModel: model, embeddedEditor: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Set<String> shown() => tester
          .widget<DurationTaskStrip>(find.byType(DurationTaskStrip))
          .tasks
          .map((task) => task.id)
          .toSet();
      expect(shown(), {'Ending today', 'Spanning', 'Starting today'});
      model.updateFilter(
        (filter) => filter.copyWith(anchorDate: DateTime(2026, 12, 24)),
      );
      await tester.pumpAndSettle();
      expect(shown(), {'Spanning', 'Starting today', 'Future'});
      model.updateFilter((filter) => filter.copyWith(period: DatePeriod.week));
      await tester.pumpAndSettle();
      expect(shown(), {
        'Ended',
        'Ending today',
        'Spanning',
        'Starting today',
        'Future',
      });
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [360.0, 1400.0]) {
    for (final period in [DatePeriod.day, DatePeriod.week]) {
      testWidgets(
        'types default on and independently hide panels in $period at $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 950);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final day = DateTime(2026, 12, 23);
          final tasks = [
            Task.blank().copyWith(
              title: 'One-off',
              startsAt: Wrapped(day.startOfDay),
            ),
            Task.blank().copyWith(
              title: 'Fixed',
              startsAt: Wrapped(day.copyWith(hour: 10)),
              endsAt: Wrapped(day.copyWith(hour: 11)),
            ),
            Task.blank().copyWith(
              title: 'Duration',
              startsAt: Wrapped(DateTime(2026, 12, 21).startOfDay),
              endsAt: Wrapped(DateTime(2026, 12, 25).startOfDay),
            ),
            Task.blank().copyWith(
              title: 'Multi-day',
              selectedDates: [day, DateTime(2026, 12, 26)],
            ),
          ];
          final model = _CalendarModel(
            tasks.map((task) => TaskWithProject(task: task)).toList(),
            period,
          )..toggleEventMode();
          addTearDown(model.dispose);
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData.dark(),
              home: Scaffold(
                body: TasksScreen(viewModel: model, embeddedEditor: false),
              ),
            ),
          );
          await tester.pumpAndSettle();
          TaskScheduleFilters filters() => tester.widget<TaskScheduleFilters>(
            find.byType(TaskScheduleFilters),
          );
          TimelineBody timeline() =>
              tester.widget<TimelineBody>(find.byType(TimelineBody));
          Future<void> toggle(TaskSchedule? kind) async {
            final button = find.byKey(
              ValueKey<(String, TaskSchedule?)>(('tasks.type', kind)),
            );
            await tester.ensureVisible(button);
            await tester.tap(button);
            await tester.pumpAndSettle();
          }

          expect(filters().enabled, TaskSchedule.values.toSet());
          expect(find.byType(DurationTaskStrip), findsOneWidget);
          expect(
            find.byKey(const ValueKey('timeline.date-only')),
            findsOneWidget,
          );
          expect(timeline().events.single.task.id, tasks[1].id);
          final calendar = tester.widget<TaskCalendar>(
            find.byType(TaskCalendar),
          );
          expect(calendar.showWeekNavigation, false);
          if (calendar.isWeek) {
            expect(find.byTooltip('Zoom in'), findsNothing);
            expect(find.byTooltip('Zoom out'), findsNothing);
            expect(find.byTooltip('Hide tasks without a time'), findsNothing);
            expect(find.byTooltip('Show tasks without a time'), findsNothing);
            expect(
              tester
                  .widget<ColoredBox>(
                    find.byKey(const ValueKey('timeline.week-background')),
                  )
                  .color,
              AppColors.surfaceDim,
            );
          }
          expect(
            tester.getRect(find.byTooltip('Create task')).right,
            greaterThan(width - 25),
          );
          expect(
            tester
                .getRect(
                  find.byTooltip(
                    width < 680 ? 'Settings' : 'Unscheduled tasks',
                  ),
                )
                .left,
            lessThan(24),
          );
          final periodRow = find.text(
            period == DatePeriod.day ? 'Day' : 'Week',
          );
          expect(
            tester
                .getRect(
                  find.byTooltip(
                    calendar.isWeek ? 'Previous week' : 'Previous day',
                  ),
                )
                .bottom,
            lessThan(tester.getRect(periodRow).top),
          );
          expect(
            tester
                .getSize(
                  find.byTooltip(
                    calendar.isWeek ? 'Previous week' : 'Previous day',
                  ),
                )
                .width,
            34,
          );
          await toggle(TaskSchedule.once);
          expect(
            find.byKey(const ValueKey('timeline.date-only')),
            findsNothing,
          );
          expect(find.byType(DurationTaskStrip), findsOneWidget);
          expect(timeline().events, hasLength(1));
          await toggle(TaskSchedule.duration);
          expect(find.byType(DurationTaskStrip), findsNothing);
          expect(filters().enabled, {TaskSchedule.fixed, TaskSchedule.multi});
          await toggle(TaskSchedule.fixed);
          expect(timeline().events, isEmpty);
          await toggle(TaskSchedule.once);
          expect(
            find.byKey(const ValueKey('timeline.date-only')),
            findsOneWidget,
          );
          expect(find.byType(DurationTaskStrip), findsNothing);
          await toggle(null);
          expect(filters().enabled, TaskSchedule.values.toSet());
          expect(find.byType(DurationTaskStrip), findsOneWidget);
          expect(timeline().events, hasLength(1));
          await tester.tap(
            find.text(period == DatePeriod.day ? 'Week' : 'Day'),
          );
          await tester.pumpAndSettle();
          expect(filters().enabled, TaskSchedule.values.toSet());
          expect(find.byType(DurationTaskStrip), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
