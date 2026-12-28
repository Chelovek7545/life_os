import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import '../../../../test_helpers.dart';

void main() {
  final first = DateTime(2026, 12, 21);
  Task range(String id, int from, int to) => Task.blank().copyWith(
    id: id,
    title: id,
    startsAt: Wrapped(DateTime(2026, 12, from, 0, 0, 0, 1)),
    endsAt: Wrapped(DateTime(2026, 12, to, 0, 0, 0, 1)),
  );
  Finder bar(String id) => find.byKey(ValueKey(('duration.bar', id)));

  Future<void> mount(
    WidgetTester tester,
    List<Task> tasks, {
    Future<void> Function(Task, DateTime, DateTime)? change,
    bool create = false,
  }) async {
    await tester.pumpWidget(
      createTestWidget(
        child: Align(
          alignment: Alignment.topLeft,
          child: DurationTaskStrip(
            tasks: tasks,
            firstDay: first,
            dayCount: 7,
            columnWidth: 100,
            onOpen: (_) {},
            onChanged: change ?? (_, start, end) async {},
            onCreate: create ? (_) async {} : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('disjoint ranges share one row regardless of input order', (
    tester,
  ) async {
    final tasks = [
      range('Late', 25, 27),
      range('Early', 21, 22),
      range('Middle', 23, 24),
    ];
    await mount(tester, tasks, create: true);
    final y = tester.getTopLeft(bar('Early')).dy;
    expect(tester.getTopLeft(bar('Middle')).dy, y);
    expect(tester.getTopLeft(bar('Late')).dy, y);
    expect(
      tester.getRect(bar('Early')).right,
      lessThan(tester.getRect(bar('Middle')).left),
    );
    expect(tester.getSize(find.byType(DurationTaskStrip)).height, 80);
    // The creation ghost uses the first row below the packed tasks.
    final origin = tester.getTopLeft(
      find.byKey(const ValueKey('duration.create-surface')),
    );
    final drag = await tester.startGesture(origin + const Offset(50, 52));
    await drag.moveTo(origin + const Offset(250, 52));
    await drag.up();
    await tester.pumpAndSettle();
    final ghost = find.byKey(const ValueKey('duration.create-ghost'));
    expect(tester.getTopLeft(ghost).dy, y + 36);
    expect(
      find.byKey(const ValueKey('duration.create-title')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('overlapping dates use separate rows and free rows are reused', (
    tester,
  ) async {
    await mount(tester, [
      range('Later row zero', 24, 25),
      range('Overlap', 22, 24),
      range('First', 21, 23),
      range('Later row one', 25, 27),
    ]);
    expect(
      tester.getTopLeft(bar('Later row zero')).dy,
      tester.getTopLeft(bar('First')).dy,
    );
    expect(
      tester.getTopLeft(bar('Later row one')).dy,
      tester.getTopLeft(bar('Overlap')).dy,
    );
    expect(
      tester.getTopLeft(bar('Overlap')).dy,
      tester.getTopLeft(bar('First')).dy + 36,
    );
    expect(tester.getSize(find.byType(DurationTaskStrip)).height, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'same end and start day overlap and clipped ranges pack normally',
    (tester) async {
      await mount(tester, [
        range('Before window', 17, 20),
        range('Left clipped', 19, 22),
        range('Shared day', 22, 23),
        range('Right clipped', 24, 30),
        range('After window', 28, 30),
      ]);
      expect(bar('Before window'), findsNothing);
      expect(bar('After window'), findsNothing);
      expect(tester.getTopLeft(bar('Left clipped')).dx, 3);
      expect(tester.getRect(bar('Right clipped')).right, 697);
      expect(
        tester.getTopLeft(bar('Shared day')).dy,
        tester.getTopLeft(bar('Left clipped')).dy + 36,
      );
      expect(
        tester.getTopLeft(bar('Right clipped')).dy,
        tester.getTopLeft(bar('Left clipped')).dy,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('drag keeps its recognizer when ordering and rows change', (
    tester,
  ) async {
    final saved = <(String, DateTime, DateTime)>[];
    await mount(tester, [
      range('Moving', 21, 22),
      range('Fixed', 23, 24),
    ], change: (task, start, end) async => saved.add((task.id, start, end)));
    final drag = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey(('duration.move', 'Moving')))),
    );
    await drag.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(
      tester.getTopLeft(bar('Moving')).dy,
      isNot(tester.getTopLeft(bar('Fixed')).dy),
    );
    await drag.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(
      tester.getTopLeft(bar('Moving')).dy,
      tester.getTopLeft(bar('Fixed')).dy,
    );
    expect(saved, isEmpty);
    await drag.up();
    await tester.pumpAndSettle();
    expect(saved, [
      (
        'Moving',
        DateTime(2026, 12, 25, 0, 0, 0, 1),
        DateTime(2026, 12, 26, 0, 0, 0, 1),
      ),
    ]);
    expect(
      tester.getTopLeft(bar('Moving')).dy,
      tester.getTopLeft(bar('Fixed')).dy,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('edge resize repacks without ending the active gesture', (
    tester,
  ) async {
    final saved = <(DateTime, DateTime)>[];
    await mount(tester, [
      range('Resize', 21, 22),
      range('Fixed', 24, 25),
    ], change: (_, start, end) async => saved.add((start, end)));
    final gesture = await tester.startGesture(
      tester.getCenter(
        find.byKey(const ValueKey(('duration.resize', 'Resize', false))),
      ),
    );
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(
      tester.getTopLeft(bar('Resize')).dy,
      isNot(tester.getTopLeft(bar('Fixed')).dy),
    );
    await gesture.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(
      tester.getTopLeft(bar('Resize')).dy,
      tester.getTopLeft(bar('Fixed')).dy,
    );
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(saved, [
      (DateTime(2026, 12, 21, 0, 0, 0, 1), DateTime(2026, 12, 23, 0, 0, 0, 1)),
    ]);
    expect(tester.takeException(), isNull);
  });

  for (final week in [false, true]) {
    testWidgets('automatic panel height follows packed rows, week $week', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> calendar(List<Task> tasks) => tester.pumpWidget(
        createTestWidget(
          child: TimelineBody(
            events: const [],
            dateOnlyTasks: tasks,
            topPadding: 0,
            weekStart: week ? first : null,
            anchorDate: first,
            onToggleTask: (_) {},
            onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
            onSubmitNewTask: (_) async {},
          ),
        ),
      );
      await calendar([
        range('First', 21, 22),
        range('Second', week ? 24 : 22, 25),
      ]);
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('duration.panel'));
      final compact = tester.getSize(panel).height;
      await calendar([
        range('First', 21, 25),
        range('Second', week ? 24 : 21, 25),
      ]);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).height, compact + 36);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'day duration panel is a compact single column that opens the task',
    (tester) async {
      final task = range('Active', 20, 23);
      var opens = 0, writes = 0, creates = 0;
      await tester.pumpWidget(
        createTestWidget(
          child: TimelineBody(
            events: const [],
            dateOnlyTasks: [task],
            anchorDate: first,
            topPadding: 0,
            onToggleTask: (_) {},
            onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
            onOpenTask: (_) => opens++,
            onRangeChanged: (_, start, end) async => writes++,
            onSubmitNewTask: (_) async => creates++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = find.byType(DurationTaskStrip);
      expect(tester.widget<DurationTaskStrip>(strip).dayCount, 1);
      expect(
        tester.getSize(find.byKey(const ValueKey('duration.panel'))).height,
        68,
      );
      expect(
        tester.getSize(bar(task.id)).width,
        tester.getSize(strip).width - 6,
      );
      expect(
        find.byKey(const ValueKey('duration.create-surface')),
        findsNothing,
      );
      final title = find.byKey(ValueKey(('duration.move', task.id)));
      await tester.drag(title, const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(creates, 0);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(opens, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
