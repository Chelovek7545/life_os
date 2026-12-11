import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_editor_panels.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_filters_menu.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasFilterGroup;

final panel = find.byKey(const ValueKey('canvas-filters-panel'));
final button = find.byKey(const ValueKey('canvas-filters-button'));
Finder chip(String group, String value) =>
    find.byKey(ValueKey('canvas-filter-$group-$value'));

Widget filtersApp({
  required ValueNotifier<CanvasFilters> filters,
  required MenuController controller,
  VoidCallback? onPan,
  double textScale = 1,
  bool manyOptions = false,
}) => MaterialApp(
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: ThemeData.dark(),
  scrollBehavior: const AppScrollBehavior(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (_) => onPan?.call(),
          ),
        ),
        Positioned(
          top: 16,
          right: 100,
          child: ValueListenableBuilder<CanvasFilters>(
            valueListenable: filters,
            builder: (_, value, _) => CanvasFiltersMenu(
              controller: controller,
              value: value,
              availableKinds: const {'goal', 'project', 'task', 'note'},
              availableProjects: {
                'p1': 'Pulse',
                'p2': 'Личное',
                if (manyOptions)
                  for (var i = 0; i < 12; i++)
                    'long-$i': 'Очень длинное название проекта номер $i',
              },
              availableTags: {
                'dev',
                'ideas',
                if (manyOptions) 'длинный_тег_' * 12,
              },
              onChanged: (value) => filters.value = value,
              groups: [
                if (manyOptions)
                  CanvasFilterGroup(
                    id: 'large-group',
                    name: 'Очень длинное название фильтрационной группы ' * 4,
                    nodeIds: {'task'},
                    noteIds: {'attachment'},
                  ),
              ],
              onOpen: () {},
            ),
          ),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('filters apply immediately, combine, reopen and reset in place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 780);
    addTearDown(tester.view.reset);
    final filters = ValueNotifier(const CanvasFilters());
    addTearDown(filters.dispose);
    final controller = MenuController();
    var pans = 0;
    await tester.pumpWidget(
      filtersApp(filters: filters, controller: controller, onPan: () => pans++),
    );
    await tester.pumpAndSettle();
    final barriers = find.byType(ModalBarrier).evaluate().length;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel).right, 988);
    expect(
      tester.getRect(panel).top,
      closeTo(tester.getRect(button).bottom + 8, .01),
    );
    expect(find.text('Применить'), findsNothing);
    expect(find.byType(ModalBarrier), findsNWidgets(barriers));
    expect(find.byType(BackdropFilter), findsOneWidget);

    final original = filters.value;
    for (final (group, id) in [
      ('kinds', 'task'),
      ('statuses', 'done'),
      ('projects', 'p1'),
      ('tags', 'dev'),
      ('tags', 'ideas'),
    ]) {
      await tester.ensureVisible(chip(group, id));
      await tester.pumpAndSettle();
      await tester.tap(chip(group, id));
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(chip(group, id)).selected, isTrue);
      expect(panel, findsOneWidget);
    }
    expect(original.active, isFalse);
    expect(filters.value.kinds, {'task'});
    expect(filters.value.statuses, {'done'});
    expect(filters.value.projects, {'p1'});
    expect(filters.value.tags, {'dev', 'ideas'});
    await tester.tap(chip('tags', 'ideas'));
    await tester.pumpAndSettle();
    expect(filters.value.tags, {'dev'});
    expect(filters.value.statuses, {'done'});

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(tester.widget<graph.ControlButton>(button).active, isTrue);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilterChip>(chip('statuses', 'done')).selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('canvas-filters-reset')));
    await tester.pumpAndSettle();
    expect(filters.value.active, isFalse);
    expect(panel, findsOneWidget);
    expect(
      tester.widget<FilterChip>(chip('statuses', 'done')).selected,
      isFalse,
    );

    await tester.dragFrom(
      const Offset(32, 500),
      const Offset(80, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(pans, greaterThan(0));
    expect(panel, findsNothing);
    expect(tester.widget<graph.ControlButton>(button).active, isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final (size, textScale) in [
    (const Size(390, 640), 1.0),
    (const Size(640, 320), 1.0),
    (const Size(390, 640), 2.0),
  ]) {
    testWidgets('long filters fit $size with text scale $textScale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final filters = ValueNotifier(const CanvasFilters());
      addTearDown(filters.dispose);
      await tester.pumpWidget(
        filtersApp(
          filters: filters,
          controller: MenuController(),
          textScale: textScale,
          manyOptions: true,
        ),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(panel);
      expect(bounds.right, closeTo(size.width - 12, .01));
      expect(bounds.left, greaterThanOrEqualTo(12));
      expect(bounds.bottom, lessThanOrEqualTo(size.height - 12));
      await tester.ensureVisible(chip('tags', 'dev'));
      await tester.pumpAndSettle();
      await tester.tap(chip('tags', 'dev'));
      await tester.pumpAndSettle();
      expect(filters.value.tags, {'dev'});
      expect(panel, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
