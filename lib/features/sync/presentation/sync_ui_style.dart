import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';

/// Shared styling for the local-sync panels and their dialogs.
abstract final class SyncUi {
  static const background = Color(0xFF0C0B0B);
  static const panel = Color(0xFF141212);
  static const editor = Color(0xFF151414);
  static const surface = Color(0xFF1C1A1A);
  static const button = Color(0xFF1E1B1B);
  static const text = Color(0xFFE5E2E1);
  static const muted = Color(0xFFA89C97);
  static const peach = Color(0xFFFFB59C);
  static const orange = Color(0xFFFF5C00);
  static const green = Color(0xFF94C9A7);
  static const purple = Color(0xFFDCB8FF);
  static const border = Color(0x14FFFFFF);
  static const changed = Color(0xFF2B201A);
  static const selected = Color(0xFF19291F);

  static final scrollBehavior = const MaterialScrollBehavior().copyWith(
    overscroll: false,
    physics: const ClampingScrollPhysics(),
  );

  static SyncPaletteStyles of(BuildContext context) =>
      SyncPaletteStyles(context.colors);
  static SyncPaletteStyles get _defaults => SyncPaletteStyles(AppPalette.dark);
  static TextStyle type(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => _defaults.type(size, color: color, weight: weight);
  static ButtonStyle capsule({bool primary = false}) =>
      _defaults.capsule(primary: primary);
  static BoxDecoration card({Color? color}) => _defaults.card(color: color);
  static ThemeData theme(ThemeData base) => SyncPaletteStyles(
    base.extension<AppPalette>() ?? AppPalette.dark,
  ).theme(base);
}

class SyncPaletteStyles {
  const SyncPaletteStyles(this.colors);
  final AppPalette colors;
  Color get background => colors.surfaceDim;
  Color get panel => colors.surface;
  Color get editor => colors.surfaceContainerLow;
  Color get surface => colors.surfaceContainer;
  Color get button => colors.surfaceBright;
  Color get text => colors.onSurface;
  Color get peach => colors.primary;
  Color get orange => colors.primaryContainer;
  Color get purple => colors.secondary;
  Color get muted => colors.isDark ? SyncUi.muted : colors.onSurfaceVariant;
  Color get green => colors.readableAccent(SyncUi.green);
  Color get border => colors.isDark ? SyncUi.border : colors.borderGlass;
  Color get changed => colors.isDark
      ? SyncUi.changed
      : Color.alphaBlend(orange.withValues(alpha: .08), panel);
  Color get selected => colors.isDark
      ? SyncUi.selected
      : Color.alphaBlend(green.withValues(alpha: .08), panel);
  Color get emblem => colors.isDark
      ? const Color(0xFF2C1C15)
      : Color.alphaBlend(colors.accentFill.withValues(alpha: .09), panel);
  TextStyle type(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: 'Inter',
    fontSize: size,
    height: 1.5,
    color: color ?? text,
    fontWeight: weight,
  );

  ButtonStyle capsule({bool primary = false}) => TextButton.styleFrom(
    foregroundColor: primary
        ? (colors.isDark ? background : colors.onAccentFill)
        : text,
    disabledForegroundColor:
        (primary ? (colors.isDark ? background : colors.onAccentFill) : muted)
            .withValues(alpha: .42),
    backgroundColor: primary ? colors.accentFill : button,
    disabledBackgroundColor: primary
        ? colors.accentFill.withValues(alpha: .42)
        : button,
    textStyle: type(
      primary ? 14 : 12,
      weight: primary ? FontWeight.w600 : FontWeight.w400,
    ),
    minimumSize: Size(0, primary ? 36 : 34),
    padding: EdgeInsets.symmetric(horizontal: primary ? 16 : 12),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(primary ? 18 : 17),
      side: primary ? BorderSide.none : BorderSide(color: border),
    ),
  );

