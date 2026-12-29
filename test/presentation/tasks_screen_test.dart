import '../support/task_view_actions.dart';
import 'package:life_os/core/ui/month_calendar.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/features/tasks/presentation/components/task_schedule.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:rxdart/rxdart.dart';

import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/ui/empty_placeholder.dart';
import 'package:life_os/features/tasks/presentation/components/task_view_picker.dart';
import 'package:life_os/core/ui/task_drag.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:projects_api/projects_api.dart' show Project;
import 'package:tasks_api/tasks_api.dart' show Task, Wrapped;
import 'package:life_os/features/tasks/presentation/components/collapsible_task_form.dart';
import 'package:life_os/features/tasks/presentation/components/day_calendar.dart';
import 'package:life_os/features/tasks/presentation/components/task_calendar.dart';
import 'package:life_os/features/tasks/presentation/tasks_screen.dart';
import 'package:life_os/l10n/app_localizations.dart';

import '../test_helpers.dart';

class FakeTasksViewModel extends Fake implements TasksViewModel {
  final BehaviorSubject<TaskScreenState> _stateController;
  final BehaviorSubject<TasksUiFlags> _uiFlagsController;
  final BehaviorSubject<TaskFilterConfig> _filterController;
  bool _shouldRenderForm = false;
  Task _draftTask = Task.blank();
  TaskWithProject? _activeTaskWithProject;
  final List<Task> _selectedTasks = [];
  final List<Task> _allTasks;
  final List<Project> projects;
  int refreshCalls = 0;
  Future<void> Function(String, DateTime?, DateTime?)? schedule;

  @override
  Future<void> scheduleTask(String id, DateTime? start, DateTime? end) =>
      schedule!(id, start, end);

  FakeTasksViewModel({
    TaskScreenState? initialState,
    bool? initialFormVisible,
    TaskFilterConfig? initialFilter,
    List<Task>? allTasks,
    List<Project>? projects,
  }) : _stateController = BehaviorSubject<TaskScreenState>.seeded(
         initialState ?? const TasksLoading(),
       ),
       _uiFlagsController = BehaviorSubject<TasksUiFlags>.seeded(
         TasksUiFlags(isFormVisible: initialFormVisible ?? false),
       ),
       _filterController = BehaviorSubject<TaskFilterConfig>.seeded(
         initialFilter ?? TaskFilterConfig(anchorDate: DateTime.now()),
       ),
       _allTasks = allTasks ?? [],
       projects = projects ?? [];

  @override
  Stream<TaskScreenState> get state => _stateController.stream;

  @override
  Stream<TasksUiFlags> get uiFlags => _uiFlagsController.stream;

  @override
  TasksUiFlags get currentUiFlags => _uiFlagsController.value;

  @override
  Stream<TaskFilterConfig> get currentFilter => _filterController.stream;

  @override
  TaskFilterConfig get currentFilterValue => _filterController.value;

  @override
  bool get shouldRenderForm => _shouldRenderForm;

  @override
  Task get draftTask => _draftTask;

  @override
  TaskWithProject? get activeTaskWithProject => _activeTaskWithProject;

  @override
  List<Task> get selectedTasks => _selectedTasks;

  @override
  void updateFilter(TaskFilterConfig Function(TaskFilterConfig) updater) {
    _filterController.add(updater(_filterController.value));
  }

  @override
  void resetFilters() {
    final current = _filterController.value;
    _filterController.add(TaskFilterConfig(anchorDate: current.anchorDate));
  }

  @override
  void toggleTaskSelection(Task task) {
    final exists = _selectedTasks.any((t) => t.id == task.id);
    if (exists) {
      _selectedTasks.removeWhere((t) => t.id == task.id);
    } else {
      _selectedTasks.add(task);
    }
    if (_stateController.valueOrNull case final TasksLoaded state) {
      _stateController.add(
        TasksLoaded(
          curTask: state.curTask,
          tasks: state.tasks,
          selectedTasks: List.from(_selectedTasks),
        ),
      );
    }
  }

  @override
  void showForm() {
    _shouldRenderForm = true;
    _uiFlagsController.add(currentUiFlags.copyWith(isFormVisible: true));
  }

  @override
  void hideForm() {
    _uiFlagsController.add(currentUiFlags.copyWith(isFormVisible: false));
    _draftTask = Task.blank();
  }

  @override
  void disableForm() {
    _shouldRenderForm = false;
  }

