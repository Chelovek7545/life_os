import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:plugin_ui/plugin_ui.dart';

import '../support/test_app.dart';

UiModuleSpec _screens() => UiModuleSpec(
  id: 'test.navigation-animation',
  screens: [
    for (var i = 0; i < 16; i++)
      PluginScreenContribution(
        id: 'nav$i',
        label: 'PAGE$i',
        icon: Icons.extension,
        order: -100 + i,
        builder: (_, _) => const SizedBox(),
      ),
  ],
);

void main() {
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'rail indicator slides, retargets and scrolls in ${mode.name}',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        addTearDown(SettingsService.themeModeStore.reset);
        final app = (await tester.runAsync(
          () => createTestApp(enableObsidian: false, uiModules: [_screens()]),
        ))!;
        await SettingsService.setThemeMode(mode);
        app.navigation.open('nav0');
        await tester.pumpWidget(MyApp(diContainer: app));
        await tester.pumpAndSettle();
        final indicator = find.byKey(
          const ValueKey('navigation-rail-indicator'),
        );
        Finder tab(int i) => find.byKey(ValueKey('navigation-rail:nav$i'));
        final initial = tester.getRect(indicator);
        expect(initial, tester.getRect(tab(0)));
        final target = tester.getRect(tab(3));
        await tester.tap(tab(3));
        await tester.pump();
        expect(app.navigation.selectedId, 'nav3');
        expect(tester.getRect(indicator), initial);
        await tester.pump(const Duration(milliseconds: 90));
        final middle = tester.getRect(indicator);
        expect(middle.top, greaterThan(initial.top));
        expect(middle.top, lessThan(target.top));
        expect(middle.size, initial.size);
        await tester.tap(tab(0));
        await tester.pump();
        expect(tester.getRect(indicator).top, closeTo(middle.top, .01));
        await tester.pump(const Duration(milliseconds: 150));
        final reversing = tester.getRect(indicator);
        expect(reversing.top, greaterThan(initial.top));
        expect(reversing.top, lessThan(middle.top));
        await tester.pumpAndSettle();
        expect(tester.getRect(indicator), initial);

        await tester.tap(tab(5));
        await tester.pumpAndSettle();
        final selected = tester.getRect(indicator);
        final scroll = find.ancestor(
          of: tab(5),
          matching: find.byType(SingleChildScrollView),
        );
        final scrollable = find.descendant(
          of: scroll,
          matching: find.byType(Scrollable),
        );
        tester.state<ScrollableState>(scrollable).position.jumpTo(180);
        await tester.pump();
        expect(tester.getRect(indicator).top, closeTo(selected.top - 180, .01));
        expect(tester.getRect(indicator), tester.getRect(tab(5)));
        await tester.ensureVisible(tab(14));
        await tester.pumpAndSettle();
        await tester.tap(tab(14));
        await tester.pumpAndSettle();
        expect(app.navigation.selectedId, 'nav14');
        expect(tester.getRect(indicator), tester.getRect(tab(14)));
        expect(tester.takeException(), isNull);
        await disposeTestApp(tester, app);
      },
    );
  }

  testWidgets('bottom indicator continues to slide between destinations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false, uiModules: [_screens()]),
    ))!;
    app.navigation.open('nav0');
    await tester.pumpWidget(MyApp(diContainer: app));
    await tester.pumpAndSettle();
    final indicator = find.byKey(const ValueKey('navigation-bar-indicator'));
    final initial = tester.getRect(indicator);
    final tab = find.byKey(const ValueKey('navigation-bar:nav2'));
    final target = tester.getRect(tab);
    await tester.tap(tab);
    await tester.pump();
    expect(tester.getRect(indicator), initial);
    await tester.pump(const Duration(milliseconds: 150));
    final middle = tester.getRect(indicator);
    expect(middle.left, greaterThan(initial.left));
    expect(middle.center.dx, lessThan(target.center.dx));
    expect(middle.width, closeTo(initial.width, .001));
    expect(middle.height, closeTo(initial.height, .001));
    await tester.pumpAndSettle();
    expect(tester.getCenter(indicator).dx, closeTo(target.center.dx, .01));
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });
}
