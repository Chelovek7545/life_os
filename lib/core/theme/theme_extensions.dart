import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_text_styles.dart';
import 'app_button_styles.dart';

extension AppThemeContext on BuildContext {
  /// Подписывается на Theme, поэтому палитра обновляется вместе с ней.
  /// В автономных виджетах без AppTheme сохраняется исходная палитра Pulse.
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;

  PaletteTypography get typography => PaletteTypography(colors);
  PaletteButtonStyles get buttons => PaletteButtonStyles(colors);
}
