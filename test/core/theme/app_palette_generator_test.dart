import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  test('orange retains the exact original palette and Material scheme', () {
    final palette = AppPaletteGenerator.dark(AppPaletteGenerator.defaultAccent);
    expect(palette, same(AppPalette.dark));
    expect(
      AppTheme.dark(palette: palette).colorScheme,
      AppTheme.darkTheme.colorScheme,
    );
  });

  test('custom colors keep neutral surfaces and readable accent text', () {
    for (final seed in [
      Colors.black,
      Colors.white,
      Colors.yellow,
      Colors.blue,
      Colors.green,
      Colors.pink,
      for (var i = 0; i < 256; i++)
        Color(0xFF000000 | ((i * 65793 + 231819) & 0xFFFFFF)),
    ]) {
      final palette = AppPaletteGenerator.dark(seed);
      expect(palette.surface, AppPalette.dark.surface);
      expect(palette.surfaceDim, AppPalette.dark.surfaceDim);
      expect(palette.onSurface, AppPalette.dark.onSurface);
      expect(palette.borderGlass, AppPalette.dark.borderGlass);
      expect(palette.overdueGlow, AppPalette.dark.overdueGlow);
      expect(
        contrast(palette.primaryContainer, palette.surfaceContainerHigh),
        greaterThanOrEqualTo(4.5 - .000001),
      );
      expect(
        contrast(palette.onPrimaryContainer, palette.primaryContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(palette.onPrimary, palette.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(
          palette.onPrimaryContainer,
          palette.vibrantGradient.colors.last,
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('new text and component roles participate in interpolation', () {
    final a = AppPalette.dark;
    final b = AppPaletteGenerator.dark(Colors.blue);
    final midpoint = a.lerp(b, .5);
    expect(midpoint.onPrimary, Color.lerp(a.onPrimary, b.onPrimary, .5));
    expect(
      midpoint.onPrimaryContainer,
      Color.lerp(a.onPrimaryContainer, b.onPrimaryContainer, .5),
    );
    expect(midpoint.buttonIcon, Color.lerp(a.buttonIcon, b.buttonIcon, .5));
    expect(
      midpoint.taskPickerAccent,
      Color.lerp(a.taskPickerAccent, b.taskPickerAccent, .5),
    );
    expect(
      midpoint.habitAccentFill,
      Color.lerp(a.habitAccentFill, b.habitAccentFill, .5),
    );
    expect(
      midpoint.habitSelectedFill,
      Color.lerp(a.habitSelectedFill, b.habitSelectedFill, .5),
    );
  });

  test(
    'muted text and icon colors follow the seed instead of staying peach',
    () {
      final blue = AppPaletteGenerator.dark(const Color(0xFF3B82F6));
      final rose = AppPaletteGenerator.dark(const Color(0xFFF43F5E));
      expect(blue.onSurfaceVariant, isNot(AppPalette.dark.onSurfaceVariant));
      expect(rose.onSurfaceVariant, isNot(blue.onSurfaceVariant));
      expect(
        contrast(blue.onSurfaceVariant, blue.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(rose.onSurfaceVariant, rose.surface),
        greaterThanOrEqualTo(4.5),
      );
      final theme = AppTheme.dark(palette: blue);
      expect(theme.colorScheme.onSurfaceVariant, blue.onSurfaceVariant);
      expect(theme.textTheme.bodySmall!.color, blue.onSurfaceVariant);
    },
  );
}
