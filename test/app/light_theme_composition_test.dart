import 'dart:async';

import 'package:flutter/material.dart';
import 'package:life_os/core/ui/glassPopUpMenuButton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/features/settings/accent_color_store.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/settings/theme_mode_store.dart';
import 'package:life_os/main_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  tearDown(() async {
    await SettingsService.themeModeStore.reset();
    await SettingsService.resetAccentColor();
  });

  testWidgets(
    'saved light theme and accent are restored independently of OS brightness',
    (tester) async {
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.runAsync(() async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(ThemeModeStore.preferenceKey, 'light');
        await prefs.setInt(AccentColorStore.preferenceKey, 0xFF3B82F6);
        await SettingsService.init();
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump(const Duration(milliseconds: 500));
      final theme = Theme.of(tester.element(find.byType(MainScreen)));
      expect(theme.brightness, Brightness.light);
      expect(theme.extension<AppPalette>()!.surface, AppPalette.light.surface);
      expect(
        theme.primaryColor,
        AppPaletteGenerator.light(const Color(0xFF3B82F6)).primary,
      );
      expect(SettingsService.accentColor.value, const Color(0xFF3B82F6));
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );

  testWidgets(
    'theme selector updates open routes and preserves the underlying draft',
    (tester) async {
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      await tester.runAsync(SettingsService.init);
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump(const Duration(milliseconds: 500));
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(actions: const [SettingsButton()]),
              body: TextField(
                key: const ValueKey('theme-draft'),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('theme-draft')),
        'Unsaved draft',
      );
      controller.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      await tester.tap(find.byType(SettingsButton));
      await tester.pumpAndSettle();
      final selector = find.byKey(const ValueKey('settings-theme-mode'));
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      expect(SettingsService.themeMode.value, ThemeMode.dark);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-mode-light')));
      await tester.pumpAndSettle();
      expect(SettingsService.themeMode.value, ThemeMode.light);
      expect(
        Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
        Brightness.light,
      );
      expect(find.byType(SimpleDialog), findsNothing);
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      expect(prefs.getString(ThemeModeStore.preferenceKey), 'light');
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
        tester.state<NavigatorState>(find.byType(Navigator).first),
        same(navigator),
      );
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editor),
      );
      expect(controller.text, 'Unsaved draft');
      expect(controller.selection.baseOffset, 3);
      await SettingsService.setAccentColor(const Color(0xFFF43F5E));
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('theme-draft'))),
        ).primaryColor,
        AppPaletteGenerator.light(const Color(0xFFF43F5E)).primary,
      );
      await SettingsService.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(controller.text, 'Unsaved draft');
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editor),
      );
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('theme-draft'))),
        ).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );

  testWidgets(
    'saved system mode follows OS changes on open routes without losing drafts',
    (tester) async {
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      const accent = Color(0xFF3B82F6);
      await tester.runAsync(() async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(ThemeModeStore.preferenceKey, 'system');
        await prefs.setInt(AccentColorStore.preferenceKey, accent.toARGB32());
        await SettingsService.init();
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        Theme.of(tester.element(find.byType(MainScreen))).brightness,
        Brightness.light,
      );
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(actions: const [SettingsButton()]),
              body: TextField(
                key: const ValueKey('system-draft'),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('system-draft')),
        'Unsaved system draft',
      );
      controller.selection = const TextSelection.collapsed(offset: 5);
      await tester.pump();
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      await tester.tap(find.byType(SettingsButton));
      await tester.pumpAndSettle();
      final selector = find.byKey(const ValueKey('settings-theme-mode'));
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();
      for (final brightness in [Brightness.dark, Brightness.light]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        final theme = Theme.of(
          tester.element(find.byKey(const ValueKey('theme-mode-system'))),
        );
        expect(theme.brightness, brightness);
        expect(
          theme.primaryColor,
          (brightness == Brightness.dark
                  ? AppPaletteGenerator.dark(accent)
                  : AppPaletteGenerator.light(accent))
              .primary,
        );
        expect(SettingsService.themeMode.value, ThemeMode.system);
        expect(
          tester
              .widget<PopupMenuItem<PopUpMenuAction>>(
                find.byKey(const ValueKey('theme-mode-system')),
              )
              .value!
              .selected,
          isTrue,
        );
        expect(find.byType(SimpleDialog), findsNothing);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-mode-system')), findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
        tester.state<NavigatorState>(find.byType(Navigator).first),
        same(navigator),
      );
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(editor),
      );
      expect(controller.text, 'Unsaved system draft');
      expect(controller.selection.baseOffset, 5);
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      expect(prefs.getString(ThemeModeStore.preferenceKey), 'system');
      expect(SettingsService.accentColor.value, accent);
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );
}