  @override
  void startEditingTask(TaskWithProject item) {
    _activeTaskWithProject = item;
  }

  @override
  Future<void> toggleTask(Task task) async {}

  @override
  Future<void> updateTask(Task task) async {}

  @override
  Future<void> updateTaskFromEditor(Task task) => updateTask(task);

  @override
  Future<void> addTask(Task task) async {}

  @override
  Future<void> deleteTask(String id) async {}

  @override
  Stream<List<Project>> watchProjects() => Stream.value(projects);

  @override
  Stream<List<Task>> watchAllTasks() => Stream.value(_allTasks);

  @override
  Stream<List<TaskWithProject>> watchCalendarTasks({
    int bufferDays = 0,
    DatePeriod? period,
  }) => const Stream.empty();

  @override
  void toggleEventMode() {
    _uiFlagsController.add(
      currentUiFlags.copyWith(isEventMode: !currentUiFlags.isEventMode),
    );
  }

  @override
  void initialize() {}

  @override
  void refresh() => refreshCalls++;

  @override
  Future<void> dispose() async {
    _stateController.close();
    _uiFlagsController.close();
    _filterController.close();
  }
}

void main() {
  group('TasksScreen', () {
    late FakeTasksViewModel viewModel;
    late DateTime today;

    setUp(() {
      today = DateTime.now().startOfDay;
      viewModel = FakeTasksViewModel(
        initialFilter: TaskFilterConfig(
          anchorDate: today,
          period: DatePeriod.day,
        ),
      );
    });

    tearDown(() {
      viewModel.dispose();
    });

    Widget createWidgetUnderTest({bool withScaffold = false}) {
      return MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        scrollBehavior: const AppScrollBehavior(),
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: AppColors.surfaceDim,
          colorScheme: const ColorScheme.dark(
            surface: AppColors.surface,
            primary: AppColors.primary,
            onSurface: Colors.white,
          ),
        ),
        home: withScaffold
            ? Scaffold(body: TasksScreen(viewModel: viewModel))
            : TasksScreen(viewModel: viewModel),
      );
    }

    testWidgets('week drops move immediately and roll back failed saves', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final monday = DateTime(2026, 11, 9);
      final tuesday = DateTime(2026, 11, 10);
      final wednesday = DateTime(2026, 11, 11);
      final original = Task.blank().copyWith(
        title: 'Move immediately',
        startsAt: Wrapped(monday.copyWith(hour: 9)),
        endsAt: Wrapped(monday.copyWith(hour: 10)),
      );
      void publish(Task task) => viewModel._stateController.add(
        TasksLoaded(
          tasks: [TaskWithProject(task: task)],
          selectedTasks: [],
        ),
      );
      viewModel.updateFilter(
        (filter) =>
            filter.copyWith(period: DatePeriod.week, anchorDate: monday),
      );
      publish(original);
      var gate = Completer<void>();
      final schedules = <(DateTime?, DateTime?)>[];
      viewModel.schedule = (_, start, end) {
        schedules.add((start, end));
        return gate.future;
      };
      await tester.pumpWidget(createWidgetUnderTest(withScaffold: true));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('tasks.week.horizontal')),
        findsOneWidget,
      );
      Finder card(DateTime day) =>
          find.byKey(ValueKey(('week.task', day, original.id)));
      Future<void> drop(DateTime source, DateTime target) async {
        final gesture = await tester.startGesture(
          tester.getCenter(card(source)),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveTo(
          tester.getCenter(find.byKey(ValueKey(('week.day', target)))),
        );
        await tester.pump();
        await gesture.up();
        await tester.pump();
      }

      await drop(monday, tuesday);
      expect(gate.isCompleted, isFalse);
      expect(card(monday), findsNothing);
      expect(card(tuesday), findsOneWidget);
      publish(original);
      await tester.pump();
      expect(card(monday), findsNothing);
      expect(card(tuesday), findsOneWidget);
      expect(tester.widget<TaskDraggable>(card(tuesday)).enabled, isTrue);
      final firstSave = gate;
      gate = Completer<void>();
      await drop(tuesday, wednesday);
      expect(firstSave.isCompleted, isFalse);
      expect(card(tuesday), findsNothing);
      expect(card(wednesday), findsOneWidget);
      expect(schedules, [
        (tuesday.copyWith(hour: 9), tuesday.copyWith(hour: 10)),
        (wednesday.copyWith(hour: 9), wednesday.copyWith(hour: 10)),
      ]);
      firstSave.completeError(StateError('Earlier save failed'));
      await tester.pump();
      expect(card(wednesday), findsOneWidget);
      publish(original);
      await tester.pump();
      expect(card(wednesday), findsOneWidget);
      gate.complete();
      await tester.pump();
      expect(card(wednesday), findsOneWidget);
      final moved = moveTaskScheduleToDay(original, monday, wednesday);
      publish(moved);
      await tester.pumpAndSettle();
      expect(tester.widget<TaskDraggable>(card(wednesday)).enabled, isTrue);

      gate = Completer<void>();
      await drop(wednesday, tuesday);
      expect(card(wednesday), findsNothing);
      expect(card(tuesday), findsOneWidget);
      gate.completeError(StateError('Save failed'));
      await tester.pumpAndSettle();
      expect(card(wednesday), findsOneWidget);
      expect(card(tuesday), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final width in [360.0, 1100.0]) {
      testWidgets(
        'refresh button remains available after a load error at $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.reset);
          viewModel.updateFilter(
            (old) => old.copyWith(period: DatePeriod.week),
          );
          final filter = viewModel.currentFilterValue;
          viewModel._stateController.add(const TasksError('Read failed'));
          await tester.pumpWidget(createWidgetUnderTest());
          await tester.pumpAndSettle();

          final refresh = find.byTooltip('Refresh task list');
          await tester.ensureVisible(refresh);
          await tester.pumpAndSettle();
          expect(refresh.hitTestable(), findsOneWidget);
          await tester.tap(refresh);
          await tester.pump();

          expect(viewModel.refreshCalls, 1);
          expect(viewModel.currentFilterValue, filter);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('calendar follows the list period and preserves it on resize', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 650);
      addTearDown(tester.view.reset);
      viewModel._stateController.add(const TasksEmpty());
      await tester.pumpWidget(createWidgetUnderTest());

      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      TaskCalendar calendar() =>
          tester.widget<TaskCalendar>(find.byType(TaskCalendar));
      expect(calendar().isWeek, isTrue);
      expect(viewModel.currentFilterValue.period, DatePeriod.week);
      expect(find.byTooltip('Календарь на день'), findsNothing);

      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('List'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();
      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      expect(calendar().isWeek, isFalse);
      expect(viewModel.currentFilterValue.period, DatePeriod.day);
      expect(viewModel.currentFilterValue.anchorDate, today);
      expect(find.byTooltip('Календарь на неделю'), findsNothing);

      await tester.tap(find.byTooltip('Next day'));
      await tester.pumpAndSettle();
      final tomorrow = DateUtils.addDaysToDate(today, 1);
      expect(viewModel.currentFilterValue.anchorDate, tomorrow);

      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('List'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      await expandTaskViews(tester);
      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      expect(calendar().isWeek, isTrue);
      expect(viewModel.currentFilterValue.period, DatePeriod.week);
      expect(viewModel.currentFilterValue.anchorDate, tomorrow);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(calendar().isWeek, isFalse);
      expect(viewModel.currentFilterValue.period, DatePeriod.week);

      tester.view.physicalSize = const Size(1100, 650);
      await tester.pumpAndSettle();
      expect(calendar().isWeek, isTrue);
    });

    testWidgets('types filter all views and month opens the selected day', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 920);
      addTearDown(tester.view.reset);
      final monday = DateTime(2026, 6, 1);
      final tasks = [
        createMockTask(title: 'Once', startsAt: monday.startOfDay),
        createMockTask(
          title: 'Timed',
          startsAt: monday.atTime(9),
          endsAt: monday.atTime(10),
        ),
        createMockTask(
          title: 'Flexible',
          startsAt: monday.startOfDay,
          endsAt: monday.addDays(2).startOfDay,
        ),
        createMockTask(
          title: 'Travel',
        ).copyWith(selectedDates: [monday, monday.addDays(1)]),
      ];
      viewModel.updateFilter((f) => f.copyWith(anchorDate: monday));
      viewModel._stateController.add(
        TasksLoaded(
          tasks: [
            for (final task in tasks) createMockTaskWithProject(task: task),
          ],
          selectedTasks: [],
        ),
      );
      await tester.pumpWidget(createWidgetUnderTest(withScaffold: true));
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final period = tester.getCenter(find.text('Month'));
      await expandTaskViews(tester);
      final mode = tester.getCenter(find.byIcon(Icons.view_kanban_outlined));
      expect(mode.dx, greaterThan(period.dx));
      expect(mode.dy, closeTo(period.dy, 2));
      for (final (index, kind) in TaskSchedule.values.indexed) {
        final filter = find.byKey(
          ValueKey<(String, TaskSchedule?)>(('tasks.type', kind)),
        );
        await tester.ensureVisible(filter);
        await tap(filter);
        for (final task in tasks) {
          expect(
            find.text(task.title),
            tasks.indexOf(task) <= index ? findsNothing : findsOneWidget,
          );
        }
      }
      await tap(
        find.byKey(
          const ValueKey<(String, TaskSchedule?)>((
            'tasks.type',
            TaskSchedule.multi,
          )),
        ),
      );
      await expandTaskViews(tester);
      await tap(find.byIcon(Icons.view_kanban_outlined));
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('Timed'), findsNothing);
      await expandTaskViews(tester);
      await tap(find.byIcon(Icons.event));
      final calendar = tester.widget<TaskCalendar>(find.byType(TaskCalendar));
      expect(
        calendar.includeTask!(createMockTaskWithProject(task: tasks.last)),
        isTrue,
      );
      expect(
        calendar.includeTask!(createMockTaskWithProject(task: tasks.first)),
        isFalse,
      );
      await tap(find.text('Month'));
      expect(find.byType(MonthCalendar), findsOneWidget);
      expect(find.text('Travel'), findsNWidgets(2));
      expect(find.text('Timed'), findsNothing);
      await tap(find.text('All'));
      expect(find.text('+1 more'), findsOneWidget);
      await tap(find.text('+1 more'));
      expect(viewModel.currentFilterValue.period, DatePeriod.day);
      expect(viewModel.currentFilterValue.anchorDate, monday);
      await tap(find.text('Month'));
      await tap(
        find.byKey(ValueKey(('month.task', monday.addDays(1), tasks.last.id))),
      );
      expect(viewModel.activeTaskWithProject!.task.id, tasks.last.id);
      expect(viewModel.currentFilterValue.period, DatePeriod.month);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'empty month at 360dp supports leap day, paging and adjacent days',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 780);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        viewModel.updateFilter(
          (f) => f.copyWith(
            anchorDate: DateTime(2028, 1, 31),
            period: DatePeriod.month,
          ),
        );
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest(withScaffold: true));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
        expect(viewModel.currentFilterValue.anchorDate, DateTime(2028, 2, 29));
        final next = find.byKey(ValueKey(('month.day', DateTime(2028, 3, 1))));
        await tester.ensureVisible(next);
        await tester.pumpAndSettle();
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(viewModel.currentFilterValue.anchorDate, DateTime(2028, 3, 1));
        expect(viewModel.currentFilterValue.period, DatePeriod.day);
        expect(tester.takeException(), isNull);
      },
    );

    group('Initial State', () {
      testWidgets('shows loading indicator initially', (tester) async {
        await tester.pumpWidget(createWidgetUnderTest());

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('shows empty placeholder when no tasks', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(EmptyPlaceholder), findsOneWidget);
      });

      testWidgets('shows error message when state is error', (tester) async {
        viewModel._stateController.add(
          const TasksError('Failed to load tasks'),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.text('Could not load tasks'), findsOneWidget);
      });
    });

    group('Task Mode - Day View', () {
      late List<TaskWithProject> mockTasks;

      setUp(() {
        mockTasks = [
          createMockTaskWithProject(
            task: createTaskWithTimes(
              start: today.atTime(9),
              end: today.atTime(10),
              title: 'Morning Task',
            ),
          ),
          createMockTaskWithProject(
            task: createTaskWithTimes(
              start: today.atTime(14),
              end: today.atTime(15),
              title: 'Afternoon Task',
            ),
          ),
        ];
      });

      for (final size in [const Size(520, 720), const Size(1100, 530)]) {
        testWidgets('short task list stretches below the header at $size', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          viewModel._stateController.add(
            TasksLoaded(
              curTask: mockTasks.first.task,
              tasks: mockTasks,
              selectedTasks: [],
            ),
          );
          await tester.pumpWidget(createWidgetUnderTest());
          await tester.pumpAndSettle();
          final list = find.byType(AnimatedList);
          final scrollable = find.descendant(
            of: list,
            matching: find.byType(Scrollable),
          );
          final position = tester.state<ScrollableState>(scrollable).position;
          final first = find.byKey(ValueKey(mockTasks.first.task.id));
          final originalRect = tester.getRect(first);
          expect(position.maxScrollExtent, 0);
          for (final delta in [const Offset(0, -120), const Offset(0, 120)]) {
            final gesture = await tester.startGesture(
              originalRect.bottomLeft + const Offset(16, 5),
            );
            await gesture.moveBy(delta * .2);
            await tester.pump();
            await gesture.moveBy(delta);
            await tester.pump(const Duration(milliseconds: 100));
            expect(position.pixels, 0);
            final stretchedRect = tester.getRect(first);
            expect(stretchedRect.top, greaterThanOrEqualTo(originalRect.top));
            expect(stretchedRect.height, greaterThan(originalRect.height));
            await gesture.up();
            await tester.pumpAndSettle();
            expect(tester.getRect(first), originalRect);
          }
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets(
        'long task list ends with the final card and refresh button',
        (tester) async {
          tester.view.physicalSize = const Size(1100, 530);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final tasks = List.generate(
            20,
            (index) => createMockTaskWithProject(
              task: createTaskWithTimes(
                start: today.atTime(9),
                title: 'Scrollable task $index',
              ),
            ),
          );
          viewModel._stateController.add(
            TasksLoaded(
              curTask: tasks.first.task,
              tasks: tasks,
              selectedTasks: [],
            ),
          );
          await tester.pumpWidget(createWidgetUnderTest());
          await tester.pumpAndSettle();
          final list = find.byType(AnimatedList);
          final refresh = find.byKey(const ValueKey('tasks.refresh'));
          expect(refresh.hitTestable(), findsNothing);
          final position = tester
              .state<ScrollableState>(
                find.descendant(of: list, matching: find.byType(Scrollable)),
              )
              .position;
          final first = find.byKey(ValueKey(tasks.first.task.id));
          await tester.dragFrom(
            tester.getBottomLeft(first) + const Offset(16, 5),
            const Offset(0, -250),
          );
          await tester.pumpAndSettle();
          expect(position.pixels, greaterThan(0));
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          final last = find.byKey(ValueKey(tasks.last.task.id));
          expect(last.hitTestable(), findsOneWidget);
          expect(
            tester.getBottomRight(last).dy,
            lessThanOrEqualTo(tester.getBottomRight(list).dy),
          );
          expect(refresh.hitTestable(), findsOneWidget);
          expect(
            tester.getTopLeft(refresh).dy,
            greaterThanOrEqualTo(tester.getBottomRight(last).dy),
          );
          await tester.tap(refresh);
          expect(viewModel.refreshCalls, 1);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('renders task list for day period', (tester) async {
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: today, period: DatePeriod.day),
        );
        viewModel._stateController.add(
          TasksLoaded(
            curTask: mockTasks.first.task,
            tasks: mockTasks,
            selectedTasks: [],
          ),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.text('Morning Task'), findsOneWidget);
        expect(find.text('Afternoon Task'), findsOneWidget);
      });

      testWidgets('shows calendar row for day period', (tester) async {
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: today, period: DatePeriod.day),
        );
        viewModel._stateController.add(
          TasksLoaded(
            curTask: mockTasks.first.task,
            tasks: mockTasks,
            selectedTasks: [],
          ),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(CalendarRow), findsOneWidget);
        expect(find.byType(DateTimelineCard), findsAtLeastNWidgets(7));
      });

      testWidgets('tapping day in calendar updates filter', (tester) async {
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: today, period: DatePeriod.day),
        );
        viewModel._stateController.add(
          TasksLoaded(
            curTask: mockTasks.first.task,
            tasks: mockTasks,
            selectedTasks: [],
          ),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        final dayCard = find.byWidgetPredicate(
          (widget) =>
              widget is DateTimelineCard &&
              widget.day == today.add(const Duration(days: 2)).day.toString(),
        );

        if (dayCard.evaluate().isNotEmpty) {
          await tester.tap(dayCard);
          await tester.pump();

          expect(
            viewModel.currentFilterValue.anchorDate,
            DateTime(today.year, today.month, today.day + 2),
          );
        }
      });
    });

    group('Task Mode - Week View', () {
      late DateTime weekStart;
      late List<TaskWithProject> mockTasks;

      setUp(() {
        weekStart = getWeekStart(today);
        mockTasks = [
          createMockTaskWithProject(
            task: createTaskWithTimes(
              start: weekStart.atTime(9),
              end: weekStart.atTime(10),
              title: 'Monday Task',
            ),
          ),
          createMockTaskWithProject(
            task: createTaskWithTimes(
              start: weekStart.addDays(2).atTime(14),
              end: weekStart.addDays(2).atTime(15),
              title: 'Wednesday Task',
            ),
          ),
        ];
      });

      testWidgets('renders week view with day sections', (tester) async {
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: weekStart, period: DatePeriod.week),
        );
        viewModel._stateController.add(
          TasksLoaded(
            curTask: mockTasks.first.task,
            tasks: mockTasks,
            selectedTasks: [],
          ),
        );

        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.text('Monday Task'), findsOneWidget);
        expect(find.text('Wednesday Task'), findsOneWidget);
        expect(find.byIcon(Icons.date_range_outlined), findsNothing);
      });

      testWidgets('shows a spanning task in each covered day section', (
        tester,
      ) async {
        final task = createMockTaskWithProject(
          task: createTaskWithTimes(
            start: weekStart.subtract(const Duration(days: 2)).atTime(9),
            end: weekStart.addDays(1).atTime(18),
            title: 'Spanning Task',
          ),
        );
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: weekStart, period: DatePeriod.week),
        );
        viewModel._stateController.add(
          TasksLoaded(curTask: task.task, tasks: [task], selectedTasks: []),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();
        expect(find.text('Spanning Task'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('tasks.duration-strip')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    });

    group('Header Panel', () {
      testWidgets('shows settings icon, mode switcher, and add button', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(SettingsIcon), findsOneWidget);
        expect(find.byIcon(Icons.check_box), findsOneWidget);
        expect(find.byIcon(Icons.event), findsNothing);
        expect(find.byIcon(Icons.add), findsOneWidget);
      });

      testWidgets('tapping add button shows form', (tester) async {
        final oldHandler = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('overflowed')) return;
          oldHandler?.call(details);
        };
        addTearDown(() => FlutterError.onError = oldHandler);

        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.add));
        await tester.pump();

        expect(viewModel._uiFlagsController.value.isFormVisible, isTrue);
      });

      testWidgets('shows pill switcher for task/event mode', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(TaskViewPicker), findsOneWidget);
      });
    });

    group('Hierarchy Overlay', () {
      testWidgets('shows hierarchy button in header', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byIcon(Icons.account_tree_rounded), findsOneWidget);
      });

      testWidgets('tapping hierarchy button toggles overlay', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.text('Hierarchy'), findsNothing);

        await tester.tap(find.byIcon(Icons.account_tree_rounded));
        await tester.pump();

        expect(find.text('Hierarchy'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.account_tree_rounded));
        await tester.pump();

        expect(find.text('Hierarchy'), findsNothing);
      });

      testWidgets('hierarchy overlay lists projects and tasks', (tester) async {
        final project = createMockProject(
          id: 'proj-1',
          name: 'Work',
          createdAt: today,
        );
        final task = createMockTask(
          id: 'task-1',
          title: 'Write report',
          projectId: 'proj-1',
          createdAt: today,
          updatedAt: today,
        );

        viewModel = FakeTasksViewModel(
          initialState: const TasksEmpty(),
          allTasks: [task],
          projects: [project],
        );
        viewModel._stateController.add(const TasksEmpty());
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.account_tree_rounded));
        await tester.pump();
        await tester.pump();

        expect(find.text('Work'), findsOneWidget);
        expect(find.text('Write report'), findsOneWidget);
      });
    });

    group('Period Tabs', () {
      testWidgets('shows Day, Week, Month tabs when not in event mode', (
        tester,
      ) async {
        viewModel._stateController.add(const TasksEmpty());
        viewModel._filterController.add(TaskFilterConfig(anchorDate: today));
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.text('Day'), findsOneWidget);
        expect(find.text('Week'), findsOneWidget);
        expect(find.text('Month'), findsOneWidget);
      });

      testWidgets('tapping period tab updates filter', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        viewModel._filterController.add(TaskFilterConfig(anchorDate: today));
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        await tester.tap(find.text('Week').first);
        await tester.pump();

        final captured = viewModel._filterController.value;
        expect(captured.period, DatePeriod.week);
      });

      testWidgets('tapping Month tab updates filter to month', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        viewModel._filterController.add(TaskFilterConfig(anchorDate: today));
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        await tester.tap(find.text('Month').first);
        await tester.pump();

        final captured = viewModel._filterController.value;
        expect(captured.period, DatePeriod.month);
      });
    });

    group('Calendar Row', () {
      testWidgets('shows calendar row when period is day', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: today, period: DatePeriod.day),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(CalendarRow), findsOneWidget);
        expect(find.byType(DateTimelineCard), findsWidgets);
      });

      testWidgets('hides calendar row when period is week', (tester) async {
        viewModel._stateController.add(const TasksEmpty());
        viewModel._filterController.add(
          TaskFilterConfig(anchorDate: today, period: DatePeriod.week),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();

        expect(find.byType(CalendarRow), findsNothing);
      });
    });

    group('DateTimelineCard', () {
      testWidgets('renders with correct day and weekday', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              scaffoldBackgroundColor: AppColors.surfaceDim,
              colorScheme: const ColorScheme.dark(
                surface: AppColors.surface,
                primary: AppColors.primary,
                onSurface: Colors.white,
              ),
            ),
            home: Scaffold(
              body: DateTimelineCard(
                day: '15',
                weekday: 'mon',
                isSelected: false,
                onTap: () {},
              ),
            ),
          ),
        );

        expect(find.text('15'), findsOneWidget);
        expect(find.text('mon'), findsOneWidget);
      });

      testWidgets('shows selected styling when isSelected is true', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              scaffoldBackgroundColor: AppColors.surfaceDim,
              colorScheme: const ColorScheme.dark(
                surface: AppColors.surface,
                primary: AppColors.primary,
                onSurface: Colors.white,
              ),
            ),
            home: Scaffold(
              body: DateTimelineCard(
                day: '15',
                weekday: 'mon',
                isSelected: true,
                onTap: () {},
              ),
            ),
          ),
        );

        // Should have gradient when selected
        expect(find.byType(AnimatedContainer), findsOneWidget);
      });

      testWidgets('calls onTap when tapped', (tester) async {
        bool tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              scaffoldBackgroundColor: AppColors.surfaceDim,
              colorScheme: const ColorScheme.dark(
                surface: AppColors.surface,
                primary: AppColors.primary,
                onSurface: Colors.white,
              ),
            ),
            home: Scaffold(
              body: DateTimelineCard(
                day: '15',
                weekday: 'mon',
                isSelected: false,
                onTap: () => tapped = true,
              ),
            ),
          ),
        );

        await tester.tap(find.byType(DateTimelineCard));
        await tester.pump();

        expect(tapped, isTrue);
      });
    });

    group('CalendarRow', () {
      testWidgets('renders 7 DateTimelineCards', (tester) async {
        final anchor = today;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              scaffoldBackgroundColor: AppColors.surfaceDim,
              colorScheme: const ColorScheme.dark(
                surface: AppColors.surface,
                primary: AppColors.primary,
                onSurface: Colors.white,
              ),
            ),
            home: Scaffold(
              body: CalendarRow(selectedDate: anchor, onDaySelected: (date) {}),
            ),
          ),
        );

        expect(find.byType(DateTimelineCard), findsNWidgets(7));
      });
    });

    group('Form', () {
      testWidgets('shows form when isFormVisible is true', (tester) async {
        final oldHandler = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('overflowed')) return;
          oldHandler?.call(details);
        };
        addTearDown(() => FlutterError.onError = oldHandler);

        viewModel._stateController.add(const TasksEmpty());
        viewModel._shouldRenderForm = true;
        viewModel._uiFlagsController.add(
          const TasksUiFlags(isFormVisible: true),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(find.byType(CollapsibleTaskForm), findsOneWidget);
      });

      testWidgets('hides form when isFormVisible is false', (tester) async {
        final oldHandler = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('overflowed')) return;
          oldHandler?.call(details);
        };
        addTearDown(() => FlutterError.onError = oldHandler);
        viewModel._stateController.add(const TasksEmpty());
        viewModel._shouldRenderForm = true;
        viewModel._uiFlagsController.add(
          const TasksUiFlags(isFormVisible: true),
        );
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(find.byType(CollapsibleTaskForm), findsOneWidget);

        viewModel._uiFlagsController.add(
          const TasksUiFlags(isFormVisible: false),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.byType(CollapsibleTaskForm), findsNothing);
      });
    });
  });
}
