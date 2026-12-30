import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_palette.dart';

/// Читаемые акценты на нейтральных поверхностях выбранной темы.
abstract final class AppPaletteGenerator {
  static const defaultAccent = AppColors.primaryContainer;

  static AppPalette light(Color accent) {
    final seed = Color(accent.toARGB32() | 0xFF000000);
    final base = AppPalette.light;
    if (seed == defaultAccent) return base;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );
    final container = _visibleAccent(
      seed,
      base.surfaceContainerHigh,
      target: Colors.black,
    );
    return base.copyWith(
      primary: container,
      onPrimary: _foreground(container),
      primaryContainer: container,
      onPrimaryContainer: _foreground(container),
      accentFill: seed,
      onAccentFill: _foreground(seed),
      onSurfaceVariant: scheme.onSurfaceVariant,
      secondary: scheme.secondary,
      secondaryContainer: scheme.secondaryContainer,
      tertiary: scheme.tertiary,
      buttonIcon: base.readableAccent(seed, minimumContrast: 3),
      taskPickerAccent: container,
      habitAccentFill: seed,
      habitSelectedFill: Color.alphaBlend(
        seed.withValues(alpha: .12),
        base.surfaceContainer,
      ),
      vibrantGradient: base.gradientForAccent(seed),
    );
  }

  static AppPalette dark(Color accent) {
    final seed = Color(accent.toARGB32() | 0xFF000000);
    // Сохраняет исходное оформление, включая градиент и цвета текста.
    if (seed == defaultAccent) return AppPalette.dark;
    final base = AppPalette.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );
    // Этот цвет используется и как заливка, и для мелких активных подписей.
    // Слишком тёмный пользовательский оттенок осветляется с сохранением тона.
    final container = _visibleAccent(seed, base.surfaceContainerHigh);
    final secondary = scheme.secondary;
    return base.copyWith(
      primary: scheme.primary,
      onSurfaceVariant: scheme.onSurfaceVariant,
      onPrimary: _foreground(scheme.primary),
      primaryContainer: container,
      onPrimaryContainer: _foreground(container),
      buttonIcon: scheme.primary,
      taskPickerAccent: scheme.primary,
      habitAccentFill: container,
      habitSelectedFill: Color.alphaBlend(
        container.withValues(alpha: .2),
        base.surfaceContainer,
      ),
      secondary: secondary,
      secondaryContainer: scheme.secondaryContainer,
      tertiary: scheme.tertiary,
      vibrantGradient: LinearGradient(
        colors: [container, secondary],
        begin: base.vibrantGradient.begin,
        end: base.vibrantGradient.end,
      ),
    );
  }

  static double _contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
  }

  static Color _foreground(Color background) =>
      _contrast(Colors.black, background) >= _contrast(Colors.white, background)
      ? Colors.black
      : Colors.white;

  static Color _visibleAccent(
    Color seed,
    Color background, {
    Color target = Colors.white,
  }) {
    if (_contrast(seed, background) >= 4.5) return seed;
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 24; i++) {
      final middle = (low + high) / 2;
      if (_contrast(Color.lerp(seed, target, middle)!, background) < 4.5) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return Color.lerp(seed, target, high)!;
  }
}
