import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rxdart/rxdart.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/task_calendar.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import '../../../../presentation/tasks_screen_test.dart'
    show FakeTasksViewModel;
import '../../../../test_helpers.dart';

class _DelayedCalendarModel extends FakeTasksViewModel {
  _DelayedCalendarModel(Task task, DatePeriod period)
    : snapshots = BehaviorSubject.seeded([TaskWithProject(task: task)]),
      super(
        initialFilter: TaskFilterConfig(
          anchorDate: task.startsAt!,
          period: period,
        ),
      );

  final BehaviorSubject<List<TaskWithProject>> snapshots;
  final write = Completer<void>();

  void publish(Task task) => snapshots.add([TaskWithProject(task: task)]);

  @override
  Stream<List<TaskWithProject>> watchCalendarTasks({
    int bufferDays = 0,
    DatePeriod? period,
  }) => snapshots.stream;

  @override
  Future<void> scheduleTask(String id, DateTime? start, DateTime? end) =>
      write.future;

  @override
  Future<void> makeTaskDateOnly(String id, DateTime day) => write.future;

  @override
  Future<void> moveTaskToDay(String id, DateTime source, DateTime target) =>
      write.future;

  @override
  Future<void> rescheduleTask(
    String id, {
    int? startMinutes,
    int? durationMinutes,
    DateTime? newDate,
  }) => write.future;

  @override
  Future<void> dispose() async {
    await snapshots.close();
    await super.dispose();
  }
}

void main() {
  final date = DateTime(2026, 12, 23);
  final timed = Task.blank().copyWith(
    title: 'Transfer',
    startsAt: Wrapped(DateTime(2026, 12, 23, 9)),
    endsAt: Wrapped(DateTime(2026, 12, 23, 10)),
  );
  final dayTask = timed.copyWith(
    startsAt: Wrapped(DateTime(2026, 12, 23, 0, 0, 0, 1)),
    endsAt: const Wrapped(null),
  );

  for (final week in [false, true]) {
    for (final toDay in [false, true]) {
      for (final succeeds in [false, true]) {
        testWidgets(
          'calendar preview stays until publication, week $week toDay $toDay success $succeeds',
          (tester) async {
            tester.view.physicalSize = const Size(1400, 1400);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final source = toDay ? timed : dayTask;
            final target = toDay ? dayTask : timed;
            final model = _DelayedCalendarModel(
              source,
              week ? DatePeriod.week : DatePeriod.day,
            );
            addTearDown(model.dispose);
            await tester.pumpWidget(
              createTestWidget(
                child: TaskCalendar(
                  viewModel: model,
                  isWeek: week,
                  topPadding: 0,
                ),
              ),
            );
            await tester.pumpAndSettle();
            TimelineBody body() =>
                tester.widget<TimelineBody>(find.byType(TimelineBody));
            void expectPlacement(bool inDayPanel) {
              expect(body().events, hasLength(inDayPanel ? 0 : 1));
              expect(body().dateOnlyTasks, hasLength(inDayPanel ? 1 : 0));
              expect(find.text(source.title), findsOneWidget);
            }

            expectPlacement(!toDay);
            if (toDay) {
              body().onEventToDay!(source, date);
            } else {
              body().onExternalDrop!(source, target.startsAt!, target.endsAt!);
            }
            await tester.pump();
            expectPlacement(toDay);
            await tester.pump(const Duration(milliseconds: 100));
            expectPlacement(toDay);
            if (succeeds) {
              model.write.complete();
              await tester.pump();
              expectPlacement(toDay);
              await tester.pump(const Duration(seconds: 1));
              expectPlacement(toDay);
              // A stale query emission must not erase the accepted placement.
              model.publish(source.copyWith(description: 'Unrelated update'));
              await tester.pump();
              await tester.pump();
              expectPlacement(toDay);
              model.publish(target);
              await tester.pumpAndSettle();
              expectPlacement(toDay);
              // Once confirmed, subsequent real edits must be visible normally.
              model.publish(source);
              await tester.pumpAndSettle();
              expectPlacement(!toDay);
            } else {
              model.write.completeError(StateError('write failed'));
              await tester.pumpAndSettle();
              expectPlacement(!toDay);
              expect(find.byType(SnackBar), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final resize in [false, true]) {
    testWidgets(
      'duration preview survives completed write before delayed snapshot, resize $resize',
      (tester) async {
        final write = Completer<void>();
        final original = timed.copyWith(
          endsAt: Wrapped(DateTime(2026, 12, 25, 10)),
        );
        var source = original;
        Task? requested;
        Future<void> mount() => tester.pumpWidget(
          createTestWidget(
            child: Align(
              alignment: Alignment.topLeft,
              child: DurationTaskStrip(
                tasks: [source],
                firstDay: date,
                dayCount: 7,
                columnWidth: 100,
                onOpen: (_) {},
                onChanged: (_, start, end) {
                  requested = original.copyWith(
                    startsAt: Wrapped(start),
                    endsAt: Wrapped(end),
                  );
                  return write.future;
                },
              ),
            ),
          ),
        );
        await mount();
        await tester.pumpAndSettle();
        final body = find.byKey(ValueKey(('duration.move', original.id)));
        final before = tester.getRect(body);
        if (resize) {
          await tester.drag(
            find.byKey(ValueKey(('duration.resize', original.id, false))),
            const Offset(100, 0),
          );
        } else {
          final gesture = await tester.startGesture(tester.getCenter(body));
          await gesture.moveBy(const Offset(100, 0));
          await gesture.up();
        }
        await tester.pump();
        final preview = tester.getRect(body);
        expect(preview, isNot(before));
        write.complete();
        await tester.pump();
        expect(tester.getRect(body), preview);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.getRect(body), preview);
        source = original.copyWith(description: 'Stale snapshot');
        await mount();
        expect(tester.getRect(body), preview);
        source = requested!;
        await mount();
        expect(tester.getRect(body), preview);
        source = original;
        await mount();
        expect(tester.getRect(body), before);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
