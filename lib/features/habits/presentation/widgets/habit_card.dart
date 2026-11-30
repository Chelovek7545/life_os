import 'package:life_os/l10n/l10n.dart';
import '../habit_labels.dart';
import 'package:habits_plugin/habits_logic.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:habits_plugin/habits_panels.dart'
    show habitIconFor, habitColorFor, HabitTimePresentation;

class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onSkip,
    this.onTap,
    this.onDelete,
  });

  final HabitWithEntry item;
  final VoidCallback onToggle;
  final VoidCallback onSkip;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final habit = item.habit;
    final l10n = context.l10n;
    final typeLabel = habitTypeLabel(context, habit.type.kind);
    final time = habit.type.time?.toTimeOfDay().format(context);
    final accent = habitColorFor(habit.colorHex);

    return GlassPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      borderRadius: AppRadius.xl,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        onTap: onTap,
        onLongPress: onDelete,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Icon(habitIconFor(habit.icon), color: accent, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.title,
                    style: AppTypography.bodyMd.copyWith(
                      color: item.isCompleted
                          ? AppColors.onSurfaceVariant
                          : AppColors.onSurface,
                      fontWeight: FontWeight.w600,
                      decoration: item.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time == null ? typeLabel : '$typeLabel · $time',
                    style: AppTypography.codeLabel.copyWith(fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            habitScheduleLabel(context, habit.schedule),
                            style: AppTypography.codeLabel.copyWith(
                              fontSize: 10,
                              color: AppColors.onSurfaceVariant.withValues(
                                alpha: 0.7,
                              ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (item.streak.hasCurrent) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Icon(
                          Icons.local_fire_department,
                          size: 14,
                          color: item.streak.current >= 7
                              ? const Color(0xFFFFB300)
                              : AppColors.primaryContainer,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${item.streak.current}',
                          style: AppTypography.codeLabel.copyWith(
                            fontSize: 12,
                            color: item.streak.current >= 7
                                ? const Color(0xFFFFB300)
                                : AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              tooltip: item.isSkipped ? l10n.habitUndoSkip : l10n.habitSkip,
              // Всегда активна: повторный тап снимает пропуск.
              onPressed: onSkip,
              icon: Icon(
                Icons.block_rounded,
                size: 18,
                color: item.isSkipped
                    ? AppColors.onSurfaceVariant
                    : AppColors.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
            IconButton(
              tooltip: item.isCompleted ? l10n.habitUndoDone : l10n.habitDone,
              onPressed: onToggle,
              icon: Icon(
                item.isCompleted
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                color: item.isCompleted ? accent : AppColors.onSurfaceVariant,
                size: 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
