import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import '../../../../test_helpers.dart';

void main() {
  final first = DateTime(2026, 12, 21);

  Future<void> mount(
    WidgetTester tester,
    Future<void> Function(Task) create, {
    double columnWidth = 100,
    List<Task> tasks = const [],
    Future<void> Function(Task, DateTime, DateTime)? change,
  }) async {
    await tester.pumpWidget(
      createTestWidget(
        child: Align(
          alignment: Alignment.topLeft,
          child: DurationTaskStrip(
            tasks: tasks,
            firstDay: first,
            dayCount: 7,
            columnWidth: columnWidth,
            onOpen: (_) {},
            onChanged: change ?? (_, a, b) async {},
            onCreate: create,
            showDayLabels: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> select(
    WidgetTester tester,
    int from,
    int to, {
    double columnWidth = 100,
    bool release = true,
  }) async {
    final stripHeight = tester.getSize(find.byType(DurationTaskStrip)).height;
    final surface = tester.getTopLeft(
      find.byKey(const ValueKey('duration.create-surface')),
    );
    final gesture = await tester.startGesture(
      surface + Offset((from + .5) * columnWidth, 30),
    );
    await gesture.moveTo(surface + Offset((to + .5) * columnWidth, 30));
    await tester.pump();
    expect(find.byKey(const ValueKey('duration.create-ghost')), findsOneWidget);
    if (release) {
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DurationTaskStrip)).height,
        stripHeight,
      );
    }
  }

  for (final reverse in [false, true]) {
    testWidgets('drag creates date-only range after naming, reverse $reverse', (
      tester,
    ) async {
      final saved = <Task>[];
      await mount(tester, (task) async {
        saved.add(task);
      });
      await select(tester, reverse ? 5 : 1, reverse ? 1 : 5);
      expect(saved, isEmpty);
      final save = find.byKey(const ValueKey('duration.create-save'));
      expect(tester.widget<IconButton>(save).onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('duration.create-title')),
        'Trip',
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Trip'), findsOneWidget);
      final ghost = find.byKey(const ValueKey('duration.create-ghost'));
      final title = find.byKey(const ValueKey('duration.create-title'));
      expect(find.descendant(of: ghost, matching: title), findsOneWidget);
      expect(tester.getRect(ghost).contains(tester.getCenter(title)), isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(saved, hasLength(1));
      expect(saved.single.title, 'Trip');
      expect(saved.single.startsAt, DateTime(2026, 12, 22, 0, 0, 0, 1));
      expect(saved.single.endsAt, DateTime(2026, 12, 26, 0, 0, 0, 1));
      expect(TaskSchedule.of(saved.single), TaskSchedule.duration);
      expect(find.byKey(const ValueKey('duration.create-ghost')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Escape and cancel discard the draft without writes', (
    tester,
  ) async {
    var writes = 0;
    await mount(tester, (_) async {
      writes++;
    });
    await select(tester, 0, 3);
    await tester.enterText(
      find.byKey(const ValueKey('duration.create-title')),
      'Draft',
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('duration.create-ghost')), findsNothing);
    expect(writes, 0);
    await select(tester, 2, 4);
    await tester.tap(find.byKey(const ValueKey('duration.create-cancel')));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(find.byKey(const ValueKey('duration.create-title')), findsNothing);
  });

  testWidgets(
    'failed save retains title and draft and prevents duplicate writes',
    (tester) async {
      var attempts = 0;
      final gate = Completer<void>();
      await mount(tester, (task) async {
        attempts++;
        if (attempts == 1) throw StateError('write failed');
        await gate.future;
      });
      await select(tester, 1, 3);
      await tester.enterText(
        find.byKey(const ValueKey('duration.create-title')),
        'Retry',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('duration.create-save')));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(
        find.byKey(const ValueKey('duration.create-title')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('duration.create-title')),
            )
            .controller!
            .text,
        'Retry',
      );
      await tester.tap(find.byKey(const ValueKey('duration.create-save')));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(attempts, 2);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duration.create-ghost')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow editor stays usable and existing range edges do not create tasks',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var creates = 0, resizes = 0;
      final task = Task.blank().copyWith(
        title: 'Existing',
        startsAt: Wrapped(DateTime(2026, 12, 21, 0, 0, 0, 1)),
        endsAt: Wrapped(DateTime(2026, 12, 23, 0, 0, 0, 1)),
      );
      await mount(
        tester,
        (_) async {
          creates++;
        },
        columnWidth: 48,
        tasks: [task],
        change: (_, a, b) async {
          resizes++;
        },
      );
      await tester.drag(
        find.byKey(ValueKey(('duration.resize', task.id, false))),
        const Offset(48, 0),
      );
      await tester.pumpAndSettle();
      expect(resizes, 1);
      expect(creates, 0);
      await select(tester, 5, 6, columnWidth: 48);
      final field = find.byKey(const ValueKey('duration.create-title'));
      expect(tester.getRect(field).right, lessThanOrEqualTo(360));
      await tester.enterText(field, 'Narrow');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(creates, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Multi-day badge appears in compact cards and date-only timeline tasks',
    (tester) async {
      final task = Task.blank().copyWith(
        title: 'Selected days',
        selectedDates: [first, DateTime(2026, 12, 24)],
      );
      await tester.pumpWidget(
        createTestWidget(child: TaskCard(task: task, compact: true)),
      );
      expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
      await tester.pumpWidget(
        createTestWidget(
          child: TimelineBody(
            events: const [],
            dateOnlyTasks: [task],
            anchorDate: first,
            topPadding: 0,
            onToggleTask: (_) {},
            onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
