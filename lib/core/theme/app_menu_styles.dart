import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';

class AppMenuStyles {
  static const surface = AppColors.surfaceContainerHigh;
  static const radius = BorderRadius.all(Radius.circular(12));
  static final _border = BorderSide(color: AppColors.borderGlass);
  static final _label = AppTypography.bodySm.copyWith(
    color: AppColors.onSurface,
    fontWeight: FontWeight.w500,
  );
  static final popup = PopupMenuThemeData(
    color: surface,
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.black54,
    elevation: 8,
    shape: RoundedRectangleBorder(borderRadius: radius, side: _border),
    menuPadding: const EdgeInsets.symmetric(vertical: 4),
    textStyle: _label,
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return _label.copyWith(
          color: AppColors.onSurface.withValues(alpha: .38),
        );
      }
      if (states.contains(WidgetState.selected)) {
        return _label.copyWith(color: AppColors.primary);
      }
      return _label;
    }),
  );
  static final dropdown = MenuStyle(
    backgroundColor: const WidgetStatePropertyAll(surface),
    shadowColor: const WidgetStatePropertyAll(Colors.black54),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(8),
    side: WidgetStatePropertyAll(_border),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: radius),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
  );
  static final item = MenuButtonThemeData(
    style: ButtonStyle(
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AppColors.onSurface.withValues(alpha: .38)
            : AppColors.onSurface,
      ),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.pressed)) {
          return AppColors.primary.withValues(alpha: .16);
        }
        if (states.contains(WidgetState.hovered)) {
          return AppColors.primary.withValues(alpha: .08);
        }
        return Colors.transparent;
      }),
      textStyle: WidgetStatePropertyAll(_label),
    ),
  );
}
