import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/features/tasks/presentation/components/date_header.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:life_os/l10n/app_localizations.dart';
import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  for (final width in [360.0, 1440.0]) {
    testWidgets(
      'day list includes only active duration tasks with a badge at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1050);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final app = (await tester.runAsync(
          () => createTestApp(enableObsidian: false),
        ))!;
        Task duration(String title, int start, int end) =>
            Task.blank().copyWith(
              title: title,
              startsAt: Wrapped(DateTime(2026, 12, start, 0, 0, 0, 1)),
              endsAt: Wrapped(DateTime(2026, 12, end, 0, 0, 0, 1)),
            );
        final ending = duration('Ends today', 21, 23);
        final starting = duration('Starts today', 23, 25);
        final before = duration('Ended earlier', 20, 22);
        final after = duration('Starts later', 24, 26);
        final once = Task.blank().copyWith(
          title: 'One-off today',
          startsAt: Wrapped(DateTime(2026, 12, 23, 0, 0, 0, 1)),
        );
        final fixed = Task.blank().copyWith(
          title: 'Fixed today',
          startsAt: Wrapped(DateTime(2026, 12, 23, 9)),
          endsAt: Wrapped(DateTime(2026, 12, 23, 10)),
        );
        Finder card(Task task) => find.byKey(ValueKey(task.id));
        try {
          await tester.runAsync(() async {
            for (final task in [ending, starting, before, after, once, fixed]) {
              await app.tasksRepository.addTask(task);
            }
          });
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(
              anchorDate: DateTime(2026, 12, 23),
              period: DatePeriod.day,
            ),
          );
          await tester.pumpWidget(MyApp(diContainer: app));
          app.navigation.open('tasks');
          await pumpStorage(tester);
          expect(find.byType(DurationTaskStrip), findsNothing);
          expect(find.byType(TaskCard), findsNWidgets(4));
          for (final task in [ending, starting, once, fixed]) {
            expect(card(task), findsOneWidget);
          }
          expect(card(before), findsNothing);
          expect(card(after), findsNothing);
          final label = AppLocalizations.of(
            tester.element(card(ending)),
          )!.taskTypeDuration;
          for (final task in [ending, starting]) {
            expect(
              find.descendant(of: card(task), matching: find.text(label)),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: card(task),
                matching: find.byIcon(Icons.date_range_outlined),
              ),
              findsOneWidget,
            );
          }
          final navigation = find.byType(DateHeader);
          final initial = tester.getRect(navigation);
          app.tasksViewModel.toggleTaskSelection(ending);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));
          expect(tester.getRect(navigation), initial);
          await tester.pumpAndSettle();
          expect(tester.getRect(navigation), initial);
          app.tasksViewModel.clearTaskSelection();
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              const ValueKey<(String, TaskSchedule?)>((
                'tasks.type',
                TaskSchedule.duration,
              )),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<(String, TaskSchedule?)>((
                'tasks.type',
                TaskSchedule.duration,
              )),
            ),
          );
          await tester.pumpAndSettle();
          expect(card(ending), findsNothing);
          expect(card(starting), findsNothing);
          expect(card(once), findsOneWidget);
          await tester.tap(
            find.byKey(
              const ValueKey<(String, TaskSchedule?)>((
                'tasks.type',
                TaskSchedule.duration,
              )),
            ),
          );
          await tester.pumpAndSettle();
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(anchorDate: DateTime(2026, 12, 24)),
          );
          await pumpStorage(tester);
          expect(card(ending), findsNothing);
          expect(card(starting), findsOneWidget);
          expect(card(after), findsOneWidget);
          expect(card(once), findsNothing);
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(period: DatePeriod.week),
          );
          await pumpStorage(tester);
          expect(find.byType(DurationTaskStrip), findsOneWidget);
          app.tasksViewModel.toggleEventMode();
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(
              anchorDate: DateTime(2026, 12, 23),
              period: DatePeriod.day,
            ),
          );
          await pumpStorage(tester);
          Set<String> shownRanges() => tester
              .widget<DurationTaskStrip>(find.byType(DurationTaskStrip))
              .tasks
              .map((task) => task.id)
              .toSet();
          expect(shownRanges(), {ending.id, starting.id});
          final dayStrip = tester.widget<DurationTaskStrip>(
            find.byType(DurationTaskStrip),
          );
          expect(dayStrip.dayCount, 1);
          expect(
            dayStrip.columnWidth,
            tester.getSize(find.byType(DurationTaskStrip)).width,
          );
          expect(dayStrip.showDayLabels, isFalse);
          expect(dayStrip.onCreate, isNull);
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(anchorDate: DateTime(2026, 12, 24)),
          );
          await pumpStorage(tester);
          expect(shownRanges(), {starting.id, after.id});
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(anchorDate: DateTime(2026, 12, 26)),
          );
          await pumpStorage(tester);
          expect(shownRanges(), {after.id});
          expect(
            tester.getSize(find.byKey(const ValueKey('duration.panel'))).height,
            68,
          );
          app.tasksViewModel.updateFilter(
            (filter) => filter.copyWith(anchorDate: DateTime(2026, 12, 27)),
          );
          await pumpStorage(tester);
          expect(find.byKey(const ValueKey('duration.panel')), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await disposeTestApp(tester, app);
        }
      },
    );
  }
}
