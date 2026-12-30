import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_text_styles.dart';

class AppMenuStyles {
  static const surface = AppColors.surfaceContainerHigh;
  static const radius = BorderRadius.all(Radius.circular(12));

  // Прежние точки входа сохраняют исходное оформление до переноса виджетов.
  static final popup = popupFor(AppPalette.dark);
  static final dropdown = dropdownFor(AppPalette.dark);
  static final item = itemFor(AppPalette.dark);

  static TextStyle _label(AppPalette colors) => AppTypography.bodySm.copyWith(
    color: colors.onSurface,
    fontWeight: FontWeight.w500,
  );

  static PopupMenuThemeData popupFor(AppPalette colors) {
    final label = _label(colors);
    return PopupMenuThemeData(
      color: colors.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black54,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.borderGlass),
      ),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      textStyle: label,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return label.copyWith(color: colors.onSurface.withValues(alpha: .38));
        }
        if (states.contains(WidgetState.selected)) {
          return label.copyWith(color: colors.primary);
        }
        return label;
      }),
    );
  }

  static MenuStyle dropdownFor(AppPalette colors) => MenuStyle(
    backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHigh),
    shadowColor: const WidgetStatePropertyAll(Colors.black54),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(8),
    side: WidgetStatePropertyAll(BorderSide(color: colors.borderGlass)),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: radius),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
  );

  static MenuButtonThemeData itemFor(AppPalette colors) => MenuButtonThemeData(
    style: ButtonStyle(
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? colors.onSurface.withValues(alpha: .38)
            : colors.onSurface,
      ),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.pressed)) {
          return colors.primary.withValues(alpha: .16);
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.primary.withValues(alpha: .08);
        }
        return Colors.transparent;
      }),
      textStyle: WidgetStatePropertyAll(_label(colors)),
    ),
  );
}
