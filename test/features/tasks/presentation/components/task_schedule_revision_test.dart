import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/tasks/data/extensions/task_model_extension.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:life_os/features/tasks/presentation/components/task_view_picker.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/task_form_content.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import 'package:life_os/core/ui/month_calendar.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:sync_plugin/sync_logic.dart';
import 'package:tasks_api/tasks_api.dart';
import '../../../../test_helpers.dart';

void main() {
  test(
    'selected dates survive SQLite and sync and exclude intervening days',
    () async {
      final dates = [23, 26, 29].map((d) => DateTime(2026, 12, d)).toList();
      final task = Task.blank().copyWith(selectedDates: dates);
      expect(TaskSchedule.of(task), TaskSchedule.multi);
      expect(task.occursOn(DateTime(2026, 12, 24)), false);
      expect(task.occursOn(dates[1]), true);
      final db = AppDatabase(NativeDatabase.memory());
      try {
        await db.into(db.tasks).insert(task.toDrift());
        final loaded = (await db.select(db.tasks).getSingle()).toDomain();
        expect(loaded.selectedDates, dates);
        expect(
          TaskSyncCodec.decode(TaskSyncCodec.encode(loaded)).selectedDates,
          dates,
        );
      } finally {
        await db.close();
      }
      expect(
        TaskSchedule.of(
          Task.blank().copyWith(
            startsAt: Wrapped(dates.first.startOfDay),
            endsAt: Wrapped(dates.last.startOfDay),
          ),
        ),
        TaskSchedule.duration,
      );
      expect(
        TaskSchedule.of(
          Task.blank().copyWith(
            startsAt: Wrapped(DateTime(2026, 12, 23, 10)),
            endsAt: Wrapped(DateTime(2026, 12, 23, 11)),
          ),
        ),
        TaskSchedule.fixed,
      );
      expect(
        TaskSchedule.of(
          Task.blank().copyWith(startsAt: Wrapped(DateTime(2026, 12, 23, 10))),
        ),
        TaskSchedule.once,
      );
    },
  );
  testWidgets('view picker expands on hover and selects original icons', (
    tester,
  ) async {
    var selected = 1;
    await tester.pumpWidget(
      createTestWidget(
        child: Center(
          child: StatefulBuilder(
            builder: (context, setState) => TaskViewPicker(
              selected: selected,
              onChanged: (value) => setState(() => selected = value),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.byIcon(Icons.event), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(TaskViewPicker)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.event), findsOneWidget);
    await tester.tap(find.byIcon(Icons.event));
    await tester.pumpAndSettle();
    expect(selected, 2);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box), findsNothing);
    await mouse.removePointer();
  });
  testWidgets('range edges update dates and calendar week has a duration row', (
    tester,
  ) async {
    final start = DateTime(2026, 12, 21).startOfDay,
        end = DateTime(2026, 12, 23).startOfDay;
    final task = Task.blank().copyWith(
      title: 'Range',
      startsAt: Wrapped(start),
      endsAt: Wrapped(end),
    );
    (DateTime, DateTime)? saved;
    await tester.pumpWidget(
      createTestWidget(
        child: Align(
          alignment: Alignment.topLeft,
          child: DurationTaskStrip(
            tasks: [task],
            firstDay: DateUtils.addDaysToDate(start, -1),
            dayCount: 7,
            columnWidth: 100,
            onOpen: (_) {},
            onChanged: (_, a, b) async {
              saved = (a, b);
            },
          ),
        ),
      ),
    );
    await tester.drag(
      find.byKey(ValueKey(('duration.resize', task.id, false))),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(saved!.$2, end.add(const Duration(days: 1)));
    await tester.drag(
      find.byKey(ValueKey(('duration.resize', task.id, true))),
      const Offset(-100, 0),
    );
    await tester.pumpAndSettle();
    expect(saved!.$1, start.subtract(const Duration(days: 1)));
    await tester.pumpWidget(
      createTestWidget(
        child: TimelineBody(
          events: const [],
          dateOnlyTasks: [task],
          weekStart: DateUtils.dateOnly(start),
          anchorDate: start,
          topPadding: 0,
          onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
          onToggleTask: (_) {},
          onRangeChanged: (_, a, b) async {
            saved = (a, b);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DurationTaskStrip), findsOneWidget);
    expect(find.text('Range'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('form selects nonconsecutive days and submits them', (
    tester,
  ) async {
    Task? saved;
    await tester.pumpWidget(
      createTestWidget(
        child: SingleChildScrollView(
          child: TaskFormContent(
            task: Task.blank(),
            projects: Stream.value([]),
            isEditMode: true,
            onSubmit: (t) => saved = t,
            onDelete: (_) {},
            onChanged: (_) {},
            midProgress: 1,
            maxProgress: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('task.selected-dates-toggle'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final calendar = tester.widget<MonthCalendar>(find.byType(MonthCalendar));
    calendar.onDaySelected(DateTime(2026, 12, 23));
    await tester.pump();
    tester
        .widget<MonthCalendar>(find.byType(MonthCalendar))
        .onDaySelected(DateTime(2026, 12, 26));
    await tester.pump();
    tester.state<TaskFormContentState>(find.byType(TaskFormContent)).submit();
    expect(
      saved!.selectedDates,
      containsAll([DateTime(2026, 12, 23), DateTime(2026, 12, 26)]),
    );
    expect(saved!.startsAt, isNull);
    expect(saved!.endsAt, isNull);
  });
}
