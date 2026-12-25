import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_entity_editor.dart';
import 'package:life_os/features/settings/settings_service.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets(
    'localizes the canvas catalog and keeps an open graph form draft',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('en'));
        await tester.pumpWidget(MyApp(diContainer: app));
        await pumpStorage(tester);
        expect(find.text('Canvases'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('canvas-create')));
        await tester.pumpAndSettle();
        expect(find.text('Blank canvas'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('canvas-name')),
          'Моя доска',
        );
        await tester.pump();
        await tester.tap(find.text('Create canvas'));
        await pumpStorage(tester);
        final screen = find.byType(LifeGraphScreen);
        expect(screen, findsOneWidget);
        final model = tester.widget<LifeGraphScreen>(screen).viewModel;

        await tester.tap(find.byTooltip('Add card'));
        await tester.pumpAndSettle();
        expect(find.text('Create task'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await tester.tapAt(
          tester.getCenter(screen),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Create task'));
        await tester.pumpAndSettle();
        final form = find.descendant(
          of: find.byType(CanvasEntityEditorPanel),
          matching: find.byType(TextField),
        );
        final name = form.first;
        expect(find.text('Add task'), findsOneWidget);
        expect(tester.widget<TextField>(name).decoration!.labelText, 'Name');
        await tester.enterText(name, 'Мой черновик');

        await SettingsService.setLocale(const Locale('ru'));
        await tester.pumpAndSettle();
        expect(tester.widget<LifeGraphScreen>(screen).viewModel, same(model));
        expect(find.text('Добавить задачу'), findsOneWidget);
        expect(
          tester.widget<TextField>(name).decoration!.labelText,
          'Название',
        );
        expect(tester.widget<TextField>(name).controller!.text, 'Мой черновик');
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        expect(form, findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );
}
