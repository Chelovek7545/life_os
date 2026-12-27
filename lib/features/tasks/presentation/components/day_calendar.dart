import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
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
            color: AppColors.surfaceContainer.withValues(alpha: .76),
            border: Border.all(
              color: isToday
                  ? AppColors.primaryContainer
                  : AppColors.borderGlass,
            ),
            borderRadius: BorderRadius.circular(16),
            gradient: isSelected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFF7A27), AppColors.primaryContainer],
                  )
                : null,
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
                    color: isSelected ? Colors.black87 : Colors.white60,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    letterSpacing: .8,
                  ),
                ),
                Container(height: 4),
                Text(
                  day,
                  style: TextStyle(
                    color: isSelected ? Colors.black : AppColors.onSurface,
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
