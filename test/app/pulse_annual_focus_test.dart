import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/ui/pulse_style.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/annual_focus_editor.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/annual_focus_panel.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_dashboard_cards.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_dashboard_header.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

Finder _inFocus(String text) => find.descendant(
  of: find.byType(AnnualFocusPanel),
  matching: find.text(text),
);

Finder _inEditor(String text) => find.descendant(
  of: find.byType(AnnualFocusEditor),
  matching: find.text(text),
);

void main() {
  testWidgets(
    'Yearly Goals keeps its surface and header fixed while content scrolls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        final goals = [
          for (var index = 0; index < 3; index++)
            Goal.create(
              name: 'Yearly goal $index with a long title',
              sphereId: '',
            ),
        ];
        for (final goal in goals) {
          await app.goalsRepository.addGoal(goal);
        }
        await SettingsService.setAnnualFocus(DateTime.now().year, [
          for (final goal in goals) goal.id,
        ]);
        return app;
      }))!;
      try {
        await tester.pumpWidget(MyApp(diContainer: app));
        app.navigation.open('pulse');
        await pumpStorage(tester);
        final panel = find.byType(AnnualFocusPanel);
        final l10n = tester.element(panel).l10n;
        final surface = find.byKey(
          const ValueKey('pulse.board.surface.annual-goals'),
        );
        final title = _inFocus(l10n.annualFocus);
        final yearMenu = find.descendant(
          of: panel,
          matching: find.byTooltip(l10n.annualFocusSelectYear),
        );
        final content = find.byKey(const ValueKey('pulse.annual.content'));
        final contentScroll = find.descendant(
          of: content,
          matching: find.byType(Scrollable),
        );
        final position = tester.state<ScrollableState>(contentScroll).position;
        final board = tester
            .state<ScrollableState>(
              find.ancestor(of: panel, matching: find.byType(Scrollable)),
            )
            .position;
        final surfaceRect = tester.getRect(surface);
        final titleRect = tester.getRect(title);
        final yearRect = tester.getRect(yearMenu);
        final firstGoal = _inFocus('Yearly goal 0 with a long title');
        final goalTop = tester.getTopLeft(firstGoal).dy;
        final boardOffset = board.pixels;
        final container = tester.widget<Container>(surface);
        final decoration = container.decoration! as BoxDecoration;
        final frame = container.foregroundDecoration! as BoxDecoration;
        expect(decoration.color, PulseStyle.panel);
        expect(frame.border, isNotNull);
        expect(position.maxScrollExtent, greaterThan(0));
        await tester.drag(contentScroll, const Offset(0, -160));
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        expect(tester.getTopLeft(firstGoal).dy, lessThan(goalTop));
        expect(board.pixels, boardOffset);
        expect(tester.getRect(surface), surfaceRect);
        expect(tester.getRect(panel), surfaceRect);
        expect(tester.getRect(title), titleRect);
        expect(tester.getRect(yearMenu), yearRect);
        expect(tester.takeException(), isNull);
      } finally {
        await disposeTestApp(tester, app);
      }
    },
  );

  testWidgets('Pulse tiles scroll only when their content overflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(createTestApp))!;
    final annual = find.byKey(const ValueKey('pulse.board.tile.annual-goals'));
    final today = find.byKey(const ValueKey('pulse.board.tile.today'));
    final scrollables = find.byType(Scrollable);
    final boardScroll = find.ancestor(of: annual, matching: scrollables);

    ScrollPosition position(Finder finder) =>
        tester.state<ScrollableState>(finder).position;

    try {
      final date = DateUtils.dateOnly(DateTime.now());
      final tomorrow = DateUtils.addDaysToDate(date, 1);
      await tester.runAsync(() async {
        for (var index = 0; index < 13; index++) {
          await app.tasksRepository.addTask(
            Task.blank().copyWith(
              title: 'Task $index',
              startsAt: Wrapped(index == 0 ? date : tomorrow),
            ),
          );
        }
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('pulse');
      await pumpStorage(tester);
      expect(
        tester.getRect(find.byType(AnnualFocusPanel)),
        rectMoreOrLessEquals(tester.getRect(annual), epsilon: .01),
      );

      final annualScroll = find.descendant(of: annual, matching: scrollables);
      final todayScroll = find.descendant(of: today, matching: scrollables);
      for (final finder in [annualScroll, todayScroll]) {
        final shortList = position(finder);
        expect(shortList.maxScrollExtent, 0);
        expect(shortList.physics.shouldAcceptUserOffset(shortList), isFalse);
      }

      final board = position(boardScroll);
      await tester.drag(annualScroll, const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(board.pixels, greaterThan(0));
      expect(position(annualScroll).pixels, 0);

      final header = tester.element(find.byType(PulseDashboardHeader));
      await tester.ensureVisible(find.byTooltip(header.l10n.nextDay));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(header.l10n.nextDay));
      await tester.pumpAndSettle();
      await tester.ensureVisible(today);
      await tester.pumpAndSettle();
      final boardOffset = board.pixels;
      await tester.drag(todayScroll, const Offset(0, -110));
      await tester.pumpAndSettle();
      expect(position(todayScroll).pixels, greaterThan(0));
      expect(board.pixels, boardOffset);
    } finally {
      await disposeTestApp(tester, app);
    }
  });

  testWidgets('Pulse remembers ordered goals by year and follows live goals', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await SettingsService.init();
      await SettingsService.setLocale(const Locale('ru'));
      return app;
    }))!;
    addTearDown(() async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.init();
    });
    final year = DateTime.now().year;
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final sphere = Sphere.create(name: 'Развитие');
    final language = Goal.create(
      name: 'Выучить испанский',
      description: 'Сдать экзамен B2',
      dueDate: DateTime(year, 12, 31),
      sphereId: sphere.id,
    );
    final reading = Goal.create(
      name: 'Читать каждый день',
      sphereId: sphere.id,
    );
    final running = Goal.create(
      name: 'Пробежать полумарафон',
      sphereId: sphere.id,
    );
    final saving = Goal.create(name: 'Накопить резерв', sphereId: sphere.id);
    final study = Project.create(name: 'Учёба', goalId: language.id);
    final exams = Project.create(name: 'Экзамены', parentProjectId: study.id);
    final task = Task.blank().copyWith(
      projectId: Wrapped(exams.id),
      status: TaskStatus.done,
    );
    final subtask = Task.blank().copyWith(parentTaskId: Wrapped(task.id));

    try {
      await tester.runAsync(() async {
        await app.spheresRepository.addSphere(sphere);
        for (final goal in [language, reading, running, saving]) {
          await app.goalsRepository.addGoal(goal);
        }
        await app.projectsRepository.addProject(study);
        await app.projectsRepository.addProject(exams);
        await app.tasksRepository.addTask(task);
        await app.tasksRepository.addTask(subtask);
        await app.tasksRepository.addTask(
          Task.blank().copyWith(
            title: 'План сегодня',
            startsAt: Wrapped(today),
          ),
        );
        await app.tasksRepository.addTask(
          Task.blank().copyWith(
            title: 'План завтра',
            startsAt: Wrapped(tomorrow),
          ),
        );
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('pulse');
      await pumpStorage(tester);
      expect(
        find.descendant(
          of: find.byType(PulseDashboardHeader),
          matching: find.byType(PulseWave),
        ),
        findsNothing,
      );
      Finder inToday(String text) => find.descendant(
        of: find.byType(PulseTodayCard),
        matching: find.text(text),
      );
      expect(inToday('План сегодня'), findsOneWidget);
      expect(inToday('План завтра'), findsNothing);
      await tester.tap(find.byTooltip('Следующий день'));
      await tester.pumpAndSettle();
      expect(inToday('План завтра'), findsOneWidget);
      expect(inToday('План сегодня'), findsNothing);
      await tester.tap(find.byTooltip('Предыдущий день'));
      await tester.pumpAndSettle();
      expect(inToday('План сегодня'), findsOneWidget);
      expect(
        tester.getTopLeft(_inFocus('Цели года')).dy,
        lessThan(tester.getTopLeft(find.byType(StatsPanel)).dy),
      );

      await tester.tap(_inFocus('Выбрать цели'));
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: find.byType(AnnualFocusEditor),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'испанский');
      await tester.pump();
      expect(_inEditor(running.name), findsNothing);
      await tester.tap(_inEditor(language.name));
      await tester.enterText(search, 'Развитие');
      await tester.pump();
      await tester.tap(_inEditor(reading.name));
      await tester.pump();
      await tester.tap(_inEditor(running.name));
      await tester.pumpAndSettle();
      expect(_inEditor('Выбрано 3 из 3'), findsOneWidget);
      final fourth = find.ancestor(
        of: _inEditor(saving.name),
        matching: find.byType(ListTile),
      );
      expect(tester.widget<ListTile>(fourth).enabled, isFalse);

      await tester.tap(find.byTooltip('Переместить выше: ${running.name}'));
      await tester.pump();
      await tester.tap(_inEditor('Сохранить'));
      await tester.pumpAndSettle();
      final languagePosition = tester.getTopLeft(_inFocus(language.name));
      final runningPosition = tester.getTopLeft(_inFocus(running.name));
      final readingPosition = tester.getTopLeft(_inFocus(reading.name));
      expect(languagePosition.dy, runningPosition.dy);
      expect(languagePosition.dx, lessThan(runningPosition.dx));
      expect(runningPosition.dx, lessThan(readingPosition.dx));
      expect(_inFocus('$year · 3 главных приоритета'), findsOneWidget);
      expect(_inFocus('01  /  РАЗВИТИЕ'), findsOneWidget);
      final annualTile = tester.getRect(
        find.byKey(const ValueKey('pulse.board.tile.annual-goals')),
      );
      expect(
        tester.getRect(find.byType(AnnualFocusPanel)),
        rectMoreOrLessEquals(annualTile, epsilon: .01),
      );
      final nextRow = tester.getTopLeft(
        find.byKey(const ValueKey('pulse.board.tile.canvases')),
      );
      expect(
        nextRow.dy - tester.getBottomLeft(find.byType(AnnualFocusPanel)).dy,
        closeTo(12, .01),
      );
      final indicators = find.descendant(
        of: find.byType(AnnualFocusPanel),
        matching: find.byType(LinearProgressIndicator),
      );
      expect(indicators, findsNWidgets(3));
      for (var index = 0; index < 3; index++) {
        expect(
          tester.getBottomLeft(indicators.at(index)).dy,
          lessThan(annualTile.bottom),
        );
      }
      expect(_inFocus('50%'), findsOneWidget);
      expect(_inFocus('0%'), findsNWidgets(2));

      await tester.runAsync(
        () => app.tasksRepository.setTaskStatus(subtask.id, TaskStatus.done),
      );
      await pumpStorage(tester);
      expect(_inFocus('50%'), findsNothing);
      expect(_inFocus('100%'), findsOneWidget);

      await tester.tap(_inFocus(language.name));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(
        find.textContaining(language.description, findRichText: true),
        findsNothing,
      );

      await _chooseYear(tester, year + 1);
      expect(_inFocus(language.name), findsNothing);
      await tester.tap(_inFocus('Выбрать цели'));
      await tester.pumpAndSettle();
      await tester.tap(_inEditor(saving.name));
      await tester.pump();
      await tester.tap(_inEditor('Сохранить'));
      await tester.pumpAndSettle();
      expect(_inFocus(saving.name), findsOneWidget);

      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(_inFocus(saving.name), findsOneWidget);
      await _chooseYear(tester, year);
      final first = tester.getTopLeft(_inFocus(language.name));
      final second = tester.getTopLeft(_inFocus(running.name));
      final third = tester.getTopLeft(_inFocus(reading.name));
      expect(first.dx, second.dx);
      expect(first.dy, lessThan(second.dy));
      expect(second.dy, lessThan(third.dy));

      final renamed = language.copyWith(name: 'Сдать экзамен по испанскому');
      await tester.runAsync(() async {
        await app.goalsRepository.updateGoal(renamed);
        await app.goalsRepository.deleteGoal(running.id);
        final preferences = await SharedPreferences.getInstance();
        await preferences.reload();
        await SettingsService.init();
      });
      await pumpStorage(tester);
      expect(_inFocus(running.name), findsNothing);
      expect(_inFocus(renamed.name), findsOneWidget);
      expect(SettingsService.annualFocus.value[year], [
        language.id,
        running.id,
        reading.id,
      ]);
      expect(SettingsService.annualFocus.value[year + 1], [saving.id]);

      await tester.tap(find.byTooltip('Редактировать'));
      await tester.pumpAndSettle();
      expect(_inEditor('Выбрано 2 из 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Убрать из фокуса: ${reading.name}'));
      await tester.pump();
      await tester.tap(_inEditor('Отмена'));
      await tester.pumpAndSettle();
      expect(_inFocus(reading.name), findsOneWidget);

      await tester.tap(find.byTooltip('Редактировать'));
      await tester.pumpAndSettle();
      final selections = SettingsService.annualFocusStore;
      await tester.runAsync(
        () => selections.runExclusive(
          () => selections.write(year, [reading.id, renamed.id]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_inEditor('Сохранить'));
      await tester.pumpAndSettle();
      expect(SettingsService.annualFocus.value[year], [reading.id, renamed.id]);
      expect(
        tester.getTopLeft(_inFocus(reading.name)).dy,
        lessThan(tester.getTopLeft(_inFocus(renamed.name)).dy),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await disposeTestApp(tester, app);
    }
  });
}

Future<void> _chooseYear(WidgetTester tester, int year) async {
  await tester.tap(find.byTooltip('Выбрать год'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(PopupMenuItem<int>, '$year'));
  await tester.pumpAndSettle();
}
