import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;

/// Тема графа в текущей палитре приложения.
class AppGraphThemes {
  const AppGraphThemes._();

  static final _palettes = Expando<graph.GraphViewTheme>();
  static final graph.GraphViewTheme dark = forPalette(AppPalette.dark);

  static graph.GraphViewTheme of(BuildContext context) =>
      forPalette(context.colors);

  static graph.GraphViewTheme forPalette(AppPalette colors) =>
      _palettes[colors] ??= graph.GraphViewTheme(
        // Рампа акцентов по глубине: сфера / цель / проект / задача.
        depthRamp: [
          colors.primaryContainer,
          colors.readableAccent(const Color(0xFFB78AFF)),
          colors.readableAccent(const Color(0xFF58A6FF)),
          colors.readableAccent(const Color(0xFF34D3A6)),
        ],
        canvas: colors.surfaceDim,
        ambientA: colors.primaryContainer.withAlpha(0x1A),
        ambientB: const Color(0x18B78AFF),
        gridMinor: colors.isDark
            ? const Color(0x0DFFFFFF)
            : colors.onSurface.withAlpha(0x0D),
        gridMajor: colors.isDark
            ? const Color(0x17FFFFFF)
            : colors.onSurface.withAlpha(0x17),
        gridSpacing: 42,
        surface: colors.surfaceContainer,
        surfaceHover: colors.isDark
            ? const Color(0xFF2A2626)
            : colors.surfaceBright,
        border: colors.borderGlass,
        text: colors.onSurface,
        textDim: colors.onSurfaceVariant,
        shadow: colors.isDark
            ? const Color(0x66000000)
            : const Color(0x22000000),
        controlsBg: colors.surface.withAlpha(0xCC),
      );
}
