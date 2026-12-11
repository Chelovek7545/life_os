import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' show GraphSelection;
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_context_menu.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_filter_group_membership.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasFilterGroup;

void main() {
  final groups = [
    CanvasFilterGroup(
      id: 'a',
      name: 'Исследование',
      nodeIds: {'task'},
      noteIds: {},
    ),
    CanvasFilterGroup(
      id: 'b',
      name: 'Справочники',
      nodeIds: {'task'},
      noteIds: {'note'},
    ),
    CanvasFilterGroup(
      id: 'c',
      name: 'Чужая группа',
      nodeIds: {'other'},
      noteIds: {},
    ),
  ];
  late BuildContext context;
  Future<String?> showMore(GraphSelection selection) =>
      showCanvasContextMenu<String>(
        context,
        const Offset(450, 250) & Size.zero,
        title: 'Другие действия',
        details: CanvasFilterGroupMembership(
          groups: groups,
          selection: selection,
        ),
        actions: [
          const CanvasContextOption('edit', 'Изменить', Icons.edit_outlined),
        ],
      );
  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1000, 780),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (current) {
            context = current;
            return const Scaffold();
          },
        ),
      ),
    );
  }

  testWidgets('node toolbar stays compact and groups appear in the more menu', (
    tester,
  ) async {
    await mount(tester);
    final chosen = showCanvasNodeActions(
      context,
      const Rect.fromLTWH(420, 400, 160, 80),
      canEdit: true,
      canLink: true,
      canBuildBranch: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('Исследование'), findsNothing);
    expect(find.text('Справочники'), findsNothing);
    expect(
      find.byKey(const ValueKey('canvas-context-filter-groups')),
      findsNothing,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('canvas-node-actions'))).height,
      63,
    );
    expect(find.text('Чужая группа'), findsNothing);
    expect(find.text('1/1'), findsNothing);
    await tester.tap(find.byTooltip('Другие действия'));
    await tester.pumpAndSettle();
    expect((await chosen)!.action, CanvasNodeAction.more);
    final more = showMore(GraphSelection(nodeIds: ['task']));
    await tester.pumpAndSettle();
    expect(find.text('Исследование'), findsOneWidget);
    expect(find.text('Справочники'), findsOneWidget);
    expect(find.text('Чужая группа'), findsNothing);
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    expect(await more, 'edit');
    expect(tester.takeException(), isNull);
  });

  testWidgets('more menu reports membership counts and an empty selection', (
    tester,
  ) async {
    await mount(tester);
    final chosen = showMore(
      GraphSelection(nodeIds: ['task', 'ungrouped'], noteIds: ['note']),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('Чужая группа'), findsNothing);
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    expect(await chosen, 'edit');
    final empty = showMore(GraphSelection(noteIds: ['ungrouped']));
    await tester.pumpAndSettle();
    expect(find.text('Не входит в группы'), findsOneWidget);
    expect(find.text('Исследование'), findsNothing);
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    await empty;
    final infoOnly = showCanvasContextMenu<String>(
      context,
      const Offset(450, 250) & Size.zero,
      title: 'Другие действия',
      actions: [],
      details: CanvasFilterGroupMembership(
        groups: groups,
        selection: GraphSelection(nodeIds: ['task']),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Исследование'), findsOneWidget);
    expect(find.text('Справочники'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(await infoOnly, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(390, 320), 1.0),
    (const Size(390, 640), 2.0),
  ]) {
    testWidgets('long memberships fit $size with text scale $scale', (
      tester,
    ) async {
      await mount(tester, size: size, scale: scale);
      final many = [
        for (var i = 0; i < 12; i++)
          CanvasFilterGroup(
            id: '$i',
            name: 'Длинное название фильтрационной группы номер $i',
            nodeIds: {'task'},
            noteIds: {},
          ),
      ];
      final details = CanvasFilterGroupMembership(
        groups: many,
        selection: GraphSelection(nodeIds: ['task']),
        onRemoveFromGroup: (_) {},
      );
      final chosen = showCanvasNodeActions(
        context,
        Rect.fromLTWH(100, size.height / 2, 150, 70),
        canEdit: true,
        canLink: true,
        canBuildBranch: true,
      );
      await tester.pumpAndSettle();
      final bounds = tester.getRect(
        find.byKey(const ValueKey('canvas-node-actions')),
      );
      expect(bounds.top, greaterThanOrEqualTo(8));
      expect(bounds.bottom, lessThanOrEqualTo(size.height - 8));
      expect(
        find.byKey(const ValueKey('canvas-context-filter-groups')),
        findsNothing,
      );
      expect(find.byTooltip('Другие действия').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Другие действия'));
      await tester.pumpAndSettle();
      await chosen;
      final list = showCanvasContextMenu<String>(
        context,
        Offset(150, size.height / 2) & Size.zero,
        title: 'Карточка',
        details: details,
        actions: [
          const CanvasContextOption('edit', 'Изменить', Icons.edit_outlined),
        ],
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('canvas-context-filter-group-11')),
      );
      await tester.pumpAndSettle();
      expect(
        find
            .byKey(const ValueKey('canvas-context-filter-group-remove-11'))
            .hitTestable(),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Изменить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      expect(await list, 'edit');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('cross targets the named group directly', (tester) async {
    await mount(tester);
    String? removed;
    final chosen = showCanvasContextMenu<String>(
      context,
      const Offset(450, 250) & Size.zero,
      title: 'Другие действия',
      actions: [],
      details: CanvasFilterGroupMembership(
        groups: groups,
        selection: GraphSelection(nodeIds: ['task']),
        onRemoveFromGroup: (id) {
          removed = id;
          Navigator.of(context).pop('removed');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Убрать из группы «Справочники»'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('canvas-context-filter-group-remove-b')),
    );
    await tester.pumpAndSettle();
    expect(removed, 'b');
    expect(await chosen, 'removed');
    expect(tester.takeException(), isNull);
  });
}
