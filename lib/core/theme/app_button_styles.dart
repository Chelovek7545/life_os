import 'package:flutter/material.dart';
import 'app_palette.dart';
import 'app_spacing.dart';

class AppButtonStyles {
  static PaletteButtonStyles get _defaults =>
      PaletteButtonStyles(AppPalette.dark);
  static ButtonStyle get saveButton => _defaults.saveButton;
  static ButtonStyle menuButtonStyle({Color? bgColor}) =>
      _defaults.menuButtonStyle(bgColor: bgColor);
  static ButtonStyle get baseButtonStyle => _defaults.baseButtonStyle;
  static ButtonStyle get activeButtonStyle => _defaults.activeButtonStyle;
  static InputDecorationTheme get baseInputDecoration =>
      _defaults.baseInputDecoration;
}

class PaletteButtonStyles {
  const PaletteButtonStyles(this.colors);
  final AppPalette colors;
  ButtonStyle get saveButton => FilledButton.styleFrom(
    //minimumSize: const Size(double.infinity, 48),
    minimumSize: const Size(0, 0), // Убираем минимальный размер
    // Максимальный размер (опционально)
    maximumSize: const Size(double.infinity, double.infinity),

    // Tap target size
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,

    // Убираем визуальные отступы
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.lg,
    ),

    backgroundColor: colors.accentFill,
    foregroundColor: colors.onAccentFill,
  );

  ButtonStyle menuButtonStyle({Color? bgColor}) =>
      OutlinedButton.styleFrom(
        minimumSize: const Size(0, 0), // Убираем минимальный размер
        // Максимальный размер (опционально)
        maximumSize: const Size(double.infinity, double.infinity),

        // Tap target size
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,

        backgroundColor: (bgColor ?? colors.surfaceContainerHigh).withAlpha(10),
        // foregroundColor: Colors.white,
        side: BorderSide(
          color: (bgColor ?? colors.surfaceContainerHigh).withAlpha(200),
          width: 1.2,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.lg,
        ),
      ).copyWith(
        overlayColor: WidgetStatePropertyAll(
          colors.onBackground.withValues(alpha: 0.06),
        ),
        iconColor: WidgetStatePropertyAll(colors.buttonIcon),
      );

  ButtonStyle get baseButtonStyle =>
      OutlinedButton.styleFrom(
        minimumSize: const Size(0, 0), // Убираем минимальный размер
        // Максимальный размер (опционально)
        maximumSize: const Size(double.infinity, double.infinity),

        // Tap target size
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,

        backgroundColor: colors.surfaceContainerLowest,
        foregroundColor: colors.onBackground,
        side: BorderSide(
          color: colors.isDark
              ? const Color(0xFF2A2A2A)
              : colors.inputBorderGlass,
          width: 1.2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xl,
        ),
      ).copyWith(
        overlayColor: WidgetStatePropertyAll(
          colors.onBackground.withValues(alpha: 0.06),
        ),
        iconColor: WidgetStatePropertyAll(colors.buttonIcon),
      );
  ButtonStyle get activeButtonStyle => OutlinedButton.styleFrom(
    minimumSize: const Size(0, 0), // Убираем минимальный размер
    // Максимальный размер (опционально)
    maximumSize: const Size(double.infinity, double.infinity),
    backgroundColor: colors.isDark
        ? colors.primary.withAlpha(100)
        : colors.primary.withValues(alpha: .12),
    foregroundColor: colors.primary,
    side: BorderSide(color: colors.primary, width: 1.2),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    // Tap target size
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: EdgeInsets.all(AppSpacing.xl),
  );

  InputDecorationTheme get baseInputDecoration => InputDecorationTheme(
    filled: true,
    fillColor: colors.surface, // Темный фон контейнера
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    hoverColor: colors.surfaceBright,
    // Настройка скругления и границ
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg), // Большое скругление
      borderSide: BorderSide(color: colors.surfaceBright, width: 1),
    ),
    enabledBorder:
        //InputBorder.none,
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: BorderSide(color: Colors.transparent, width: 1),
        ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      // При фокусе можно подсветить границу цветом primary
      borderSide: BorderSide(color: colors.primary, width: 1.5),
    ),
  );
}
