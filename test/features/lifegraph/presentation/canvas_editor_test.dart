import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../support/canvas_finders.dart';
import 'package:life_os/core/ui/graph_task_progress.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goals_api/goals_api.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/ui/pill_switcher.dart';
import 'package:life_os/features/lifegraph/presentation/canvas_export.dart';
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_context_menu.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_entity_editor.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvases_panel.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_note_context_menu.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_theme.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:projects_api/projects_api.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../../support/test_app.dart';

Future<void> _until(
  WidgetTester tester,
  Finder finder, {
  bool exists = true,
}) async {
  for (var i = 0; i < 35; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty == exists) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(finder, exists ? findsOneWidget : findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('card and note menus blur the canvas when they open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 520);
    addTearDown(tester.view.reset);
    final oldBlur = SettingsService.hasBlur.value;
    SettingsService.hasBlur.value = true;
    addTearDown(() => SettingsService.hasBlur.value = oldBlur);
    const frame = ValueKey('context-menu-preview');
    late BuildContext anchorContext;
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          home: Builder(
            builder: (context) {
              anchorContext = context;
              return const Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: ColoredBox(color: Colors.white)),
                  Expanded(child: ColoredBox(color: Colors.black)),
                ],
              );
            },
          ),
        ),
      ),
    );
    final result = showCanvasNodeActions(
      anchorContext,
      const Rect.fromLTWH(260, 235, 280, 106),
      canEdit: true,
      canLink: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 64));

    final toolbar = find.byKey(const ValueKey('canvas-node-actions'));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(frame),
    );
    Future<void> expectBlurredEdge(
      int sampleY, {
      int minimumContrast = 80,
    }) async {
      final samples = (await tester.runAsync(() async {
        final picture = await boundary.toImage();
        try {
          final pixels = (await picture.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int redAt(int x) =>
              pixels.getUint8((sampleY * picture.width + x) * 4);
          return (near: redAt(396) - redAt(404), far: redAt(350) - redAt(450));
        } finally {
          picture.dispose();
        }
      }))!;
      expect(samples.far, greaterThan(minimumContrast), reason: '$samples');
      expect(samples.near.abs(), lessThan(samples.far * .65));
    }

    final sampleY = tester.getTopLeft(toolbar).dy.round() + 10;
    await expectBlurredEdge(sampleY);
    await tester.pumpAndSettle();
    await expectBlurredEdge(sampleY);
    Navigator.of(anchorContext).pop();
    await tester.pumpAndSettle();
    expect(await result, isNull);

    final noteAction = showGraphNoteContextMenu(
      anchorContext,
      const Offset(288, 164),
      canEdit: true,
      canConvert: true,
      canDelete: true,
      canSaveCopy: true,
    );
    await tester.pump();
    await expectBlurredEdge(169, minimumContrast: 55);
    await tester.pumpAndSettle();
    await expectBlurredEdge(169, minimumContrast: 55);
    final noteMenu = find.ancestor(
      of: canvasText('Заметка'),
      matching: find.byType(BackdropFilter),
    );
    expect(tester.getSize(noteMenu).width, lessThanOrEqualTo(272));
    await tester.tap(canvasText('Редактировать'));
    await tester.pumpAndSettle();
    expect(await noteAction, GraphNoteMenuAction.edit);
  });

  testWidgets('anchored actions fit above a button at the bottom edge', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 220);
    addTearDown(tester.view.reset);
    late BuildContext canvasContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            canvasContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    const button = Rect.fromLTRB(300, 184, 316, 212);
    final action = showCanvasContextMenu<int>(
      canvasContext,
      button,
      title: 'Карточка',
      actions: const [CanvasContextOption(1, 'Действие', Icons.edit_outlined)],
    );
    await tester.pumpAndSettle();
    final item = canvasText('Действие');
    final menu = tester.getRect(
      find.ancestor(of: item, matching: find.byType(BackdropFilter)),
    );
    expect(menu.bottom, closeTo(button.top - 4, .5));
    expect(menu.right, closeTo(312, .5));
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(await action, 1);
  });

  testWidgets('canvas chrome and context menu work in a wide viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 780);
    addTearDown(tester.view.reset);
    final task = Task.blank().copyWith(title: 'Проверить экспорт');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(task);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Доска редактора');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(task.id, const Offset(1200, 1000));
      await editor.flush();
      return (app, editor);
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: LifeGraphScreen(viewModel: editor),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(canvasText('Доска редактора'), findsOneWidget);
    expect(
      tester.widget<graph.GraphView>(find.byType(graph.GraphView)).theme,
      same(AppGraphThemes.dark),
    );
    final roundControls = tester.widgetList<graph.ControlButton>(
      find.byType(graph.ControlButton),
    );
    expect(
      roundControls.map((button) => button.tooltip),
      containsAll([
        'Назад',
        'Увеличить масштаб',
        'Уменьшить масштаб',
        'Вписать канвас',
        'Поиск по канвасу',
        'Фильтры канваса',
        'Настройки отображения',
        'Экспорт канваса',
        'Заметки канваса',
        'Рука',
        'Добавить карточку',
        'Выделение рамкой',
      ]),
    );
    expect(
      roundControls.every(
        (button) => identical(button.theme, AppGraphThemes.dark),
      ),
      isTrue,
    );
    final zoomIndicator = find.byKey(const ValueKey('canvas-zoom-indicator'));
    final zoomLabel = find.descendant(
      of: zoomIndicator,
      matching: find.byType(Text),
    );
    final initialZoom = tester.widget<Text>(zoomLabel).data;
    expect(initialZoom, matches(r'^\d+%$'));
    await tester.tap(find.byTooltip('Увеличить масштаб'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(zoomLabel).data, isNot(initialZoom));
    expect(find.byTooltip('Режим фокуса'), findsNothing);
    expect(find.byTooltip('Показать весь граф'), findsNothing);
    expect(find.byTooltip('Видимость слоёв'), findsNothing);
    expect(find.byTooltip('Разложить по веткам'), findsNothing);
    final tools = find.byKey(const ValueKey('canvas-tools'));
    final graphView = find.byType(graph.GraphView);
    expect(tester.getCenter(tools).dy, tester.getCenter(graphView).dy);
    final selection = find.byTooltip('Выделение рамкой');
    final hand = find.byTooltip('Рука');
    expect(selection, findsOneWidget);
    expect(tester.getCenter(selection).dx, tester.getCenter(hand).dx);
    expect(
      tester.getCenter(selection).dx,
      tester.getCenter(find.byTooltip('Добавить карточку')).dx,
    );
    final selectionControl = find.ancestor(
      of: selection,
      matching: find.byType(graph.ControlButton),
    );
    final handControl = find.ancestor(
      of: hand,
      matching: find.byType(graph.ControlButton),
    );
    await tester.tap(selection);
    await tester.pumpAndSettle();
    expect(tester.widget<graph.ControlButton>(selectionControl).active, isTrue);
    await tester.tap(hand);
    await tester.pumpAndSettle();
    expect(
      tester.widget<graph.ControlButton>(selectionControl).active,
      isFalse,
    );
    expect(tester.widget<graph.ControlButton>(handControl).active, isTrue);

    final camera = tester.widget<graph.GraphView>(graphView).camera!;
    final origin = editor.graph.single.position;
    final nodeCenter = camera.screenBoundsOfNode(task.id)!.center;
    await tester.dragFrom(
      nodeCenter,
      const Offset(90, 60),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      camera.screenBoundsOfNode(task.id)!.center.dx,
      greaterThan(nodeCenter.dx),
    );
    expect(editor.graph.single.position, origin);

    await tester.tap(selection);
    await tester.pumpAndSettle();
    expect(tester.widget<graph.ControlButton>(handControl).active, isFalse);
    expect(tester.widget<graph.ControlButton>(selectionControl).active, isTrue);
    await tester.tap(selection);
    await tester.pumpAndSettle();

    final settings = find.byTooltip('Настройки отображения');
    await tester.tap(settings);
    await tester.pumpAndSettle();
    final displayPanel = find.byKey(const ValueKey('canvas-display-panel'));
    final settingsBounds = tester.getRect(settings);
    final displayBounds = tester.getRect(displayPanel);
    expect(displayBounds.top, closeTo(settingsBounds.bottom + 8, .5));
    expect(displayBounds.right, closeTo(1200 - 12, .5));
    expect(find.byType(AlertDialog), findsNothing);
    expect(canvasText('Применить'), findsNothing);
    final focusZoom = find.byKey(const ValueKey('canvas-focus-zoom'));
    expect(canvasText('Приближение к ноде · 85%'), findsOneWidget);
    await tester.drag(focusZoom, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(canvasText('Приближение к ноде · 50%'), findsOneWidget);
    await tester.ensureVisible(canvasText('Сетка'));
    await tester.tap(canvasText('Сетка'));
    await tester.pumpAndSettle();
    expect(tester.widget<graph.GraphView>(graphView).showGrid, isFalse);
    await tester.ensureVisible(canvasText('Анимации'));
    await tester.tap(canvasText('Анимации'));
    await tester.pumpAndSettle();
    final view = tester.widget<graph.GraphView>(find.byType(graph.GraphView));
    expect(view.showGrid, isFalse);
    expect(view.animateTransitions, isFalse);
    expect(displayPanel, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Фильтры канваса'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(canvasText('Выполнено'));
    await tester.tap(canvasText('Выполнено'));
    await tester.pumpAndSettle();
    expect(canvasText(task.title), findsNothing);
    expect(canvasText('Применить'), findsNothing);
    expect(find.byKey(const ValueKey('canvas-filters-panel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
    await tester.pumpAndSettle();

    camera.zoomBy(.2 / camera.scale.value);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Поиск по канвасу'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const ValueKey('canvas-search-results')), findsNothing);
    await tester.enterText(find.byType(TextField), 'экспорт');
    await tester.pumpAndSettle();
    await tester.tap(canvasText(task.title).last);
    await tester.pumpAndSettle();
    final bounds = view.camera!.screenBoundsOfNode(task.id)!;
    expect(bounds.center.dx, closeTo(600, .5));
    expect(bounds.center.dy, closeTo(390, .5));
    expect(camera.scale.value, closeTo(.5, .001));

    await tester.tapAt(
      bounds.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Редактировать карточку'), findsOneWidget);
    expect(find.byTooltip('Связать с карточкой'), findsOneWidget);
    expect(find.byTooltip('Другие действия'), findsOneWidget);
    final contextButtons = tester.widgetList<IconButton>(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            const {
              'Редактировать карточку',
              'Связать с карточкой',
              'Достроить дерево',
              'Дублировать как стикер',
              'Убрать с канваса',
              'Другие действия',
            }.contains(widget.tooltip),
      ),
    );
    expect(contextButtons, hasLength(6));
    final toolbarFinder = find.byKey(const ValueKey('canvas-node-actions'));
    final toolbar = tester.getRect(toolbarFinder);
    expect(toolbar.bottom, lessThan(bounds.top));
    expect(toolbar.center.dx, closeTo(bounds.center.dx, .5));
    final blurFinder = find.descendant(
      of: toolbarFinder,
      matching: find.byType(BackdropFilter),
    );
    final blurSetting = SettingsService.hasBlur.value;
    addTearDown(() => SettingsService.hasBlur.value = blurSetting);
    expect(tester.widget<BackdropFilter>(blurFinder).enabled, isTrue);
    SettingsService.hasBlur.value = false;
    await tester.pump();
    final withoutBlur = tester.widget<BackdropFilter>(blurFinder);
    expect(withoutBlur.enabled, isFalse);
    expect(
      (withoutBlur.child as Material).color,
      AppColors.surfaceContainer.withValues(alpha: .90),
    );
    SettingsService.hasBlur.value = blurSetting;
    await tester.pump();
    for (final button in contextButtons) {
      expect(button.style?.backgroundColor?.resolve({}), Colors.transparent);
      expect(button.style?.shape?.resolve({}), isA<RoundedRectangleBorder>());
      expect(
        button.style?.side?.resolve({WidgetState.focused})?.color,
        AppColors.primaryContainer,
      );
      expect(tester.getSize(find.byTooltip(button.tooltip!)).height, 48);
    }
    expect(
      contextButtons
          .firstWhere((button) => button.tooltip == 'Связать с карточкой')
          .onPressed,
      isNull,
    );

    final moreButton = find.byTooltip('Другие действия');
    final moreBounds = tester.getRect(moreButton);
    await tester.tap(moreButton);
    await tester.pumpAndSettle();
    final focusAction = canvasText('Показать в центре');
    expect(focusAction, findsOneWidget);
    final moreMenu = tester.getRect(
      find.ancestor(of: focusAction, matching: find.byType(BackdropFilter)),
    );
    expect(moreMenu.top, closeTo(moreBounds.bottom + 4, .5));
    expect(moreMenu.right, closeTo(moreBounds.right, .5));
    await tester.tap(focusAction);
    await tester.pumpAndSettle();
    await tester.tapAt(
      bounds.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => tester.tap(find.byTooltip('Дублировать как стикер')),
    );
    await _until(tester, find.byType(graph.DefaultNoteCard));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<graph.DefaultNoteCard>(find.byType(graph.DefaultNoteCard))
          .theme,
      same(AppGraphThemes.dark),
    );
    expect(editor.notes.single.text, contains(task.title));

    await tester.tapAt(
      bounds.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(find.byTooltip('Убрать с канваса')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => editor.graphStream
          .firstWhere((nodes) => nodes.isEmpty)
          .timeout(const Duration(seconds: 2)),
    );
    expect(editor.nodeById(task.id), isNull);
    expect(
      await tester.runAsync(() => app.tasksRepository.getById(task.id)),
      isNotNull,
    );

    await tester.tap(find.byTooltip('Экспорт канваса'));
    await tester.pumpAndSettle();
    for (final format in CanvasExportFormat.values) {
      expect(canvasText(format.label), findsOneWidget);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(canvasText('Приближение к ноде · 50%'), findsOneWidget);
    await tester.tap(canvasText('Сбросить'));
    await tester.pumpAndSettle();
    expect(SettingsService.canvasFocusZoom.value, .85);
    expect(canvasText('Приближение к ноде · 85%'), findsOneWidget);
    expect(tester.widget<graph.GraphView>(graphView).showGrid, isTrue);
    await disposeTestApp(tester, app);
  });

  for (final width in [360.0, 720.0]) {
    testWidgets('inline search fits the canvas toolbar at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.reset);
      final task = Task.blank().copyWith(title: 'Найти карточку');
      final (app, editor) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.tasksRepository.addTask(task);
        final pulse = app.pulseScreenViewModel;
        final board = await pulse.createCanvas(title: 'Рабочая доска');
        final editor = await pulse.openCanvas(board);
        await editor.addCanvasEntity(task.id, const Offset(4000, 2000));
        return (app, editor);
      }))!;
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: LifeGraphScreen(viewModel: editor),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        final field = find.byKey(const ValueKey('canvas-search-field'));
        expect(field, findsOneWidget);
        final control = find.byKey(const ValueKey('canvas-search-control'));
        final bounds = tester.getRect(control);
        expect(bounds.left, greaterThanOrEqualTo(width < 660 ? 14 : 52));
        expect(bounds.right, lessThan(width - 90));
        expect(bounds.width, greaterThan(120));
        await tester.enterText(field, 'найти');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('canvas-search-result-${task.id}')),
        );
        await tester.pumpAndSettle();
        final camera = tester
            .widget<graph.GraphView>(find.byType(graph.GraphView))
            .camera!;
        final center = camera.screenBoundsOfNode(task.id)!.center;
        expect(center.dx, closeTo(width / 2, .5));
        expect(center.dy, closeTo(320, .5));
        expect(tester.takeException(), isNull);
      } finally {
        await disposeTestApp(tester, app);
      }
    });
  }

  testWidgets('narrow editor can switch boards inside the canvas flow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.pulseScreenViewModel.createCanvas(title: 'Первая доска');
      await app.pulseScreenViewModel.createCanvas(title: 'Вторая доска');
      return app;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(body: CanvasesPanel(model: app.pulseScreenViewModel)),
      ),
    );
    await tester.runAsync(() => tester.tap(canvasText('Первая доска')));
    final switcher = find.byTooltip('Переключить канвас');
    await _until(tester, switcher);
    await tester.pumpAndSettle();
    final anchor = tester.getRect(switcher);
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    final menu = tester.getRect(
      find.byKey(const ValueKey('canvas-switch-surface')),
    );
    expect(menu.top, closeTo(anchor.bottom + 8, .1));
    expect(menu.left, closeTo(anchor.left, .1));
    expect(menu.right, lessThan(360));
    final current = find.widgetWithText(OutlinedButton, 'Первая доска');
    expect(tester.widget<OutlinedButton>(current).onPressed, isNull);
    expect(canvasText('Текущий канвас'), findsOneWidget);
    expect(find.byTooltip('Закрыть').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(canvasText('Текущий канвас'), findsNothing);
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    final beforeDrag = camera.viewportCenter;
    await tester.dragFrom(
      const Offset(180, 475),
      const Offset(-70, -50),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('canvas-switch-surface')), findsNothing);
    expect(camera.viewportCenter, isNot(beforeDrag));
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(canvasText('Вторая доска')));
    final header = find.descendant(
      of: find.byType(LifeGraphScreen),
      matching: canvasText('Вторая доска'),
    );
    await _until(tester, header);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Добавить карточку'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  testWidgets('note creation opens beside the tools and inserts a sticker', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 740);
    addTearDown(tester.view.reset);
    final oldBlur = SettingsService.hasBlur.value;
    SettingsService.hasBlur.value = true;
    addTearDown(() => SettingsService.hasBlur.value = oldBlur);
    final oldShadows = debugDisableShadows;
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = oldShadows);
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Заметки',
      );
      return (app, await app.pulseScreenViewModel.openCanvas(board));
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    final capture = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: RepaintBoundary(
          key: capture,
          child: LifeGraphScreen(viewModel: editor),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('canvas-insertion-panel'));
    final note = find.byTooltip('Добавить заметку');
    final add = find.byTooltip('Добавить карточку');
    expect(
      find.ancestor(of: note, matching: find.byType(SingleChildScrollView)),
      findsNothing,
    );
    final motion = find.byKey(const ValueKey('canvas-insertion-motion'));
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .descendant(of: motion, matching: find.byType(FadeTransition))
              .first,
        )
        .opacity
        .value;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    // Sample beyond the glass surface, not just beyond the scroll viewport.
    final edge = tester.getRect(note).centerRight + const Offset(5, 0);
    Future<List<int>?> edgePixel() => tester.runAsync(() async {
      final boundary =
          capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final pixel = <int>[
        for (var y = edge.dy.floor() - 20; y <= edge.dy.floor() + 5; y++)
          for (var x = edge.dx.floor(); x < edge.dx.floor() + 12; x++)
            ...bytes.sublist(
              (y * image.width + x) * 4,
              (y * image.width + x) * 4 + 4,
            ),
      ];
      image.dispose();
      return pixel;
    });
    final beforeHover = await edgePixel();
    await mouse.moveTo(tester.getCenter(note));
    await tester.pumpAndSettle();
    expect(await edgePixel(), isNot(equals(beforeHover)));
    debugDisableShadows = oldShadows;
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(note).top,
      greaterThan(tester.getRect(find.byTooltip('Выделение рамкой')).bottom),
    );
    expect(tester.getRect(note).bottom, lessThan(tester.getRect(add).top));
    await tester.tap(note);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(
      tester.getRect(panel).left,
      greaterThan(
        tester.getRect(find.byKey(const ValueKey('canvas-tools'))).right,
      ),
    );
    for (final title in [
      'Пустой стикер',
      'Из Obsidian',
      'Из Markdown-хранилища',
      'Создать .md',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    Rect tile(String title) => tester.getRect(
      find
          .ancestor(
            of: find.text(title),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final stickerTile = tile('Пустой стикер');
    final obsidianTile = tile('Из Obsidian');
    final libraryTile = tile('Из Markdown-хранилища');
    final markdownTile = tile('Создать .md');
    expect(stickerTile.top, closeTo(obsidianTile.top, .01));
    expect(libraryTile.top, closeTo(markdownTile.top, .01));
    expect(libraryTile.top, greaterThan(stickerTile.bottom));
    expect(stickerTile.left, closeTo(libraryTile.left, .01));
    expect(obsidianTile.left, closeTo(markdownTile.left, .01));
    await tester.tap(note);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(panel, findsOneWidget);
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacity(), inExclusiveRange(0, 1));
    // Interrupt the opening animation by switching directly to notes.
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(find.text('Добавить из списка'), findsNothing);
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.tap(note);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1000, 500));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.tap(find.byTooltip('Заметки канваса'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.find_in_page_outlined), findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(360, 460);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    await tester.tap(note);
    await tester.pump();
    expect(opacity(), 1);
    await tester.tap(note);
    await tester.pump();
    expect(panel, findsNothing);
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel).right, lessThanOrEqualTo(360));
    expect(tester.getRect(panel).bottom, lessThanOrEqualTo(460));
    await tester.ensureVisible(find.text('Пустой стикер'));
    await tester.tap(find.text('Пустой стикер'));
    await _until(tester, find.byType(graph.DefaultNoteCard));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(editor.notes, hasLength(1));
    expect(panel, findsNothing);
    tester.view.physicalSize = const Size(360, 220);
    await tester.pumpAndSettle();
    final toolBounds = tester.getRect(
      find.byKey(const ValueKey('canvas-tools')),
    );
    expect(toolBounds.top, greaterThanOrEqualTo(0));
    expect(toolBounds.bottom, lessThanOrEqualTo(220));
    expect(tester.takeException(), isNull);
  });

  testWidgets('creates tasks and projects directly on a canvas', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 740);
    addTearDown(tester.view.reset);
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Новые объекты');
      return (app, await pulse.openCanvas(canvas));
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: LifeGraphScreen(viewModel: editor),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> submit(String name) async {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.runAsync(() => tester.tap(canvasText('Создать')));
      await _until(tester, find.byType(TextField), exists: false);
      await _until(
        tester,
        find.descendant(
          of: find.byType(graph.GraphView),
          matching: canvasText(name),
        ),
      );
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip('Добавить карточку'));
    await tester.pumpAndSettle();
    expect(canvasText('Добавить из списка'), findsOneWidget);
    expect(canvasText('Создать задачу'), findsNothing);
    expect(canvasText('Создать проект'), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    final insertion = find.byKey(const ValueKey('canvas-insertion-panel'));
    final tools = find.byKey(const ValueKey('canvas-tools'));
    expect(
      tester.getRect(insertion).left,
      greaterThan(tester.getRect(tools).right),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(insertion, findsNothing);
    await tester.tapAt(
      const Offset(250, 200),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(canvasText('Создать задачу'));
    await tester.pumpAndSettle();
    await submit('Задача с канваса');

    await tester.tapAt(
      const Offset(750, 200),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(canvasText('Создать проект'));
    await tester.pumpAndSettle();
    await submit('Проект с канваса');

    await tester.runAsync(() async {
      final task = editor.graph.singleWhere(
        (node) => node.label == 'Задача с канваса',
      );
      expect((await app.tasksRepository.getById(task.id))?.title, task.label);
      expect(
        (await app.projectsRepository.getAllProjects()).single.name,
        'Проект с канваса',
      );
    });
    expect(tester.takeException(), isNull);
    final canvasId = editor.currentCanvasId!;
    var flushed = false;
    final flushing = editor.flush().then((_) => flushed = true);
    for (var i = 0; i < 100 && !flushed; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
    }
    expect(flushed, isTrue);
    await flushing;
    final session = await app.graphStorageRepository.openCatalogCanvas(
      canvasId,
    );
    final raw = (await session.read())!;
    await disposeTestApp(tester, app);
    expect(CanvasBoardDocument(raw).nodes, hasLength(2));
  });

  testWidgets(
    'task editor shows live sequence and keeps the canvas interactive',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 780);
      addTearDown(tester.view.reset);
      final project = Project.create(name: 'Новый проект');
      final previous = Task.blank().copyWith(title: 'Подготовить материалы');
      final task = Task.blank().copyWith(
        title: 'Запланировать встречу',
        startsAt: Wrapped(DateTime(2027, 1, 12, 9, 30)),
        dueDate: Wrapped(DateTime(2027, 1, 20)),
        predecessorTaskIds: [previous.id],
        tags: const [Tag(id: 0, name: 'встречи', colorHex: 0xFF4A90D9)],
      );
      final next = Task.blank().copyWith(
        title: 'Отправить итоги',
        predecessorTaskIds: [task.id],
      );
      final (app, editor) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.projectsRepository.addProject(project);
        for (final item in [previous, task, next]) {
          await app.tasksRepository.addTask(item);
        }
        final pulse = app.pulseScreenViewModel;
        final canvas = await pulse.createCanvas(title: 'Планирование');
        final editor = await pulse.openCanvas(canvas);
        await editor.addCanvasEntity(task.id, const Offset(1200, 1000));
        return (app, editor);
      }))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: editor),
        ),
      );
      await _until(tester, canvasText(task.title));
      final camera = tester
          .widget<graph.GraphView>(find.byType(graph.GraphView))
          .camera!;
      camera.revealNode(task.id);
      await tester.pumpAndSettle();
      final scaleBeforeEditor = camera.scale.value;
      await tester.tapAt(
        camera.screenBoundsOfNode(task.id)!.center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Редактировать карточку'));
      final title = canvasText('Редактировать задачу');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final entering = tester.getTopLeft(title).dx;
      final projectField = find.byType(DropdownButtonFormField<String>);
      await _until(tester, projectField);
      await _until(tester, canvasText(next.title));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title).dx, lessThan(entering));
      expect(tester.getTopLeft(title).dx, greaterThan(690));
      final panel = tester.widget<CanvasEntityEditorPanel>(
        find.byType(CanvasEntityEditorPanel),
      );
      final viewport = camera.screenViewport!;
      final panelLeft = tester.getTopLeft(find.byKey(panel.boundsKey!)).dx;
      final taskCenter = camera.screenBoundsOfNode(task.id)!.center;
      expect(taskCenter.dx, closeTo((viewport.left + panelLeft) / 2, .5));
      expect(taskCenter.dy, closeTo(viewport.center.dy, .5));
      expect(camera.scale.value, closeTo(scaleBeforeEditor, .001));
      expect(canvasText('Предыдущая задача'), findsOneWidget);
      expect(canvasText(previous.title), findsOneWidget);
      expect(canvasText('Следующая задача'), findsOneWidget);
      await tester.runAsync(
        () => app.tasksRepository.updateTask(
          next.copyWith(title: 'Отправить протокол'),
        ),
      );
      await _until(tester, canvasText('Отправить протокол'));
      expect(canvasText(next.title), findsNothing);

      final before = camera.screenBoundsOfNode(task.id)!.center;
      await tester.dragFrom(const Offset(260, 300), const Offset(85, 55));
      await tester.pumpAndSettle();
      expect(
        camera.screenBoundsOfNode(task.id)!.center.dx,
        greaterThan(before.dx),
      );
      final scale = camera.scale.value;
      final zoom = find.byTooltip('Увеличить масштаб');
      expect(zoom.hitTestable(), findsOneWidget);
      await tester.tap(zoom);
      await tester.pumpAndSettle();
      expect(camera.scale.value, greaterThan(scale));
      expect(title, findsOneWidget);

      final statusSwitcher = find.byType(PillSwitcher);
      expect(tester.widget<PillSwitcher>(statusSwitcher).options, hasLength(4));
      expect(
        tester.widget<PillSwitcher>(statusSwitcher).selectedIndex,
        task.status.index,
      );
      final done = find.descendant(
        of: statusSwitcher,
        matching: find.byTooltip('Выполнено'),
      );
      await tester.ensureVisible(done);
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(
        tester.widget<PillSwitcher>(statusSwitcher).selectedIndex,
        TaskStatus.done.index,
      );

      final priority = find.byType(DropdownButtonFormField<int>);
      await tester.ensureVisible(priority);
      await tester.tap(priority);
      await tester.pumpAndSettle();
      await tester.tap(canvasText('Высокий').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(projectField);
      await tester.tap(projectField);
      await tester.pumpAndSettle();
      await tester.tap(canvasText(project.name).last);
      await tester.pumpAndSettle();

      final clearDeadline = find.byTooltip('Очистить дату · Дедлайн');
      await tester.ensureVisible(clearDeadline);
      await tester.tap(clearDeadline);
      await tester.pumpAndSettle();
      final selectEnd = find.byTooltip('Выбрать дату · Окончание');
      await tester.ensureVisible(selectEnd);
      await tester.tap(selectEnd);
      await tester.pumpAndSettle();
      final calendar = tester.widget<CalendarDatePicker>(
        find.byType(CalendarDatePicker),
      );
      calendar.onDateChanged(DateTime(2027, 1, 13));
      await tester.pump();
      await tester.tap(canvasText('Выбрать'));
      await tester.pumpAndSettle();

      await tester.runAsync(() => tester.tap(canvasText('Сохранить')));
      await _until(tester, title, exists: false);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      final saved = (await tester.runAsync(
        () => app.tasksRepository.getById(task.id),
      ))!;
      expect(saved.priority, 2);
      expect(saved.status, TaskStatus.done);
      expect(saved.projectId, project.id);
      expect(saved.startsAt, task.startsAt);
      expect(saved.endsAt?.day, 13);
      expect(saved.dueDate, isNull);
      expect(saved.description, isEmpty);
      expect(saved.tags.single.name, 'встречи');
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );

  testWidgets('compact task editor centers the card only when enabled', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 720);
    addTearDown(tester.view.reset);
    final task = Task.blank().copyWith(title: 'Задача на доске');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(task);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Канвас');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(task.id, const Offset(1200, 1000));
      await editor.flush();
      return (app, editor);
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await _until(tester, canvasText(task.title));
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    final position = editor.graph.single.position;
    final close = find.byTooltip('Закрыть редактор');
    Future<void> openEditor() async {
      await tester.longPressAt(camera.screenBoundsOfNode(task.id)!.center);
      await _until(tester, close);
      await tester.pumpAndSettle();
    }

    camera.focusCard(task.id);
    await tester.pumpAndSettle();
    final originalScale = camera.scale.value;
    await openEditor();

    final panel = tester.widget<CanvasEntityEditorPanel>(
      find.byType(CanvasEntityEditorPanel),
    );
    final panelBounds = tester.getRect(find.byKey(panel.boundsKey!));
    final tools = tester.getRect(find.byKey(const ValueKey('canvas-tools')));
    final viewport = camera.screenViewport!;
    final fitted = camera.screenBoundsOfNode(task.id)!;
    expect(
      fitted.center.dx,
      closeTo((viewport.left + panelBounds.left) / 2, .5),
    );
    expect(fitted.left, greaterThan(viewport.left));
    expect(fitted.right, lessThan(panelBounds.left));
    expect(fitted.overlaps(tools), isFalse);
    expect(camera.scale.value, lessThan(originalScale));
    expect(editor.graph.single.position, position);

    await tester.tap(close);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Настройки отображения'));
    await tester.pumpAndSettle();
    final toggle = find.widgetWithText(
      SwitchListTile,
      'Центрировать задачу при редактировании',
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
    await tester.pumpAndSettle();

    camera.focusCard(task.id);
    await tester.pumpAndSettle();
    final before = camera.screenBoundsOfNode(task.id);
    await openEditor();
    expect(camera.screenBoundsOfNode(task.id), before);
  });

  testWidgets('the card context menu builds its descendants', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 720);
    addTearDown(tester.view.reset);
    final task = Task.blank().copyWith(title: 'Задача');
    final child = Task.blank().copyWith(
      title: 'Добавленная подзадача',
      parentTaskId: Wrapped(task.id),
    );
    final next = Task.blank().copyWith(
      title: 'Следующая задача',
      predecessorTaskIds: [task.id],
    );
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(task);
      await app.tasksRepository.addTask(child);
      await app.tasksRepository.addTask(next);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Достроить дерево');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(task.id, const Offset(1200, 1000));
      await editor.flush();
      return (app, editor);
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    camera.focusCard(task.id);
    await tester.pumpAndSettle();
    expect(editor.nodeById(child.id), isNull);
    await tester.tapAt(
      camera.screenBoundsOfNode(task.id)!.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => tester.tap(find.byIcon(Icons.account_tree_outlined).hitTestable()),
    );
    await tester.pumpAndSettle();
    expect(canvasText('Только обычные'), findsOneWidget);
    expect(canvasText('Только пунктирные'), findsOneWidget);
    await tester.runAsync(() => tester.tap(canvasText('Только пунктирные')));
    await _until(tester, canvasText(next.title));
    await tester.pumpAndSettle();
    expect(editor.nodeById(child.id), isNull);
    expect(
      editor.graph.singleWhere((node) => node.id == next.id).predecessorIds,
      [task.id],
    );
    await tester.tapAt(
      camera.screenBoundsOfNode(task.id)!.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Достроить дерево').hitTestable().last);
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(canvasText('Только обычные')));
    await _until(tester, canvasText(child.title));
    await tester.pumpAndSettle();

    expect(editor.nodeById(child.id)?.parentId, task.id);
    expect(canvasText(child.title), findsOneWidget);
  });

  testWidgets(
    'trackpad pan over a card moves the canvas',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 720);
      addTearDown(tester.view.reset);
      final task = Task.blank().copyWith(title: 'Задача на канвасе');
      final (app, editor) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.tasksRepository.addTask(task);
        final pulse = app.pulseScreenViewModel;
        final canvas = await pulse.createCanvas(title: 'Жест на канвасе');
        final editor = await pulse.openCanvas(canvas);
        await editor.addCanvasEntity(task.id, const Offset(1200, 1000));
        return (app, editor);
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      await tester.pumpWidget(
        MaterialApp(home: LifeGraphScreen(viewModel: editor)),
      );
      await tester.pumpAndSettle();

      final camera = tester
          .widget<graph.GraphView>(find.byType(graph.GraphView))
          .camera!;
      camera.focusCard(task.id);
      await tester.pumpAndSettle();
      final card = canvasCards().hitTestable();
      expect(card, findsOneWidget);
      final cursor = tester.getCenter(card);
      final position = editor.graph.single.position;
      final scale = camera.scale.value;
      final center = camera.viewportCenter!;
      final trackpad = TestPointer(1, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(trackpad.panZoomStart(cursor));
      await tester.sendEventToBinding(
        trackpad.panZoomUpdate(cursor, pan: const Offset(36, 18)),
      );
      await tester.sendEventToBinding(
        trackpad.panZoomUpdate(cursor, pan: const Offset(104, 52)),
      );
      await tester.sendEventToBinding(trackpad.panZoomEnd());
      await tester.pumpAndSettle();

      expect(camera.viewportCenter!.dx, lessThan(center.dx));
      expect(camera.viewportCenter!.dy, lessThan(center.dy));
      expect(camera.scale.value, scale);
      expect(editor.graph.single.position, position);

      final pannedCenter = camera.viewportCenter;
      await tester.dragFrom(
        tester.getCenter(card),
        const Offset(80, 40),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(editor.graph.single.position.dx, greaterThan(position.dx));
      expect(editor.graph.single.position.dy, greaterThan(position.dy));
      expect(camera.viewportCenter, pannedCenter);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets('unbounded canvas fits and edits distant cards', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 720);
    addTearDown(tester.view.reset);
    final near = Task.blank().copyWith(title: 'Далеко слева');
    final far = Task.blank().copyWith(title: 'Далеко справа');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(near);
      await app.tasksRepository.addTask(far);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Большая доска');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(near.id, const Offset(-120000, -50000));
      await editor.addCanvasEntity(far.id, const Offset(210000, 80000));
      return (app, editor);
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: LifeGraphScreen(viewModel: editor),
      ),
    );
    await tester.pumpAndSettle();
    final graphView = find.byType(graph.GraphView);
    final viewport = tester.getRect(graphView);
    final camera = tester.widget<graph.GraphView>(graphView).camera!;
    expect(camera.scale.value, lessThan(.01));
    for (final task in [near, far]) {
      expect(
        viewport.contains(camera.screenBoundsOfNode(task.id)!.center),
        isTrue,
      );
    }

    final center = camera.viewportCenter!;
    await tester.dragFrom(
      viewport.center,
      const Offset(140, 100),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(camera.viewportCenter!.dx, lessThan(center.dx - 4200));

    camera.focusCard(near.id);
    await tester.pumpAndSettle();
    camera.zoomBy(1 / camera.scale.value);
    await tester.pumpAndSettle();
    expect(canvasText(far.title), findsNothing);
    expect(canvasText(near.title).hitTestable(), findsOneWidget);

    final nearPosition = editor.graph
        .firstWhere((node) => node.id == near.id)
        .position;
    await tester.dragFrom(
      camera.screenBoundsOfNode(near.id)!.center,
      const Offset(-80, -50),
    );
    await tester.pumpAndSettle();
    final moved = editor.graph
        .firstWhere((node) => node.id == near.id)
        .position;
    expect(moved.dx, lessThan(nearPosition.dx - 50));
    expect(moved.dy, lessThan(nearPosition.dy - 30));

    final point = viewport.center + const Offset(180, 120);
    final expected =
        camera.viewportCenter! + (point - viewport.center) / camera.scale.value;
    await tester.tapAt(
      point,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(canvasText('Создать задачу'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Новая за краем');
    await tester.runAsync(() => tester.tap(canvasText('Создать')));
    await _until(tester, find.byType(TextField), exists: false);
    await _until(
      tester,
      find.descendant(of: graphView, matching: canvasText('Новая за краем')),
    );
    final created = editor.graph.singleWhere(
      (node) => node.label == 'Новая за краем',
    );
    expect(created.position.dx, closeTo(expected.dx, 1));
    expect(created.position.dy, closeTo(expected.dy, 1));
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  testWidgets('groups the rectangle selection and drags its contents', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 780);
    addTearDown(tester.view.reset);
    final task = Task.blank().copyWith(title: 'Задача в рамке');
    final outside = Task.blank().copyWith(title: 'Задача снаружи');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(task);
      await app.tasksRepository.addTask(outside);
      final pulse = app.pulseScreenViewModel;
      final model = await pulse.openCanvas(
        await pulse.createCanvas(title: 'Группировка'),
      );
      await model.addCanvasEntity(task.id, const Offset(-240, -120));
      await model.addCanvasEntity(outside.id, const Offset(530, 180));
      await model.createNote(position: const Offset(35, 25));
      await model.flush();
      return (app, model);
    }))!;
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await tester.pumpAndSettle();
    final view = tester.widget<graph.GraphView>(find.byType(graph.GraphView));
    final camera = view.camera!;
    final taskBounds = camera.screenBoundsOfNode(task.id)!;
    final noteBounds = tester.getRect(find.byType(graph.DefaultNoteCard));
    final selection = taskBounds.expandToInclude(noteBounds).inflate(16);
    await tester.tap(find.byTooltip('Выделение рамкой'));
    await tester.pumpAndSettle();
    await tester.dragFrom(
      selection.topLeft,
      selection.bottomRight - selection.topLeft,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    // The gap between the selected objects also opens their context menu.
    await tester.tapAt(
      (taskBounds.bottomRight + noteBounds.topLeft) / 2,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(canvasText('Объединить в рамку'));
    final header = canvasText('Группа');
    await _until(tester, header);
    await tester.pumpAndSettle();
    final frame = editor.canvasFrames.value.single;
    final delta = const Offset(70, 45) / camera.scale.value;
    await tester.dragFrom(
      tester.getCenter(header),
      const Offset(70, 45),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      (editor.canvasFrames.value.single.bounds.topLeft -
              frame.bounds.topLeft -
              delta)
          .distance,
      lessThan(.01),
    );
    expect(
      (editor.graph.firstWhere((node) => node.id == task.id).position -
              const Offset(-240, -120) -
              delta)
          .distance,
      lessThan(.01),
    );
    expect(
      (editor.notes.single.position - const Offset(35, 25) - delta).distance,
      lessThan(.01),
    );
    expect(
      editor.graph.firstWhere((node) => node.id == outside.id).position,
      const Offset(530, 180),
    );

    Rect frameOnScreen() {
      final viewer = find.byType(InteractiveViewer);
      final transform = tester
          .widget<InteractiveViewer>(viewer)
          .transformationController!;
      return MatrixUtils.transformRect(
        transform.value,
        editor.canvasFrames.value.single.bounds,
      ).shift(tester.getTopLeft(viewer));
    }

    final movedFrame = editor.canvasFrames.value.single.bounds;
    final movedTask = editor.graph
        .firstWhere((node) => node.id == task.id)
        .position;
    final movedNote = editor.notes.single.position;
    await tester.dragFrom(
      frameOnScreen().centerRight,
      const Offset(54, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final wider = editor.canvasFrames.value.single.bounds;
    expect(wider.topLeft, movedFrame.topLeft);
    expect(
      wider.width,
      closeTo(movedFrame.width + 54 / camera.scale.value, .01),
    );
    expect(wider.height, movedFrame.height);

    await tester.dragFrom(
      frameOnScreen().topLeft + const Offset(1, 1),
      const Offset(-38, -30),
    );
    await tester.pumpAndSettle();
    final resized = editor.canvasFrames.value.single.bounds;
    expect((resized.bottomRight - wider.bottomRight).distance, lessThan(.01));
    expect(resized.left, closeTo(wider.left - 38 / camera.scale.value, .01));
    expect(resized.top, closeTo(wider.top - 30 / camera.scale.value, .01));
    expect(
      editor.graph.firstWhere((node) => node.id == task.id).position,
      movedTask,
    );
    expect(editor.notes.single.position, movedNote);

    Future<void> openFrameMenu({bool secondary = false}) async {
      await tester.tapAt(
        frameOnScreen().bottomCenter - const Offset(0, 11),
        kind: secondary ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
        buttons: secondary ? kSecondaryMouseButton : kPrimaryButton,
      );
      await tester.pumpAndSettle();
    }

    await openFrameMenu();
    expect(canvasText('Переименовать рамку'), findsNothing);
    await openFrameMenu();
    await tester.tap(canvasText('Переименовать рамку'));
    await tester.pumpAndSettle();
    final titleField = find.byKey(ValueKey('frame-title-editor:${frame.id}'));
    expect(titleField, findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(frameOnScreen().contains(tester.getTopLeft(titleField)), isTrue);
    await tester.enterText(titleField, 'Рабочая группа');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    final renamed = canvasText('Рабочая группа');
    await _until(tester, renamed);
    await tester.pumpAndSettle();
    expect(editor.canvasFrames.value.single.label, 'Рабочая группа');

    await openFrameMenu();
    await tester.tap(canvasText('Переименовать рамку'));
    await tester.pumpAndSettle();
    await tester.enterText(titleField, 'Отменённое название');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(titleField, findsNothing);
    expect(editor.canvasFrames.value.single.label, 'Рабочая группа');

    await openFrameMenu(secondary: true);
    await tester.tap(canvasText('Удалить рамку'));
    await _until(tester, renamed, exists: false);
    expect(editor.canvasFrames.value, isEmpty);
    expect(editor.graph, hasLength(2));
    expect(editor.notes, hasLength(1));

    await tester.tap(find.byTooltip('Добавить карточку'));
    await tester.pumpAndSettle();
    await tester.tap(canvasText('Создать рамку'));
    await _until(tester, header);
    expect(
      editor.canvasFrames.value.single.bounds.center,
      camera.viewportCenter,
    );
    await disposeTestApp(tester, app);
  });

  testWidgets('moved scaled cards stay put when frames and card sizes change', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    final inside = Task.blank().copyWith(title: 'Inside frame');
    final outside = Task.blank().copyWith(title: 'Outside frame');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.tasksRepository.addTask(inside);
      await app.tasksRepository.addTask(outside);
      final pulse = app.pulseScreenViewModel;
      final model = await pulse.openCanvas(
        await pulse.createCanvas(title: 'Stable positions'),
      );
      await model.addCanvasEntity(inside.id, const Offset(-240, -120));
      await model.addCanvasEntity(outside.id, const Offset(530, 180));
      await model.createNote(position: const Offset(35, 25));
      await model.groupCanvasSelection(
        graph.GraphSelection(
          nodeIds: [inside.id],
          noteIds: [model.notes.single.id],
        ),
      );
      await model.flush();
      return (app, model);
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    Future<void> resizeCards(double scale) async {
      await tester.tap(find.byTooltip('Настройки отображения'));
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider).first).onChanged!(scale);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
      await tester.pumpAndSettle();
    }

    await resizeCards(1.2);
    const delta = Offset(-70, 38);
    final before = camera.screenBoundsOfNode(outside.id)!;
    await tester.dragFrom(before.center, delta, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final moved = camera.screenBoundsOfNode(outside.id)!;
    expect((moved.topLeft - before.topLeft - delta).distance, lessThan(.01));
    await tester.dragFrom(
      tester.getCenter(canvasText('Группа')),
      const Offset(45, 28),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      (camera.screenBoundsOfNode(outside.id)!.topLeft - moved.topLeft).distance,
      lessThan(.01),
    );
    await resizeCards(.8);
    expect(
      (camera.screenBoundsOfNode(outside.id)!.topLeft - moved.topLeft).distance,
      lessThan(.01),
    );
    final note = editor.notes.single;
    editor.commitNoteResize(
      note.id,
      note.size.width + 40,
      note.size.height + 30,
      position: note.position,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(
      (camera.screenBoundsOfNode(outside.id)!.topLeft - moved.topLeft).distance,
      lessThan(.01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('note edge resize preserves opposite edges and saves geometry', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 720);
    addTearDown(tester.view.reset);
    final (app, canvas, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Размер заметки');
      final editor = await pulse.openCanvas(canvas);
      await editor.createNote(position: const Offset(-120, 80));
      await editor.flush();
      return (app, canvas, editor);
    }))!;
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    camera.zoomBy(.5 / camera.scale.value);
    await tester.pumpAndSettle();

    final note = find.byType(graph.DefaultNoteCard);
    final initial = editor.notes.single.position & editor.notes.single.size;
    final edge = tester.getRect(note).centerRight - const Offset(3, 0);
    await tester.dragFrom(
      edge,
      const Offset(40, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final wider = editor.notes.single.position & editor.notes.single.size;
    expect(wider.topLeft, initial.topLeft);
    expect(wider.width, closeTo(initial.width + 80, .01));
    expect(wider.height, initial.height);

    final corner = tester.getTopLeft(note) + const Offset(3, 3);
    await tester.dragFrom(corner, const Offset(-30, -25));
    await tester.pumpAndSettle();
    final larger = editor.notes.single.position & editor.notes.single.size;
    expect(larger.bottomRight, wider.bottomRight);
    expect(larger.left, closeTo(wider.left - 60, .01));
    expect(larger.top, closeTo(wider.top - 50, .01));

    final topRight = tester.getTopRight(note) + const Offset(-3, 3);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.moveTo(topRight);
    await tester.pumpAndSettle();
    await mouse.down(topRight);
    await mouse.moveBy(const Offset(20, -15));
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    final resized = editor.notes.single.position & editor.notes.single.size;
    expect(resized.bottomLeft, larger.bottomLeft);
    expect(resized.width, closeTo(larger.width + 40, .01));
    expect(resized.height, closeTo(larger.height + 30, .01));

    await tester.pumpWidget(const SizedBox());
    var closed = false;
    final closing = editor.dispose().whenComplete(() => closed = true);
    for (var i = 0; i < 100 && !closed; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
    }
    expect(closed, isTrue);
    await closing;
    final reopened = (await tester.runAsync(
      () => app.pulseScreenViewModel.openCanvas(canvas),
    ))!;
    expect(reopened.notes.single.position, const Offset(-180, 0));
    expect(reopened.notes.single.size, const Size(392, 230));
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: reopened)),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(tester.getCenter(note), const Offset(60, 30));
    await tester.pumpAndSettle();
    expect(reopened.notes.single.position.dx, greaterThan(-180));
    expect(reopened.notes.single.position.dy, greaterThan(0));
    expect(reopened.notes.single.size, const Size(392, 230));
    await disposeTestApp(tester, app);
  });

  testWidgets('canvas displays project and goal progress independently', (
    tester,
  ) async {
    final sphere = Sphere.create(name: 'Работа');
    final goal = Goal.create(name: 'Запуск', sphereId: sphere.id);
    final project = Project.create(
      name: 'Пилот',
    ).copyWith(dueDate: Wrapped(DateTime(2027, 3, 15)));
    final done = Task.blank().copyWith(
      title: 'Готова',
      status: TaskStatus.done,
    );
    final pending = Task.blank().copyWith(title: 'Осталась');
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.spheresRepository.addSphere(sphere);
      await app.goalsRepository.addGoal(goal);
      await app.projectsRepository.addProject(project);
      await app.tasksRepository.addTask(done);
      await app.tasksRepository.addTask(pending);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Доска проекта');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(goal.id, const Offset(900, 1000));
      await editor.addCanvasEntity(project.id, const Offset(1150, 1000));
      await editor.addCanvasEntity(done.id, const Offset(1400, 910));
      await editor.addCanvasEntity(pending.id, const Offset(1400, 1090));
      await editor.connectCanvasCards(goal.id, project.id);
      await editor.connectCanvasCards(project.id, done.id);
      await editor.connectCanvasCards(project.id, pending.id);
      return (app, editor);
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    await tester.pumpWidget(
      MaterialApp(home: LifeGraphScreen(viewModel: editor)),
    );
    await tester.pumpAndSettle();

    Finder cardWithTitle(String title) => find.ancestor(
      of: canvasText(title),
      matching: canvasCards(),
      matchRoot: true,
    );
    final projectCard = cardWithTitle(project.name);
    final goalCard = cardWithTitle(goal.name);
    final projectProgress = find.descendant(
      of: projectCard,
      matching: canvasText('50%'),
    );
    final projectScale = find.descendant(
      of: projectCard,
      matching: find.byElementPredicate((element) {
        final w = element.widget;
        return w is GraphTaskProgress ||
            (w is Semantics &&
                w.properties.value == '50%' &&
                element.findAncestorWidgetOfExactType<GraphTaskProgress>() ==
                    null);
      }),
    );
    final goalProgress = find.descendant(
      of: goalCard,
      matching: canvasText('1/2'),
    );
    final goalScale = find.descendant(
      of: goalCard,
      matching: find.byElementPredicate((element) {
        final w = element.widget;
        return w is GraphTaskProgress ||
            (w is Semantics &&
                w.properties.value == '50%' &&
                element.findAncestorWidgetOfExactType<GraphTaskProgress>() ==
                    null);
      }),
    );
    final deadline = find.byWidgetPredicate(
      (w) =>
          (w is Text && (w.data?.startsWith('До ') ?? false)) ||
          (w is Semantics && (w.properties.label?.startsWith('До ') ?? false)),
    );
    expect(projectProgress, findsOneWidget);
    expect(projectScale, findsOneWidget);
    final projectValue = tester.widget(projectScale);
    expect(
      projectValue is GraphTaskProgress
          ? projectValue.graphPaintProgress
          : (projectValue as Semantics).properties.value,
      projectValue is GraphTaskProgress ? .5 : '50%',
    );
    expect(goalProgress, findsNothing);
    expect(goalScale, findsNothing);
    expect(deadline, findsOneWidget);

    await tester.tap(find.byTooltip('Настройки отображения'));
    await tester.pumpAndSettle();
    for (final title in [
      'Прогресс задач в проектах',
      'Прогресс задач в целях',
    ]) {
      final toggle = find.widgetWithText(SwitchListTile, title);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
    await tester.pumpAndSettle();

    expect(projectProgress, findsNothing);
    expect(projectScale, findsNothing);
    expect(goalProgress, findsOneWidget);
    expect(goalScale, findsOneWidget);
    final goalValue = tester.widget(goalScale);
    expect(
      goalValue is GraphTaskProgress
          ? goalValue.graphPaintProgress
          : (goalValue as Semantics).properties.value,
      goalValue is GraphTaskProgress ? .5 : '50%',
    );
    expect(deadline, findsOneWidget);
  });

  testWidgets('compact editor saves project, goal and sphere fields', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 580);
    addTearDown(tester.view.reset);
    final sphere = Sphere.create(name: 'Работа');
    final deadline = DateTime(2027, 3, 15);
    final goal = Goal.create(
      name: 'Запуск',
      sphereId: sphere.id,
      dueDate: deadline,
    );
    final project = Project.create(
      name: 'Пилот',
    ).copyWith(dueDate: Wrapped(deadline));
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await app.spheresRepository.addSphere(sphere);
      await app.goalsRepository.addGoal(goal);
      await app.projectsRepository.addProject(project);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Рабочая доска');
      final editor = await pulse.openCanvas(canvas);
      await editor.addCanvasEntity(sphere.id, const Offset(900, 1000));
      await editor.addCanvasEntity(goal.id, const Offset(1200, 1000));
      await editor.addCanvasEntity(project.id, const Offset(1500, 1000));
      return (app, editor);
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.25)),
          child: child!,
        ),
        home: LifeGraphScreen(viewModel: editor),
      ),
    );
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    Future<void> open(String id, String title) async {
      camera.revealNode(id);
      await tester.pumpAndSettle();
      await tester.longPressAt(camera.screenBoundsOfNode(id)!.center);
      await tester.pumpAndSettle();
      expect(canvasText(title), findsOneWidget);
      expect(canvasText('Сохранить').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    Future<void> save() async {
      await tester.runAsync(() => tester.tap(canvasText('Сохранить')));
      await _until(tester, find.byTooltip('Закрыть редактор'), exists: false);
      await tester.pumpAndSettle();
    }

    await open(project.id, 'Редактировать проект');
    expect(find.byTooltip('Рука').hitTestable(), findsOneWidget);
    final zoom = find.byTooltip('Увеличить масштаб');
    expect(zoom.hitTestable(), findsOneWidget);
    final scale = camera.scale.value;
    await tester.tap(zoom);
    await tester.pumpAndSettle();
    expect(camera.scale.value, greaterThan(scale));
    expect(canvasText('Редактировать проект'), findsOneWidget);
    final archived = find.byType(DropdownButtonFormField<bool>);
    await tester.ensureVisible(archived);
    await tester.tap(archived);
    await tester.pumpAndSettle();
    await tester.tap(canvasText('В архиве').last);
    await tester.pumpAndSettle();
    await save();

    await open(goal.id, 'Редактировать цель');
    final clear = find.byTooltip('Очистить дату · Дедлайн');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await save();

    await open(sphere.id, 'Редактировать сферу');
    final hex = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Цвет HEX',
    );
    await tester.ensureVisible(hex);
    await tester.enterText(hex, '#96C2AB');
    await save();

    await tester.runAsync(() async {
      final stored = (await app.projectsRepository.getProjectById(project.id))!;
      expect(stored.isArchived, isTrue);
      expect(stored.dueDate, deadline);
      expect((await app.goalsRepository.getGoal(goal.id))!.dueDate, isNull);
      expect(
        (await app.spheresRepository.getSphere(sphere.id))!.color,
        '#96C2AB',
      );
    });
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  test(
    'export encodes the full canvas as an image and as structured data',
    () async {
      final doc = <String, Object?>{
        'nodes': [
          {
            'id': 'one',
            'type': 'text',
            'x': -35,
            'y': 5,
            'width': 240,
            'height': 100,
            'text': '<script>Пример</script>',
          },
          {
            'id': 'two',
            'type': 'text',
            'x': 310,
            'y': 95,
            'width': 140,
            'height': 100,
            'text': 'Вторая карточка',
          },
        ],
        'edges': [
          {'id': 'link', 'fromNode': 'one', 'toNode': 'two'},
        ],
      };
      final svg = utf8.decode(
        await encodeCanvasExport(CanvasExportFormat.svg, doc),
      );
      expect(svg, contains('<path'));
      expect(svg, contains('&lt;script&gt;'));
      expect(svg, isNot(contains('<script>')));
      final png = await encodeCanvasExport(CanvasExportFormat.png, doc);
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      for (final format in [
        CanvasExportFormat.json,
        CanvasExportFormat.pulse,
      ]) {
        expect(
          jsonDecode(utf8.decode(await encodeCanvasExport(format, doc))),
          doc,
        );
      }
    },
  );
}
