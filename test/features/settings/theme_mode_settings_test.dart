import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/glassPopUpMenuButton.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/settings/theme_mode_store.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Locale locale, double scale) => ValueListenableBuilder<ThemeMode>(
  valueListenable: SettingsService.themeMode,
  child: const SettingsScreen(),
  builder: (_, mode, child) => MaterialApp(
    themeMode: mode,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: child,
  ),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });
  tearDown(() => SettingsService.themeModeStore.reset());

  for (final (locale, width, scale) in [
    (const Locale('ru'), 360.0, 2.0),
    (const Locale('en'), 1000.0, 1.0),
  ]) {
    testWidgets(
      'theme choices, cancel and OS changes at ${locale.languageCode} / $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.pumpWidget(_app(locale, scale));
        await tester.pumpAndSettle();
        final selector = find.byKey(const ValueKey('settings-theme-mode'));
        Future<void> open() async {
          await tester.scrollUntilVisible(
            selector,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(selector);
          await tester.pumpAndSettle();
        }

        Brightness effective() =>
            Theme.of(tester.element(find.byType(SettingsScreen))).brightness;
        void expectSelection(ThemeMode selected) {
          for (final mode in ThemeMode.values) {
            final item = tester.widget<PopupMenuItem<PopUpMenuAction>>(
              find.byKey(ValueKey('theme-mode-${mode.name}')),
            );
            expect(item.value!.selected, mode == selected);
          }
        }

        expect(effective(), Brightness.dark);
        await open();
        expect(find.byType(SimpleDialog), findsNothing);
        final field = find.byKey(const ValueKey('theme-mode-dropdown'));
        final menu = find
            .ancestor(
              of: find.byKey(const ValueKey('theme-mode-system')),
              matching: find.byType(Material),
            )
            .first;
        expect(
          tester.getRect(menu).left,
          closeTo(tester.getRect(field).left, 1),
        );
        expect(
          tester.getRect(menu).width,
          closeTo(tester.getRect(field).width, 1),
        );
        expect(tester.getRect(menu).right, lessThanOrEqualTo(width - 8));
        expectSelection(ThemeMode.dark);
        for (final mode in ThemeMode.values) {
          expect(
            find.byKey(ValueKey('theme-mode-${mode.name}')),
            findsOneWidget,
          );
        }
        await tester.tap(find.byKey(const ValueKey('theme-mode-system')));
        await tester.pumpAndSettle();
        expect(SettingsService.themeMode.value, ThemeMode.system);
        expect(effective(), Brightness.light);
        final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
        expect(prefs.getString(ThemeModeStore.preferenceKey), 'system');
        expect(find.byType(SimpleDialog), findsNothing);
        expect(
          find.descendant(
            of: field,
            matching: find.text(
              locale.languageCode == 'ru' ? 'Системная' : 'System',
            ),
          ),
          findsOneWidget,
        );
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expect(effective(), Brightness.dark);
        await open();
        expectSelection(ThemeMode.system);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(SettingsService.themeMode.value, ThemeMode.system);
        expect(prefs.getString(ThemeModeStore.preferenceKey), 'system');
        expect(find.byKey(const ValueKey('theme-mode-system')), findsNothing);
        await open();
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('theme-mode-system')), findsNothing);
        expect(SettingsService.themeMode.value, ThemeMode.system);
        await open();
        await tester.tapAt(tester.getTopLeft(selector) + const Offset(12, 12));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('theme-mode-system')), findsNothing);
        await open();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('theme-mode-system')), findsNothing);
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(SettingsService.themeMode.value, ThemeMode.system);
        tester.widget<ListTile>(selector).focusNode!.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expectSelection(ThemeMode.system);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        for (final (mode, opposite) in [
          (ThemeMode.light, Brightness.dark),
          (ThemeMode.dark, Brightness.light),
        ]) {
          await open();
          await tester.tap(find.byKey(ValueKey('theme-mode-${mode.name}')));
          await tester.pumpAndSettle();
          tester.platformDispatcher.platformBrightnessTestValue = opposite;
          await tester.pumpAndSettle();
          expect(SettingsService.themeMode.value, mode);
          expect(
            effective(),
            mode == ThemeMode.light ? Brightness.light : Brightness.dark,
          );
        }
        expect(prefs.get(ThemeModeStore.preferenceKey), isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
