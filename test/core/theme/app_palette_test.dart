import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_components/graph_components.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/theme/theme_extensions.dart';

Map<String, Color> _colors(AppPalette palette) => {
  'surfaceDim': palette.surfaceDim,
  'surface': palette.surface,
  'surfaceBright': palette.surfaceBright,
  'onBackground': palette.onBackground,
  'surfaceContainerLowest': palette.surfaceContainerLowest,
  'surfaceContainer': palette.surfaceContainer,
  'surfaceContainerLow': palette.surfaceContainerLow,
  'surfaceContainerHigh': palette.surfaceContainerHigh,
  'onSurface': palette.onSurface,
  'onSurfaceVariant': palette.onSurfaceVariant,
  'primary': palette.primary,
  'primaryContainer': palette.primaryContainer,
  'secondary': palette.secondary,
  'secondaryContainer': palette.secondaryContainer,
  'tertiary': palette.tertiary,
  'overdueGlow': palette.overdueGlow,
  'surfaceGlass': palette.surfaceGlass,
  'borderGlass': palette.borderGlass,
  'inputGlass': palette.inputGlass,
  'inputBorderGlass': palette.inputBorderGlass,
};

void main() {
  test(
    'default palette preserves every legacy color including glass alpha',
    () {
      expect(_colors(AppPalette.dark), {
        'surfaceDim': AppColors.surfaceDim,
        'surface': AppColors.surface,
        'surfaceBright': AppColors.surfaceBright,
        'onBackground': AppColors.onBackground,
        'surfaceContainerLowest': AppColors.surfaceContainerLowest,
        'surfaceContainer': AppColors.surfaceContainer,
        'surfaceContainerLow': AppColors.surfaceContainerLow,
        'surfaceContainerHigh': AppColors.surfaceContainerHigh,
        'onSurface': AppColors.onSurface,
        'onSurfaceVariant': AppColors.onSurfaceVariant,
        'primary': AppColors.primary,
        'primaryContainer': AppColors.primaryContainer,
        'secondary': AppColors.secondary,
        'secondaryContainer': AppColors.secondaryContainer,
        'tertiary': AppColors.tertiary,
        'overdueGlow': AppColors.overdueGlow,
        'surfaceGlass': AppColors.surfaceGlass,
        'borderGlass': AppColors.borderGlass,
        'inputGlass': AppColors.inputGlass,
        'inputBorderGlass': AppColors.inputBorderGlass,
      });
      expect(AppPalette.dark.vibrantGradient, AppColors.vibrantGradient);
    },
  );

  test('copyWith changes only specified roles without mutating defaults', () {
    final custom = AppPalette.dark.copyWith(primary: Colors.blue);
    expect(_colors(custom), {
      ..._colors(AppPalette.dark),
      'primary': Colors.blue,
    });
    expect(custom.vibrantGradient, AppColors.vibrantGradient);
    expect(AppPalette.dark.primary, AppColors.primary);
  });

  test(
    'fill roles preserve dark defaults and interpolate independently of text',
    () {
      final dark = AppPalette.dark;
      expect(dark.accentFill, dark.primaryContainer);
      expect(dark.onAccentFill, dark.onPrimaryContainer);
      expect(
        dark.copyWith(primaryContainer: Colors.blue).accentFill,
        Colors.blue,
      );
      final vivid = AppPalette.light.copyWith(
        accentFill: Colors.yellow,
        onAccentFill: Colors.black,
      );
      expect(vivid.primaryContainer, AppPalette.light.primaryContainer);
      final middle = dark.lerp(vivid, .5);
      expect(middle.accentFill, Color.lerp(dark.accentFill, Colors.yellow, .5));
      expect(
        middle.onAccentFill,
        Color.lerp(dark.onAccentFill, Colors.black, .5),
      );
      expect(
        dark.lerp(vivid, 1).accentFill.toARGB32(),
        Colors.yellow.toARGB32(),
      );
    },
  );

  test('theme interpolation includes all palette roles and the gradient', () {
    const color = Color(0xFF123456);
    final other = AppPalette.dark.copyWith(
      surfaceDim: color,
      surface: color,
      surfaceBright: color,
      onBackground: color,
      surfaceContainerLowest: color,
      surfaceContainer: color,
      surfaceContainerLow: color,
      surfaceContainerHigh: color,
      onSurface: color,
      onSurfaceVariant: color,
      primary: color,
      primaryContainer: color,
      secondary: color,
      secondaryContainer: color,
      tertiary: color,
      overdueGlow: color,
      surfaceGlass: color,
      borderGlass: color,
      inputGlass: color,
      inputBorderGlass: color,
      vibrantGradient: const LinearGradient(colors: [color, Colors.white]),
    );
    final start = AppPalette.dark;
    final midpoint = ThemeData.lerp(
      AppTheme.darkTheme,
      AppTheme.dark(palette: other),
      .5,
    ).extension<AppPalette>()!;
    for (final entry in _colors(start).entries) {
      expect(
        _colors(midpoint)[entry.key],
        Color.lerp(entry.value, color, .5),
        reason: entry.key,
      );
    }
    expect(
      midpoint.vibrantGradient,
      LinearGradient.lerp(start.vibrantGradient, other.vibrantGradient, .5),
    );
    expect(_colors(start.lerp(other, 0)), _colors(start));
    expect(_colors(start.lerp(other, 1)), _colors(other));
    expect(start.lerp(null, .5), same(start));
  });

  test('default theme retains the complete previous Material color scheme', () {
    final expected =
        ColorScheme.fromSeed(
          seedColor: AppColors.primaryContainer,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          primaryContainer: AppColors.primaryContainer,
          onPrimaryContainer: Colors.white,
          secondary: AppColors.secondary,
          surface: AppColors.surface,
          surfaceBright: AppColors.surfaceBright,
          surfaceDim: AppColors.surfaceDim,
          onSurface: AppColors.onSurface,
          onSurfaceVariant: AppColors.onSurfaceVariant,
          surfaceContainerHigh: AppColors.surfaceContainerHigh,
          surfaceContainerLow: AppColors.surfaceContainerLow,
          outline: AppColors.inputBorderGlass,
          outlineVariant: AppColors.borderGlass,
        );
    final theme = AppTheme.darkTheme;
    expect(theme.colorScheme, expected);
    expect(theme.scaffoldBackgroundColor, AppColors.surface);
    // ThemeData merges these styles with its default typography.
    for (final (actual, original) in [
      (theme.textTheme.displayLarge!, AppTypography.displayXL),
      (theme.textTheme.bodyMedium!, AppTypography.bodyMd),
      (theme.textTheme.bodySmall!, AppTypography.bodySm),
      (theme.textTheme.labelMedium!, AppTypography.codeLabel),
    ]) {
      expect(actual.color, original.color);
      expect(actual.fontFamily, original.fontFamily);
      expect(actual.fontSize, original.fontSize);
      expect(actual.fontWeight, original.fontWeight);
      expect(actual.height, original.height);
    }
    expect(theme.extension<AppPalette>(), same(AppPalette.dark));
  });

  test(
    'theme components and graph component extension use the supplied palette',
    () {
      final palette = AppPalette.dark.copyWith(
        primary: Colors.blue,
        primaryContainer: Colors.indigo,
        surface: const Color(0xFF102030),
        surfaceContainerHigh: const Color(0xFF405060),
        onSurface: const Color(0xFFE0D0C0),
        onSurfaceVariant: Colors.cyan,
        borderGlass: Colors.blueGrey,
      );
      final theme = AppTheme.dark(palette: palette);
      expect(theme.extension<AppPalette>(), same(palette));
      expect(theme.primaryColor, palette.primary);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.textTheme.displayLarge!.color, palette.primary);
      expect(theme.textTheme.bodySmall!.color, palette.onSurfaceVariant);
      expect(theme.textTheme.labelMedium!.color, palette.onSurfaceVariant);
      expect(
        theme.inputDecorationTheme.focusedBorder!.borderSide.color,
        palette.primaryContainer,
      );
      expect(
        theme.elevatedButtonTheme.style!.backgroundColor!.resolve({}),
        palette.primaryContainer,
      );
      expect(theme.popupMenuTheme.color, palette.surfaceContainerHigh);
      expect(theme.popupMenuTheme.textStyle!.color, palette.onSurface);
      expect(
        theme.popupMenuTheme.labelTextStyle!.resolve({
          WidgetState.selected,
        })!.color,
        palette.primary,
      );
      expect(
        theme.menuTheme.style!.backgroundColor!.resolve({}),
        palette.surfaceContainerHigh,
      );
      expect(
        theme.menuButtonTheme.style!.overlayColor!.resolve({
          WidgetState.hovered,
        }),
        palette.primary.withValues(alpha: .08),
      );
      final graph = theme.extension<GraphComponentPalette>()!;
      expect(graph.surface, palette.surface);
      expect(graph.onSurface, palette.onSurface);
      expect(graph.borderGlass, palette.borderGlass);
      expect(AppTheme.darkTheme.primaryColor, AppColors.primary);
    },
  );

  testWidgets(
    'context colors update through Theme without losing input state',
    (tester) async {
      final selection = ValueNotifier(AppPalette.dark);
      addTearDown(selection.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder<AppPalette>(
          valueListenable: selection,
          child: const _PaletteProbe(),
          builder: (context, palette, home) => MaterialApp(
            theme: AppTheme.dark(palette: palette),
            home: home,
          ),
        ),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, 'Unsaved draft');
      final input = tester.state<EditableTextState>(find.byType(EditableText));
      Color? probeColor() {
        final box = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('palette-color')),
        );
        return (box.decoration as BoxDecoration).color;
      }

      expect(probeColor(), AppColors.primary);
      selection.value = AppPalette.dark.copyWith(primary: Colors.blue);
      await tester.pumpAndSettle();
      expect(probeColor(), Colors.blue);
      expect(find.text('Unsaved draft'), findsOneWidget);
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(input),
      );
      expect(
        input.widget.controller.selection.baseOffset,
        'Unsaved draft'.length,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('widgets without an app palette retain legacy colors', (
    tester,
  ) async {
    late AppPalette palette;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            palette = context.colors;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(palette, same(AppPalette.dark));
  });
}

class _PaletteProbe extends StatelessWidget {
  const _PaletteProbe();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        DecoratedBox(
          key: const ValueKey('palette-color'),
          decoration: BoxDecoration(color: context.colors.primary),
          child: const SizedBox(width: 20, height: 20),
        ),
        const TextField(),
      ],
    ),
  );
}
