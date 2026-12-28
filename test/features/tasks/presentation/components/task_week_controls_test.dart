import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import 'package:life_os/features/tasks/presentation/components/timeline.dart';
import 'package:life_os/features/tasks/presentation/components/date_header.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:life_os/features/tasks/presentation/tasks_screen.dart';
import '../../../../presentation/tasks_screen_test.dart'
    show FakeTasksViewModel;
import '../../../../test_helpers.dart';

void main() {
  final monday = DateTime(2026, 12, 21);
  Task range(String id, int start, int end) => Task.blank().copyWith(
    id: id,
    title: id,
    startsAt: Wrapped(DateTime(2026, 12, start, 0, 0, 0, 1)),
    endsAt: Wrapped(DateTime(2026, 12, end, 0, 0, 0, 1)),
  );

  for (final width in [360.0, 680.0, 800.0, 900.0, 1440.0]) {
    testWidgets(
      'horizontal week defaults and plus expands for selection at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 950);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final task = range('Selected', 22, 22);
        final model = FakeTasksViewModel(
          initialFilter: TaskFilterConfig(
            anchorDate: monday,
            period: DatePeriod.week,
          ),
          initialState: TasksLoaded(
            tasks: [TaskWithProject(task: task)],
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
        expect(
          find.byKey(const ValueKey('tasks.week.horizontal')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('tasks.week.vertical')), findsNothing);
        expect(find.text('New task'), findsNothing);
        final periodSwitch = find.byKey(const ValueKey('tasks.period-switch'));
        final switchRect = tester.getRect(periodSwitch);
        for (final period in [
          DatePeriod.day,
          DatePeriod.month,
          DatePeriod.week,
        ]) {
          model.updateFilter((filter) => filter.copyWith(period: period));
          await tester.pumpAndSettle();
          expect(
            tester.getRect(periodSwitch).left,
            closeTo(switchRect.left, .01),
          );
          expect(
            tester.getSize(periodSwitch).width,
            closeTo(switchRect.width, .01),
          );
        }
        final refresh = find.byKey(const ValueKey('tasks.refresh'));
        await tester.ensureVisible(refresh);
        await tester.pumpAndSettle();
        expect(tester.widget(refresh), isA<IconButton>());
        final refreshTooltip = tester.widget<IconButton>(refresh).tooltip!;
        expect(find.text('Refresh task list'), findsNothing);
        expect(
          tester.getRect(refresh).left,
          greaterThan(
            tester
                .getRect(
                  find.byKey(
                    const ValueKey<(String, TaskSchedule?)>((
                      'tasks.type',
                      TaskSchedule.multi,
                    )),
                  ),
                )
                .right,
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(refresh));
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();
        expect(find.text(refreshTooltip), findsOneWidget);
        expect(tester.takeException(), isNull);
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        await mouse.removePointer();
        await tester.tap(refresh);
        expect(model.refreshCalls, 1);
        final group = find.byKey(const ValueKey('tasks.add-actions'));
        final add = find.byKey(const ValueKey('tasks.add'));
        expect(
          find.descendant(of: add, matching: find.byIcon(Icons.add)),
          findsOneWidget,
        );
        final compactWidth = tester.getSize(group).width;
        final right = tester.getTopRight(add).dx;
        final date = find.byType(DateHeader);
        final dateRect = tester.getRect(date);
        expect(dateRect.center.dx, closeTo(width / 2, .1));
        model.toggleTaskSelection(task);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        final middleWidth = tester.getSize(group).width;
        expect(middleWidth, greaterThan(compactWidth));
        expect(tester.getRect(date), dateRect);
        await tester.pumpAndSettle();
        final expandedWidth = tester.getSize(group).width;
        expect(expandedWidth, greaterThan(middleWidth));
        expect(tester.getTopRight(add).dx, closeTo(right, .1));
        expect(tester.getRect(date), dateRect);
        model.toggleTaskSelection(task);
        await tester.pumpAndSettle();
        expect(tester.getSize(group).width, compactWidth);
        expect(tester.getRect(date), dateRect);
        await tester.tap(find.byKey(const ValueKey('tasks.week-layout')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('tasks.week.vertical')),
          findsOneWidget,
        );
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(model.currentUiFlags.isFormVisible, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'edge handles are hidden at viewport boundaries and return inside',
    (tester) async {
      final tasks = [
        range('Left', 19, 22),
        range('Inside', 23, 24),
        range('Right', 25, 30),
      ];
      Future<void> mount({double offset = 0, double width = 700}) =>
          tester.pumpWidget(
            createTestWidget(
              child: Align(
                alignment: Alignment.topLeft,
                child: DurationTaskStrip(
                  tasks: tasks,
                  firstDay: monday,
                  dayCount: 7,
                  columnWidth: 100,
                  viewportOffset: offset,
                  viewportWidth: width,
                  onOpen: (_) {},
                  onChanged: (_, start, end) async {},
                ),
              ),
            ),
          );
      bool hidden(String id, bool start) {
        final handle = find.byKey(ValueKey(('duration.resize', id, start)));
        return tester
            .widget<AbsorbPointer>(
              find
                  .ancestor(of: handle, matching: find.byType(AbsorbPointer))
                  .first,
            )
            .absorbing;
      }

      await mount();
      expect(hidden('Left', true), isTrue);
      expect(hidden('Left', false), isFalse);
      expect(hidden('Inside', true), isFalse);
      expect(hidden('Inside', false), isFalse);
      expect(hidden('Right', true), isFalse);
      expect(hidden('Right', false), isTrue);
      await mount(offset: 200, width: 200);
      expect(hidden('Inside', true), isTrue);
      expect(hidden('Inside', false), isTrue);
      await mount();
      expect(hidden('Inside', true), isFalse);
      expect(hidden('Inside', false), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('resizing to a boundary completes despite hiding the handle', (
    tester,
  ) async {
    final task = range('Resize', 23, 25);
    DateTime? saved;
    await tester.pumpWidget(
      createTestWidget(
        child: Align(
          alignment: Alignment.topLeft,
          child: DurationTaskStrip(
            tasks: [task],
            firstDay: monday,
            dayCount: 7,
            columnWidth: 100,
            onOpen: (_) {},
            onChanged: (_, start, end) async => saved = end,
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(
        find.byKey(const ValueKey(('duration.resize', 'Resize', false))),
      ),
    );
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(saved, DateTime(2026, 12, 27, 0, 0, 0, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'weekly duration panel has a tinted glass surface without a title',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        createTestWidget(
          child: TimelineBody(
            events: const [],
            dateOnlyTasks: [range('Duration task', 22, 24)],
            weekStart: monday,
            anchorDate: monday,
            topPadding: 0,
            onToggleTask: (_) {},
            onEventChanged: (_, {startMinutes, durationMinutes, newDate}) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('duration.panel'));
      expect(
        find.descendant(of: panel, matching: find.text('Duration')),
        findsNothing,
      );
      expect(
        find.descendant(of: panel, matching: find.byType(HeaderGlass)),
        findsOneWidget,
      );
      final surface = tester.widget<Container>(
        find
            .descendant(
              of: panel,
              matching: find.byWidgetPredicate(
                (w) => w is Container && w.decoration is BoxDecoration,
              ),
            )
            .first,
      );
      final color = (surface.decoration! as BoxDecoration).color!;
      expect(color.a, greaterThan(.5));
      expect(color.r + color.g + color.b, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
}
