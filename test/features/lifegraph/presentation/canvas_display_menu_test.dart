import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_display_menu.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_editor_panels.dart';
import 'package:life_os/l10n/app_localizations.dart';

final panel = find.byKey(const ValueKey('canvas-display-panel'));
final button = find.byKey(const ValueKey('canvas-display-button'));

Widget displayApp({
  required ValueNotifier<CanvasDisplayOptions> options,
  required MenuController controller,
  VoidCallback? onPan,
  double textScale = 1,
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
          right: 24,
          child: ValueListenableBuilder<CanvasDisplayOptions>(
            valueListenable: options,
            builder: (_, value, _) => CanvasDisplayMenu(
              controller: controller,
              value: value,
              onChanged: (value) => options.value = value,
              onOpen: () {},
              canResetSizes: false,
              resetSizes: () async {},
            ),
          ),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('anchored live settings keep their values and allow canvas pan', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 780);
    addTearDown(tester.view.reset);
    final options = ValueNotifier(const CanvasDisplayOptions());
    addTearDown(options.dispose);
    final controller = MenuController();
    var pans = 0;
    await tester.pumpWidget(
      displayApp(options: options, controller: controller, onPan: () => pans++),
    );
    await tester.pumpAndSettle();
    final barriers = find.byType(ModalBarrier).evaluate().length;
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      tester.getRect(panel).top,
      closeTo(tester.getRect(button).bottom + 8, .01),
    );
    expect(tester.getRect(panel).right, 1000 - 12);
    expect(find.byType(ModalBarrier), findsNWidgets(barriers));
    expect(find.text('Применить'), findsNothing);
    expect(find.byType(BackdropFilter), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('canvas-display-grid')));
    await tester.pumpAndSettle();
    expect(options.value.grid, isFalse);
    expect(controller.isOpen, isTrue);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('canvas-display-grid')),
          )
          .value,
      isFalse,
    );
    await tester.drag(
      find.byKey(const ValueKey('canvas-focus-zoom')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(options.value.focusZoom, .5);
    expect(options.value.grid, isFalse);
    expect(find.text('Приближение к ноде · 50%'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Приближение к ноде · 50%'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('canvas-display-reset')));
    await tester.pumpAndSettle();
    expect(options.value.focusZoom, .85);
    expect(options.value.grid, isTrue);
    expect(panel, findsOneWidget);

    await tester.dragFrom(
      const Offset(32, 500),
      const Offset(80, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(pans, greaterThan(0));
    expect(panel, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (size, textScale) in [
    (const Size(390, 640), 1.0),
    (const Size(640, 320), 1.0),
    (const Size(390, 640), 2.0),
  ]) {
    testWidgets('settings fit $size with text scale $textScale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final options = ValueNotifier(const CanvasDisplayOptions());
      addTearDown(options.dispose);
      await tester.pumpWidget(
        displayApp(
          options: options,
          controller: MenuController(),
          textScale: textScale,
        ),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(panel);
      expect(bounds.top, closeTo(tester.getRect(button).bottom + 8, .01));
      expect(bounds.left, greaterThanOrEqualTo(12));
      expect(bounds.right, closeTo(size.width - 12, .01));
      expect(bounds.bottom, lessThanOrEqualTo(size.height - 12));
      final centering = find.byKey(const ValueKey('canvas-display-centering'));
      await tester.ensureVisible(centering);
      await tester.pumpAndSettle();
      await tester.tap(centering);
      await tester.pumpAndSettle();
      expect(options.value.centerEditedTask, isFalse);
      expect(panel, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