  BoxDecoration card({Color? color}) => BoxDecoration(
    color: color ?? surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: border),
  );

  ThemeData theme(ThemeData base) {
    final scheme = colors.isDark
        ? ColorScheme.dark(
            primary: orange,
            onPrimary: background,
            secondary: peach,
            onSecondary: background,
            surface: panel,
            onSurface: text,
            onSurfaceVariant: muted,
            outline: border,
            outlineVariant: border,
            error: Color(0xFFFFB4AB),
            onError: background,
            surfaceContainerHighest: button,
            surfaceContainer: surface,
          )
        : base.colorScheme.copyWith(
            primary: orange,
            onPrimary: colors.onPrimaryContainer,
            secondary: peach,
            onSecondary: colors.onPrimary,
            surface: panel,
            onSurface: text,
            onSurfaceVariant: muted,
            outline: border,
            outlineVariant: border,
            surfaceContainerHighest: button,
            surfaceContainer: surface,
          );
    final typography = TextTheme(
      headlineSmall: type(24, weight: FontWeight.w600),
      titleLarge: type(
        24,
        weight: FontWeight.w600,
      ).copyWith(height: 1.2, letterSpacing: -.48),
      titleMedium: type(16, weight: FontWeight.w600),
      titleSmall: type(14, weight: FontWeight.w600),
      bodyLarge: type(14),
      bodyMedium: type(13),
      bodySmall: type(11, color: muted),
      labelLarge: type(12, weight: FontWeight.w500),
      labelMedium: type(12),
      labelSmall: type(11, color: muted),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: border),
    );
    return base.copyWith(
      brightness: colors.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: panel,
      canvasColor: panel,
      dividerColor: border,
      textTheme: typography,
      iconTheme: IconThemeData(color: muted, size: 18),
      primaryTextTheme: typography,
      appBarTheme: AppBarTheme(
        backgroundColor: panel,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: type(20, weight: FontWeight.w600),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
        titleTextStyle: type(20, weight: FontWeight.w600),
        contentTextStyle: type(13),
        actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      ),
      filledButtonTheme: FilledButtonThemeData(style: capsule(primary: true)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: capsule()),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: peach,
          textStyle: type(12),
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const StadiumBorder(),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: muted,
          iconSize: 18,
          minimumSize: const Size(32, 32),
          padding: const EdgeInsets.all(6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: editor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: orange),
        ),
        labelStyle: type(12, color: muted),
        hintStyle: type(12, color: muted),
        helperStyle: type(11, color: muted),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: button,
        selectedColor: changed,
        labelStyle: type(12),
        secondaryLabelStyle: type(12, color: peach),
        side: BorderSide(color: border),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        showCheckmark: false,
      ),
      switchTheme: colors.isDark
          ? SwitchThemeData(
              thumbColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.selected) ? text : muted,
              ),
              trackColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.selected) ? orange : button,
              ),
              trackOutlineColor: WidgetStatePropertyAll(border),
            )
          : base.switchTheme,
      checkboxTheme:
          (colors.isDark ? const CheckboxThemeData() : base.checkboxTheme)
              .copyWith(
                side: BorderSide(color: muted),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: muted,
        collapsedIconColor: muted,
        textColor: text,
        collapsedTextColor: text,
        shape: Border(),
        collapsedShape: Border(),
        childrenPadding: EdgeInsets.only(bottom: 8),
      ),
      listTileTheme: ListTileThemeData(
        dense: true,
        iconColor: muted,
        textColor: text,
        titleTextStyle: type(13, weight: FontWeight.w500),
        subtitleTextStyle: type(11, color: muted),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        textStyle: type(12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: orange,
        linearTrackColor: button,
        circularTrackColor: button,
        strokeWidth: 3,
      ),
    );
  }
}

class SyncUiScope extends StatelessWidget {
  const SyncUiScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: SyncUi.theme(Theme.of(context)),
    child: DefaultTextStyle(
      style: SyncUi.of(context).type(13),
      child: ScrollConfiguration(behavior: SyncUi.scrollBehavior, child: child),
    ),
  );
}

Future<T?> showSyncDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  barrierColor: SyncUi.background.withValues(alpha: .7),
  builder: (context) => SyncUiScope(child: Builder(builder: builder)),
);
