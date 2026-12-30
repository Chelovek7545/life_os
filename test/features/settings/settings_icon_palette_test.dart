import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });
  tearDown(SettingsService.resetAccentColor);

  testWidgets(
    'settings icon and open settings subtitles update with the accent',
    (tester) async {
      await tester.pumpWidget(
        ValueListenableBuilder<Color>(
          valueListenable: SettingsService.accentColor,
          child: const Scaffold(
            body: Align(alignment: Alignment.topLeft, child: SettingsButton()),
          ),
          builder: (context, seed, child) => MaterialApp(
            theme: AppTheme.dark(palette: AppPaletteGenerator.dark(seed)),
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        ),
      );
      final svg = find.descendant(
        of: find.byType(SettingsIcon),
        matching: find.byType(SvgPicture),
      );
      expect(
        tester.widget<SvgPicture>(svg).colorFilter,
        ColorFilter.mode(AppPalette.dark.onSurfaceVariant, BlendMode.srcIn),
      );

      await tester.tap(find.byType(SettingsButton));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('accent-preset-#3B82F6')));
      await tester.pumpAndSettle();

      final palette = AppPaletteGenerator.dark(const Color(0xFF3B82F6));
      final icon = tester.element(find.byIcon(Icons.dark_mode_outlined));
      expect(IconTheme.of(icon).color, palette.onSurfaceVariant);
      final subtitle = tester.element(
        find.descendant(
          of: find.byKey(const ValueKey('settings-theme-mode')),
          matching: find.text('Тёмная'),
        ),
      );
      expect((subtitle.widget as Text).style!.color, palette.onSurfaceVariant);
      expect(palette.onSurfaceVariant, isNot(AppPalette.dark.onSurfaceVariant));

      Navigator.of(subtitle).pop();
      await tester.pumpAndSettle();
      expect(
        tester.widget<SvgPicture>(svg).colorFilter,
        ColorFilter.mode(palette.onSurfaceVariant, BlendMode.srcIn),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('explicit icon tint and inherited opacity are preserved', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: IconTheme(
          data: IconThemeData(color: Colors.blue, opacity: .5, size: 30),
          child: SettingsIcon(color: Colors.green),
        ),
      ),
    );
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(
      svg.colorFilter,
      ColorFilter.mode(Colors.green.withValues(alpha: .5), BlendMode.srcIn),
    );
    expect(svg.width, 30);
  });
}
