import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_components/graph_components.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/core/ui/app_color_picker.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/l10n/app_localizations.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  test('light palette has readable text and accent roles on every surface', () {
    for (final seed in [
      AppPaletteGenerator.defaultAccent,
      Colors.black,
      Colors.white,
      Colors.yellow,
      Colors.blue,
      Colors.green,
      for (var i = 0; i < 80; i++)
        Color(0xFF000000 | ((i * 197379 + 18251) & 0xFFFFFF)),
    ]) {
      final palette = AppPaletteGenerator.light(seed);
      expect(palette.accentFill, Color(seed.toARGB32() | 0xFF000000));
      expect(
        _contrast(palette.onAccentFill, palette.accentFill),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(palette.accentIcon, palette.surfaceContainerHigh),
        greaterThanOrEqualTo(3 - .000001),
      );
      expect(palette.brightness, Brightness.light);
      for (final surface in [
        palette.surfaceDim,
        palette.surface,
        palette.surfaceBright,
        palette.surfaceContainer,
        palette.surfaceContainerLow,
        palette.surfaceContainerHigh,
      ]) {
        expect(surface.computeLuminance(), greaterThan(.75));
        expect(
          _contrast(palette.onSurface, surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(palette.onSurfaceVariant, surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(palette.primary, surface), greaterThanOrEqualTo(4.5));
        expect(
          _contrast(palette.primaryContainer, surface),
          greaterThanOrEqualTo(4.5 - .000001),
        );
      }
      expect(
        _contrast(palette.onPrimary, palette.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(palette.onPrimaryContainer, palette.primaryContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(palette.onAccentFill, palette.vibrantGradient.colors.last),
        greaterThanOrEqualTo(4.5),
      );
      expect(palette.inputGlass.a, lessThan(1));
      expect(palette.borderGlass.computeLuminance(), lessThan(.1));
    }
  });

  test('Material and graph component palettes receive the light roles', () {
    final palette = AppPaletteGenerator.light(const Color(0xFF3B82F6));
    final theme = AppTheme.light(palette: palette);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.brightness, Brightness.light);
    expect(theme.extension<AppPalette>(), same(palette));
    expect(
      theme.extension<GraphComponentPalette>()!.onSurface,
      palette.onSurface,
    );
    expect(theme.colorScheme.surfaceContainer, palette.surfaceContainer);
    expect(theme.colorScheme.primaryContainer, palette.accentFill);
    expect(theme.colorScheme.onPrimaryContainer, palette.onAccentFill);
    expect(
      theme.colorScheme.surfaceContainerLowest,
      palette.surfaceContainerLowest,
    );
    expect(theme.textTheme.bodyMedium!.color, palette.onBackground);
    expect(
      theme.filledButtonTheme.style!.foregroundColor!.resolve({}),
      palette.onBackground,
    );
    expect(
      theme.outlinedButtonTheme.style!.foregroundColor!.resolve({}),
      palette.onSurface,
    );
    expect(
      theme.checkboxTheme.fillColor!.resolve({WidgetState.selected}),
      palette.accentFill,
    );
    expect(
      theme.checkboxTheme.checkColor!.resolve({WidgetState.selected}),
      palette.onAccentFill,
    );
    expect(theme.popupMenuTheme.color, palette.surfaceContainerHigh);
    expect(
      theme.switchTheme.trackColor!.resolve({WidgetState.selected}),
      palette.accentFill,
    );
    expect(
      theme.switchTheme.thumbColor!.resolve({WidgetState.selected}),
      palette.surfaceContainerLowest,
    );
    expect(theme.sliderTheme.activeTrackColor, palette.accentIcon);
    expect(theme.sliderTheme.thumbColor, palette.accentIcon);
    expect(AppPalette.dark.copyWith().brightness, Brightness.dark);
    expect(AppPalette.dark.lerp(palette, 1).brightness, Brightness.light);
    expect(AppPalette.dark.lerp(palette, 0).brightness, Brightness.dark);
  });

  test(
    'light switches keep a light thumb with visible tracks for every accent',
    () {
      for (final seed in [
        AppPaletteGenerator.defaultAccent,
        const Color(0xFF3B82F6),
        const Color(0xFF8B5CF6),
        const Color(0xFF10B981),
        Colors.white,
        Colors.black,
        Colors.yellow,
        for (var i = 0; i < 80; i++)
          Color(0xFF000000 | ((i * 197379 + 18251) & 0xFFFFFF)),
      ]) {
        final palette = AppPaletteGenerator.light(seed);
        final theme = AppTheme.light(palette: palette).switchTheme;
        final thumb = theme.thumbColor!.resolve({WidgetState.selected})!;
        final track = theme.trackColor!.resolve({WidgetState.selected})!;
        expect(thumb.computeLuminance(), greaterThan(.9));
        expect(_contrast(thumb, track), greaterThanOrEqualTo(3 - .000001));
        for (final states in [
          <WidgetState>{},
          {WidgetState.disabled},
          {WidgetState.selected, WidgetState.disabled},
        ]) {
          expect(theme.thumbColor!.resolve(states), isNull);
          expect(theme.trackColor!.resolve(states), isNull);
        }
      }
      expect(AppTheme.darkTheme.switchTheme.thumbColor, isNull);
      expect(AppTheme.darkTheme.switchTheme.trackColor, isNull);
    },
  );

  for (final (width, scale) in [(1000.0, 1.0), (360.0, 1.0), (360.0, 2.0)]) {
    testWidgets('light controls render without overflow at $width / $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const IconButton(onPressed: null, icon: SettingsIcon()),
                      const TextField(
                        decoration: InputDecoration(labelText: 'Title'),
                      ),
                      Checkbox(value: true, onChanged: (_) {}),
                      FilledButton(onPressed: () {}, child: const Text('Save')),
                      OutlinedButton(
                        onPressed: () {},
                        child: const Text('Cancel'),
                      ),
                      TextButton(onPressed: () {}, child: const Text('More')),
                      AppColorPicker(
                        color: Colors.blue,
                        onChanged: (_) {},
                        enabled: true,
                      ),
                      Text(
                        'Body',
                        key: const ValueKey('light-body'),
                        style: context.typography.bodyMd,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('light-body')))
            .style!
            .color,
        AppPalette.light.onBackground,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
