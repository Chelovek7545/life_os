import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/app_color_picker.dart';
import 'package:life_os/features/settings/accent_color_settings.dart';
import 'package:life_os/features/settings/accent_color_store.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget app({double scale = 1}) => ValueListenableBuilder<Color>(
  valueListenable: SettingsService.accentColor,
  child: const Scaffold(
    body: SingleChildScrollView(child: AccentColorSettings()),
  ),
  builder: (context, color, child) => MaterialApp(
    theme: AppTheme.dark(palette: AppPaletteGenerator.dark(color)),
    locale: const Locale('ru'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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
  tearDown(SettingsService.resetAccentColor);

  testWidgets('light preview and action fills keep the selected vivid color', (
    tester,
  ) async {
    await tester.pumpWidget(
      ValueListenableBuilder<Color>(
        valueListenable: SettingsService.accentColor,
        child: const Scaffold(
          body: SingleChildScrollView(child: AccentColorSettings()),
        ),
        builder: (_, color, child) => MaterialApp(
          theme: AppTheme.light(palette: AppPaletteGenerator.light(color)),
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      ),
    );
    for (final (seed, key) in [
      (AccentColorStore.defaultColor, null),
      (const Color(0xFF3B82F6), 'accent-preset-#3B82F6'),
      (const Color(0xFF8B5CF6), 'accent-preset-#8B5CF6'),
    ]) {
      if (key != null) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      final preview = find.text('Предпросмотр');
      await tester.ensureVisible(preview);
      await tester.pumpAndSettle();
      final box = tester.widget<DecoratedBox>(
        find.ancestor(of: preview, matching: find.byType(DecoratedBox)).first,
      );
      final palette = Theme.of(
        tester.element(preview),
      ).extension<AppPalette>()!;
      expect((box.decoration as BoxDecoration).color, seed);
      expect(tester.widget<Text>(preview).style!.color, palette.onAccentFill);
      expect(palette.primaryContainer, isNot(seed));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'preset, custom HEX, validation and reset update the app immediately',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.tap(find.byKey(const ValueKey('accent-preset-#3B82F6')));
      await tester.pumpAndSettle();
      expect(SettingsService.accentColor.value, const Color(0xFF3B82F6));
      await tester.tap(find.text('Свой цвет'));
      await tester.pumpAndSettle();
      final hex = find.descendant(
        of: find.byType(AppColorPicker),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(hex, '#123');
      await tester.pumpAndSettle();
      expect(find.text('Неверный HEX'), findsOneWidget);
      expect(SettingsService.accentColor.value, const Color(0xFF3B82F6));
      await tester.enterText(hex, '#F43F5E');
      await tester.pumpAndSettle();
      expect(SettingsService.accentColor.value, const Color(0xFFF43F5E));
      final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
      expect(
        theme.colorScheme.primaryContainer,
        AppPaletteGenerator.dark(const Color(0xFFF43F5E)).primaryContainer,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('accent-reset')));
      await tester.tap(find.byKey(const ValueKey('accent-reset')));
      await tester.pumpAndSettle();
      expect(SettingsService.accentColor.value, AccentColorStore.defaultColor);
      expect(
        (await tester.runAsync(
          SharedPreferences.getInstance,
        ))!.get(AccentColorStore.preferenceKey),
        isNull,
      );
    },
  );

  testWidgets('narrow layout and large text keep the picker usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(scale: 2));
    await tester.ensureVisible(find.text('Свой цвет'));
    await tester.tap(find.text('Свой цвет'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
