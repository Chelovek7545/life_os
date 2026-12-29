import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/app.dart';
import 'package:life_os/main_screen.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show PulsePanelSlots;
import 'package:life_os/features/habits/presentation/todays_habits_panel.dart';
import 'package:life_os/features/habits/presentation/habits_calendar_panel.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/tasks/presentation/tasks_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_dashboard_header.dart';
import '../support/test_app.dart';

Future<void> pumpShell(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

class DraftPage extends StatefulWidget {
  const DraftPage({super.key});
  @override
  State<DraftPage> createState() => _DraftPageState();
}

class _DraftPageState extends State<DraftPage> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextField(key: const ValueKey('plugin-draft'), controller: controller);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('default navigation excludes Today and Week in both layouts', (
    tester,
  ) async {
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false),
    ))!;
    final destinations = app.ui.screens.map((screen) => screen.id);
    expect(destinations, isNot(contains('today')));
    expect(destinations, isNot(contains('planner')));
    expect(destinations, contains('workspace'));
    expect(app.navigation.open('today'), isFalse);
    expect(app.navigation.open('planner'), isFalse);
    expect(app.ui.panelsFor('today.tasks'), isEmpty);
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(diContainer: app));
    await pumpShell(tester);
    for (final id in ['today', 'planner']) {
      expect(find.byKey(ValueKey('navigation-rail:$id')), findsNothing);
    }
    tester.view.physicalSize = const Size(390, 844);
    await pumpShell(tester);
    for (final id in ['today', 'planner']) {
      expect(find.byKey(ValueKey('navigation-bar:$id')), findsNothing);
    }
    expect(
      find.byKey(const ValueKey('navigation-bar:workspace')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  testWidgets('settings move from Tasks to the rail in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(createTestApp))!;
    final railButton = find.byKey(const ValueKey('navigation-rail:settings'));
    final settings = find.byType(SettingsButton);

    try {
      await tester.pumpWidget(MyApp(diContainer: app));
      await pumpShell(tester);
      final center = tester.getCenter(railButton);
      expect(center.dx, lessThan(80));
      expect(center.dy, greaterThan(840));
      await tester.tap(railButton);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.pageBack();
      await pumpShell(tester);
      expect(app.navigation.selectedId, 'pulse');

      app.navigation.open('tasks');
      await pumpShell(tester);
      expect(settings, findsOneWidget);
      expect(tester.getCenter(railButton), center);

      tester.view.physicalSize = const Size(390, 844);
      await pumpShell(tester);
      expect(railButton, findsNothing);
      final tasksButton = find.descendant(
        of: find.byType(TasksScreen),
        matching: settings,
      );
      expect(tasksButton.hitTestable(), findsOneWidget);
      await tester.tap(tasksButton);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    } finally {
      await disposeTestApp(tester, app);
    }
  });

  testWidgets('Pulse shows Canvases instead of Hierarchy at every width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1000);
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false),
    ))!;
    await tester.pumpWidget(MyApp(diContainer: app));
    await pumpShell(tester);

    final canvases = find.text('Canvases');
    expect(canvases, findsOneWidget);
    expect(find.text('Hierarchy'), findsNothing);

    tester.view.physicalSize = const Size(1000, 1400);
    await pumpShell(tester);
    expect(canvases, findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await pumpShell(tester);
    expect(canvases, findsOneWidget);

    final create = find.byKey(const ValueKey('canvas-create'));
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Blank canvas'), findsOneWidget);
    expect(find.text('From structure'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1400, 1000);
    await pumpShell(tester);
    expect(canvases, findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  testWidgets(
    'registered destination appears in both layouts and retains its draft',
    (tester) async {
      final module = UiModuleSpec(
        id: 'extra.ui',
        panels: [
          PluginPanelContribution(
            id: 'extra.header',
            slot: PulsePanelSlots.toolbar,
            builder: (_, _) => const IconButton(
              tooltip: 'Pulse action',
              onPressed: null,
              icon: Icon(Icons.sync),
            ),
          ),
        ],
        screens: [
          PluginScreenContribution(
            id: 'extra',
            label: 'EXTRA',
            icon: Icons.extension,
            order: 40,
            builder: (_, _) => const DraftPage(),
          ),
        ],
      );
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false, uiModules: [module]),
      ))!;
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump();
      final header = find.byTooltip('Pulse action');
      final pulseAction = find.descendant(
        of: find.byType(PulseDashboardHeader),
        matching: header,
      );
      expect(pulseAction, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('navigation-rail:extra')));
      await pumpShell(tester);
      expect(header, findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('plugin-draft')),
        'Keep this draft',
      );
      app.navigation.open('pulse');
      await pumpShell(tester);
      app.navigation.open('extra');
      await pumpShell(tester);
      expect(find.text('Keep this draft'), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpShell(tester);
      expect(
        find.byKey(const ValueKey('navigation-bar:extra')),
        findsOneWidget,
      );
      expect(find.text('Keep this draft'), findsOneWidget);
      expect(header, findsNothing);
      app.navigation.open('pulse');
      await pumpShell(tester);
      expect(pulseAction, findsOneWidget);
      app.navigation.open('extra');
      await pumpShell(tester);
      app.ui.unregister('extra.ui');
      await pumpShell(tester);
      expect(app.navigation.selectedId, 'pulse');
      expect(find.byKey(const ValueKey('plugin-draft')), findsNothing);
      expect(header, findsNothing);
      await disposeTestApp(tester, app);
    },
  );

  test(
    'Pulse-to-Tasks navigation dispatches to the registered task editor',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final task = Task.blank().copyWith(title: 'Open through navigation');
      await app.tasksRepository.addTask(task);
      final context = app.navigation.contextFor(
        app.ui.screens.firstWhere((screen) => screen.id == 'pulse'),
      );
      expect(context.openScreen('tasks', argument: task), isTrue);
      expect(app.navigation.selectedId, 'tasks');
      expect(app.tasksViewModel.activeTaskWithProject?.task.id, task.id);
      expect(app.tasksViewModel.currentUiFlags.isFormVisible, isTrue);
    },
  );

  testWidgets(
    'habits panels and calendar detach without removing Pulse or reviving stale callbacks',
    (tester) async {
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump();
      expect(app.navigation.selectedId, 'pulse');
      expect(
        app.ui.panelsFor(PulsePanelSlots.center).single.id,
        'habits.today',
      );
      final open = tester
          .widget<TodaysHabitsPanel>(find.byType(TodaysHabitsPanel))
          .onOpenCalendar;
      final header = find.byType(HabitsMapHeader);
      final close = find.byTooltip('Close habit map');

      open();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final enteringTop = tester.getTopLeft(header).dy;
      await tester.pump(HabitsMapOverlay.transitionDuration);
      final openTop = tester.getTopLeft(header).dy;
      expect(openTop, lessThan(enteringTop));
      expect(tester.getSize(header).width, HabitsMapOverlay.maxWidth);

      await tester.tap(close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(header).dy, greaterThan(openTop));

      open();
      await tester.pump();
      await tester.pump(HabitsMapOverlay.transitionDuration);
      expect(header, findsOneWidget);
      expect(tester.getTopLeft(header).dy, closeTo(openTop, 1));
      await tester.tap(close);
      await tester.pump();
      await tester.pump(HabitsMapOverlay.transitionDuration);
      expect(header, findsNothing);

      open();
      await tester.pump();
      await tester.pump(HabitsMapOverlay.transitionDuration);
      expect(find.byType(HabitsCalendarPanel), findsOneWidget);
      app.ui.unregister('habits.ui');
      await pumpShell(tester);
      expect(find.byType(TodaysHabitsPanel), findsNothing);
      expect(find.byType(HabitsCalendarPanel), findsNothing);
      expect(find.byTooltip('Habit map'), findsNothing);
      open();
      await tester.pump();
      expect(app.navigation.selectedId, 'pulse');
      expect(find.byType(HabitsCalendarPanel), findsNothing);
      await tester.runAsync(app.plugins.stop);
      await pumpShell(tester);
      expect(find.text('Нет доступных экранов'), findsOneWidget);
      await disposeTestApp(tester, app);
    },
  );

  testWidgets('navigation handles a scrollable set of arbitrary destinations', (
    tester,
  ) async {
    var selected = -1;
    final screens = [
      for (var i = 0; i < 12; i++)
        PluginScreenContribution(
          id: 'screen$i',
          label: 'PAGE$i',
          icon: Icons.extension,
          builder: (_, _) => const SizedBox(),
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 320,
              child: SlidingNavBar(
                destinations: screens,
                selectedIndex: 0,
                onTap: (index) => selected = index,
              ),
            ),
          ),
        ),
      ),
    );
    final scroll = find.byType(SingleChildScrollView);
    await tester.drag(scroll, const Offset(-1000, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PAGE11'));
    await tester.pump();
    expect(selected, 11);
  });
}
