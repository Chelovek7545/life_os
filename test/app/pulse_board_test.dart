import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_board_layout.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_board.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const first = PulsePlacement('first', x: 0, y: 0, w: 6, h: 4);
  const second = PulsePlacement('second', x: 6, y: 0, w: 6, h: 4);
  const grid = PulseGrid(PulseBoardSize.wide, [first, second]);

  test('partial overlap is blocked and full overlap swaps the tiles', () {
    expect(grid.move(first, 5, 0).placements, isNull);
    final swapped = grid.move(first, 6, 0);
    expect(swapped.swapWith, 'second');
    expect(swapped.placements!.map((item) => item.cells.x), [6, 0]);
    expect(grid.move(first, 0, 5).placements!.first.cells.y, 5);
  });

  test(
    'a shared edge changes both sizes without moving their outside edges',
    () {
      final resized = grid.resize(first, PulseEdge.right, 10, neighbor: second);
      expect(resized.placements!.first.cells, (x: 0, y: 0, w: 8, h: 4));
      expect(resized.placements!.last.cells, (x: 8, y: 0, w: 4, h: 4));
      expect(grid.resize(first, PulseEdge.right, 1).placements, isNull);
      expect(
        grid.resize(first, PulseEdge.bottom, 4).placements!.first.cells.h,
        8,
      );
      expect(
        PulseGrid.decode(PulseBoardSize.wide, [
          first.toJson(),
          ['overlap', 2, 0, 4, 4],
        ]),
        isNull,
      );
    },
  );

  testWidgets(
    'resize, save a named layout, restore it, and add from the library',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = PulseBoardLayoutStore();
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final widgets = [
        for (final (id, label) in [
          (PulseWidgetId.annual, 'Annual'),
          (PulseWidgetId.statistics, 'Stats'),
          (PulseWidgetId.canvases, 'Boards'),
          (PulseWidgetId.spheres, 'Spheres'),
          (PulseWidgetId.habits, 'Habits'),
          (PulseWidgetId.today, 'Today'),
          (PulseWidgetId.focus, 'Focus'),
          (PulseWidgetId.goals, 'Goals'),
        ])
          PulseBoardWidget(
            id,
            label,
            Icons.widgets,
            (_) => Center(child: Text(label)),
          ),
      ];
      Widget app() => MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PulseBoard(widgets: widgets, layoutStore: store),
        ),
      );
      final canvases = find.byKey(const ValueKey('pulse.board.tile.canvases'));
      final statistics = find.byKey(
        const ValueKey('pulse.board.tile.statistics'),
      );
      final habits = find.byKey(
        const ValueKey('pulse.board.tile.habits.today'),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final canvasSurface = tester.widget<Container>(
        find.byKey(const ValueKey('pulse.board.surface.canvases')),
      );
      final frame = canvasSurface.foregroundDecoration! as BoxDecoration;
      expect(frame.border, isA<Border>());
      expect(frame.borderRadius, BorderRadius.circular(14));
      expect(find.byTooltip('Библиотека виджетов'), findsNothing);
      final controls = find.byKey(
        const ValueKey('pulse.board.layout-controls'),
      );
      expect(
        find.descendant(of: controls, matching: find.text('Изменить')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: controls, matching: find.byTooltip('Макеты Pulse')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: controls, matching: find.byType(VerticalDivider)),
        findsOneWidget,
      );
      final before = tester.getSize(habits).height;
      final statsBefore = tester.getSize(statistics).height;

      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      final today = find.byKey(const ValueKey('pulse.board.tile.today'));
      final focus = find.byKey(const ValueKey('pulse.board.tile.focus-now'));
      final leftStart = tester.getTopLeft(today).dx;
      final rightStart = tester.getTopLeft(focus).dx;
      final cell = (rightStart - leftStart) / 4;
      final move = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('pulse.board.move.today'))),
        kind: PointerDeviceKind.mouse,
      );
      await move.moveBy(Offset(3 * cell, 0));
      await tester.pump();
      expect(find.text('Пересечение запрещено'), findsOneWidget);
      await move.moveBy(Offset(cell, 0));
      await tester.pump();
      expect(find.text('Обмен местами'), findsOneWidget);
      await move.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(today).dx, rightStart);
      expect(tester.getTopLeft(focus).dx, leftStart);

      final edge = find.byKey(
        const ValueKey('pulse.board.shared.statistics.habits.today'),
      );
      await tester.drag(edge, const Offset(0, -58));
      await tester.pumpAndSettle();
      final enlarged = tester.getSize(habits).height;
      expect(enlarged, greaterThan(before));
      expect(tester.getSize(statistics).height, lessThan(statsBefore));
      final reduced = tester.getSize(statistics).height;

      await tester.tap(find.byTooltip('Макеты Pulse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить макет как…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Мой обзор');
      await tester.pump();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(tester.getSize(habits).height, enlarged);
      await tester.tap(find.byTooltip('Макеты Pulse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Дела на день'));
      await tester.pumpAndSettle();
      expect(tester.getSize(statistics).height, isNot(reduced));
      await tester.tap(find.byTooltip('Макеты Pulse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Мой обзор'));
      await tester.pumpAndSettle();
      expect(tester.getSize(habits).height, enlarged);

      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: canvases,
          matching: find.byTooltip('Убрать виджет с доски'),
        ),
      );
      await tester.pumpAndSettle();
      expect(canvases, findsNothing);
      await tester.tap(find.byTooltip('Библиотека виджетов'));
      await tester.pumpAndSettle();
      expect(find.byType(PulseWidgetLibrary), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(statistics, findsOneWidget);
      final dialogContent = find.byWidget(
        tester.widget<Dialog>(find.byType(Dialog)).child!,
      );
      expect(tester.getSize(dialogContent).width, lessThanOrEqualTo(560));
      expect(tester.getSize(dialogContent).height, lessThanOrEqualTo(600));
      tester.view.physicalSize = const Size(360, 700);
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.getRect(dialogContent).left, greaterThan(0));
      expect(tester.getRect(dialogContent).right, lessThan(360));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.byType(PulseWidgetLibrary), findsNothing);
      tester.view.physicalSize = const Size(1280, 860);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.pumpAndSettle();
      expect(canvases, findsNothing);
      await tester.tap(find.byTooltip('Библиотека виджетов'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PulseWidgetLibrary), findsNothing);
      await tester.tap(find.byTooltip('Библиотека виджетов'));
      await tester.pumpAndSettle();
      final available = find.widgetWithText(ListTile, 'Boards');
      await tester.tap(
        find.descendant(
          of: available,
          matching: find.byTooltip('Добавить виджет'),
        ),
      );
      await tester.pumpAndSettle();
      expect(canvases, findsOneWidget);
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Библиотека виджетов'), findsNothing);
      await store.runExclusive(
        () => store.write(
          PulseBoardLayouts(PulseBoardLayout.overview, {
            'Макет с телефона': PulseBoardLayout.daily,
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(statistics).height, statsBefore);
      expect(tester.getSize(habits).height, before);
      await tester.tap(find.byTooltip('Макеты Pulse'));
      await tester.pumpAndSettle();
      expect(find.text('Макет с телефона'), findsOneWidget);
      expect(find.text('Мой обзор'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
