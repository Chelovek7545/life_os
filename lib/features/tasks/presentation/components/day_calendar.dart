import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';

class DateTimelineCard extends StatelessWidget {
  final bool isSelected;
  final bool isToday;
  final String day;
  final String weekday;
  final VoidCallback? onTap;

  const DateTimelineCard({
    super.key,
    this.isSelected = false,
    this.isToday = false,
    required this.day,
    this.onTap,
    required this.weekday,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    selected: isSelected,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: HeaderGlass(
        radius: 16,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 64,
          decoration: BoxDecoration(
            color: !isSelected ? context.colors.surfaceContainer.withValues(alpha: .76) : context.colors.primaryContainer,
            border: Border.all(
              color: isToday
                  ? context.colors.primaryContainer
                  : context.colors.borderGlass,
            ),
            borderRadius: BorderRadius.circular(16),
            // gradient: isSelected
            //     ? LinearGradient(
            //         begin: Alignment.topCenter,
            //         end: Alignment.bottomCenter,
            //         colors: [
            //           context.colors.isDark
            //               ? context.colors.primaryContainer
            //               : context.colors.accentFill,
            //           context.colors.primaryContainer,
            //         ],
            //       )
            //     : null,
          ),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  weekday,
                  style: TextStyle(
                    color: isSelected
                        ? (context.colors.isDark
                              ? Colors.black87
                              : context.colors.onAccentFill)
                        : (context.colors.isDark
                              ? context.colors.mutedInk(0x99)
                              : context.colors.onSurfaceVariant),
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    letterSpacing: .8,
                  ),
                ),
                Container(height: 4),
                Text(
                  day,
                  style: TextStyle(
                    color: isSelected
                        ? (context.colors.isDark
                              ? Colors.black
                              : context.colors.onAccentFill)
                        : context.colors.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
