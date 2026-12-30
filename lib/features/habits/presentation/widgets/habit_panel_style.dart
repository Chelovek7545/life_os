import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';

const habitPanelBackground = Color(0xFF151313);
const habitPanelBorder = Color(0x24FFFFFF);
const habitPanelAccent = Color(0xFFFF9B63);
const habitPanelLabel = Color(0xFFEED0C3);
const habitPanelRadius = 22.0;
const habitPanelMaxWidth = 640.0;

Color habitPanelBackgroundFor(BuildContext context) =>
    context.colors.isDark ? habitPanelBackground : context.colors.surface;
Color habitPanelBorderFor(BuildContext context) =>
    context.colors.isDark ? habitPanelBorder : context.colors.borderGlass;
Color habitPanelAccentFor(BuildContext context) =>
    context.colors.usesOriginalDarkAccent
    ? habitPanelAccent
    : context.colors.primaryContainer;
Color habitPanelLabelFor(BuildContext context) =>
    context.colors.usesOriginalDarkAccent
    ? habitPanelLabel
    : context.colors.onSurfaceVariant;

BoxDecoration habitPanelCard(BuildContext context, {double radius = 16}) =>
    BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: context.colors.isDark
            ? const [Color(0xFF252121), Color(0xFF1B191A)]
            : [context.colors.surfaceContainerLow, context.colors.surface],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: habitPanelBorderFor(context)),
    );

class HabitIconBadge extends StatelessWidget {
  const HabitIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: .16),
          context.colors.surface,
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: .38)),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(
          icon,
          color: context.colors.readableAccent(color),
          size: size * 24 / 44,
        ),
      ),
    );
  }
}
