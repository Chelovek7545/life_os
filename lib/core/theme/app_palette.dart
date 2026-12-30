import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Цветовые роли интерфейса, принадлежащие конкретной теме.
///
/// [dark] сохраняет исходную палитру Pulse. AppColors остаётся независимым
/// каталогом прежних значений. Новые виджеты получают палитру через context.colors.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    this.brightness = Brightness.dark,
    required this.surfaceDim,
    required this.surface,
    required this.surfaceBright,
    required this.onBackground,
    required this.surfaceContainerLowest,
    required this.surfaceContainer,
    required this.surfaceContainerLow,
    required this.surfaceContainerHigh,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.primary,
    required this.primaryContainer,
    this.onPrimary = Colors.white,
    this.onPrimaryContainer = Colors.white,
    Color? accentFill,
    Color? onAccentFill,
    this.buttonIcon = const Color(0xFFFFB39B),
    this.taskPickerAccent = const Color(0xFFFF873E),
    this.habitAccentFill = const Color(0xFFBD4D24),
    this.habitSelectedFill = const Color(0xFF543427),
    required this.secondary,
    required this.secondaryContainer,
    required this.tertiary,
    required this.overdueGlow,
    required this.surfaceGlass,
    required this.borderGlass,
    required this.inputGlass,
    required this.inputBorderGlass,
    required this.vibrantGradient,
  }) : accentFill = accentFill ?? primaryContainer,
       onAccentFill = onAccentFill ?? onPrimaryContainer;

  /// Исходное тёмное оформление без пересчёта оттенков и прозрачности.
  static final dark = AppPalette(
    surfaceDim: AppColors.surfaceDim,
    surface: AppColors.surface,
    surfaceBright: AppColors.surfaceBright,
    onBackground: AppColors.onBackground,
    surfaceContainerLowest: AppColors.surfaceContainerLowest,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerLow: AppColors.surfaceContainerLow,
    surfaceContainerHigh: AppColors.surfaceContainerHigh,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    primary: AppColors.primary,
    primaryContainer: AppColors.primaryContainer,
    secondary: AppColors.secondary,
    secondaryContainer: AppColors.secondaryContainer,
    tertiary: AppColors.tertiary,
    overdueGlow: AppColors.overdueGlow,
    surfaceGlass: AppColors.surfaceGlass,
    borderGlass: AppColors.borderGlass,
    inputGlass: AppColors.inputGlass,
    inputBorderGlass: AppColors.inputBorderGlass,
    vibrantGradient: AppColors.vibrantGradient,
  );

  static final light = _light();

  static AppPalette _light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryContainer,
      brightness: Brightness.light,
    );
    final base = AppPalette(
      brightness: Brightness.light,
      surfaceDim: const Color(0xFFF3F5F9),
      surface: Colors.white,
      surfaceBright: const Color(0xFFFAFBFD),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF7F8FA),
      surfaceContainer: const Color(0xFFF0F2F6),
      surfaceContainerHigh: const Color(0xFFE6E9EF),
      onBackground: const Color(0xFF1D2026),
      onSurface: const Color(0xFF1D2026),
      onSurfaceVariant: const Color(0xFF515A69),
      primary: scheme.primary,
      primaryContainer: scheme.primary,
      onPrimary: scheme.onPrimary,
      onPrimaryContainer: scheme.onPrimary,
      secondary: scheme.secondary,
      secondaryContainer: scheme.secondaryContainer,
      tertiary: scheme.tertiary,
      buttonIcon: scheme.primary,
      taskPickerAccent: scheme.primary,
      habitAccentFill: scheme.primary,
      habitSelectedFill: Color.alphaBlend(
        scheme.primary.withValues(alpha: .12),
        const Color(0xFFF0F2F6),
      ),
      overdueGlow: const Color(0x16FF5500),
      surfaceGlass: Colors.black.withValues(alpha: .025),
      borderGlass: Colors.black.withValues(alpha: .1),
      inputGlass: Colors.black.withValues(alpha: .02),
      inputBorderGlass: Colors.black.withValues(alpha: .18),
      vibrantGradient: LinearGradient(
        colors: [scheme.primary, scheme.secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    );
    final accent = AppColors.primaryContainer;
    final textAccent = base.readableAccent(accent);
    return base.copyWith(
      primary: textAccent,
      primaryContainer: textAccent,
      onPrimary: base.foregroundOn(textAccent),
      onPrimaryContainer: base.foregroundOn(textAccent),
      accentFill: accent,
      onAccentFill: base.foregroundOn(accent),
      buttonIcon: base.readableAccent(accent, minimumContrast: 3),
      taskPickerAccent: textAccent,
      habitAccentFill: accent,
      habitSelectedFill: Color.alphaBlend(
        accent.withValues(alpha: .12),
        base.surfaceContainer,
      ),
      vibrantGradient: base.gradientForAccent(accent),
    );
  }

  final Brightness brightness;
  bool get isDark => brightness == Brightness.dark;
  bool get usesOriginalDarkAccent =>
      isDark && primaryContainer == dark.primaryContainer;

  /// Нейтральная краска для прежних белых подписей и прозрачных оверлеев.
  Color get neutralInk => isDark ? Colors.white : onSurface;

  /// Старые прозрачные подписи в dark, читаемый второстепенный текст в light.
  Color mutedInk(int darkAlpha) =>
      isDark ? Colors.white.withAlpha(darkAlpha) : onSurfaceVariant;

  /// Сохраняет цвет данных, подбирая только его читаемый оттенок в светлом UI.
  Color readableAccent(
    Color color, {
    Color? background,
    double minimumContrast = 4.5,
  }) {
    if (isDark) return color;
    final surface = background ?? surfaceContainerHigh;
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    final opaque = Color.alphaBlend(color, surface);
    if (contrast(opaque, surface) >= minimumContrast) return opaque;
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 24; i++) {
      final middle = (low + high) / 2;
      if (contrast(Color.lerp(opaque, Colors.black, middle)!, surface) <
          minimumContrast) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return Color.lerp(opaque, Colors.black, high)!;
  }

  Color foregroundOn(Color background) =>
      background.computeLuminance() > .179 ? Colors.black : Colors.white;

  /// Насыщенная заливка отделена от более тёмного цвета мелких подписей.
  Color get accentIcon => isDark
      ? primaryContainer
      : readableAccent(accentFill, minimumContrast: 3);

  LinearGradient gradientForAccent(Color accent) => LinearGradient(
    colors: [
      accent,
      Color.lerp(
        accent,
        foregroundOn(accent) == Colors.black ? Colors.white : Colors.black,
        .12,
      )!,
    ],
    begin: vibrantGradient.begin,
    end: vibrantGradient.end,
  );

  final Color surfaceDim;
  final Color surface;
  final Color surfaceBright;
  final Color onBackground;
  final Color surfaceContainerLowest;
  final Color surfaceContainer;
  final Color surfaceContainerLow;
  final Color surfaceContainerHigh;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color primary;
  final Color primaryContainer;
  final Color onPrimary;
  final Color onPrimaryContainer;
  final Color accentFill;
  final Color onAccentFill;
  final Color buttonIcon;
  final Color taskPickerAccent;
  final Color habitAccentFill;
  final Color habitSelectedFill;
  final Color secondary;
  final Color secondaryContainer;
  final Color tertiary;
  final Color overdueGlow;
  final Color surfaceGlass;
  final Color borderGlass;
  final Color inputGlass;
  final Color inputBorderGlass;
  final LinearGradient vibrantGradient;

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? surfaceDim,
    Color? surface,
    Color? surfaceBright,
    Color? onBackground,
    Color? surfaceContainerLowest,
    Color? surfaceContainer,
    Color? surfaceContainerLow,
    Color? surfaceContainerHigh,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? primary,
    Color? primaryContainer,
    Color? onPrimary,
    Color? onPrimaryContainer,
    Color? accentFill,
    Color? onAccentFill,
    Color? buttonIcon,
    Color? taskPickerAccent,
    Color? habitAccentFill,
    Color? habitSelectedFill,
    Color? secondary,
    Color? secondaryContainer,
    Color? tertiary,
    Color? overdueGlow,
    Color? surfaceGlass,
    Color? borderGlass,
    Color? inputGlass,
    Color? inputBorderGlass,
    LinearGradient? vibrantGradient,
  }) => AppPalette(
    brightness: brightness ?? this.brightness,
    surfaceDim: surfaceDim ?? this.surfaceDim,
    surface: surface ?? this.surface,
    surfaceBright: surfaceBright ?? this.surfaceBright,
    onBackground: onBackground ?? this.onBackground,
    surfaceContainerLowest:
        surfaceContainerLowest ?? this.surfaceContainerLowest,
    surfaceContainer: surfaceContainer ?? this.surfaceContainer,
    surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
    surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
    onSurface: onSurface ?? this.onSurface,
    onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
    primary: primary ?? this.primary,
    primaryContainer: primaryContainer ?? this.primaryContainer,
    onPrimary: onPrimary ?? this.onPrimary,
    onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
    accentFill:
        accentFill ??
        (this.accentFill == this.primaryContainer
            ? primaryContainer ?? this.accentFill
            : this.accentFill),
    onAccentFill:
        onAccentFill ??
        (this.onAccentFill == this.onPrimaryContainer
            ? onPrimaryContainer ?? this.onAccentFill
            : this.onAccentFill),
    buttonIcon: buttonIcon ?? this.buttonIcon,
    taskPickerAccent: taskPickerAccent ?? this.taskPickerAccent,
    habitAccentFill: habitAccentFill ?? this.habitAccentFill,
    habitSelectedFill: habitSelectedFill ?? this.habitSelectedFill,
    secondary: secondary ?? this.secondary,
    secondaryContainer: secondaryContainer ?? this.secondaryContainer,
    tertiary: tertiary ?? this.tertiary,
    overdueGlow: overdueGlow ?? this.overdueGlow,
    surfaceGlass: surfaceGlass ?? this.surfaceGlass,
    borderGlass: borderGlass ?? this.borderGlass,
    inputGlass: inputGlass ?? this.inputGlass,
    inputBorderGlass: inputBorderGlass ?? this.inputBorderGlass,
    vibrantGradient: vibrantGradient ?? this.vibrantGradient,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      brightness: t < .5 ? brightness : other.brightness,
      surfaceDim: Color.lerp(surfaceDim, other.surfaceDim, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceBright: Color.lerp(surfaceBright, other.surfaceBright, t)!,
      onBackground: Color.lerp(onBackground, other.onBackground, t)!,
      surfaceContainerLowest: Color.lerp(
        surfaceContainerLowest,
        other.surfaceContainerLowest,
        t,
      )!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      surfaceContainerLow: Color.lerp(
        surfaceContainerLow,
        other.surfaceContainerLow,
        t,
      )!,
      surfaceContainerHigh: Color.lerp(
        surfaceContainerHigh,
        other.surfaceContainerHigh,
        t,
      )!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceVariant: Color.lerp(
        onSurfaceVariant,
        other.onSurfaceVariant,
        t,
      )!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryContainer: Color.lerp(
        primaryContainer,
        other.primaryContainer,
        t,
      )!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      onPrimaryContainer: Color.lerp(
        onPrimaryContainer,
        other.onPrimaryContainer,
        t,
      )!,
      accentFill: Color.lerp(accentFill, other.accentFill, t)!,
      onAccentFill: Color.lerp(onAccentFill, other.onAccentFill, t)!,
      buttonIcon: Color.lerp(buttonIcon, other.buttonIcon, t)!,
      taskPickerAccent: Color.lerp(
        taskPickerAccent,
        other.taskPickerAccent,
        t,
      )!,
      habitAccentFill: Color.lerp(habitAccentFill, other.habitAccentFill, t)!,
      habitSelectedFill: Color.lerp(
        habitSelectedFill,
        other.habitSelectedFill,
        t,
      )!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryContainer: Color.lerp(
        secondaryContainer,
        other.secondaryContainer,
        t,
      )!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      overdueGlow: Color.lerp(overdueGlow, other.overdueGlow, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      borderGlass: Color.lerp(borderGlass, other.borderGlass, t)!,
      inputGlass: Color.lerp(inputGlass, other.inputGlass, t)!,
      inputBorderGlass: Color.lerp(
        inputBorderGlass,
        other.inputBorderGlass,
        t,
      )!,
      vibrantGradient: LinearGradient.lerp(
        vibrantGradient,
        other.vibrantGradient,
        t,
      )!,
    );
  }
}
