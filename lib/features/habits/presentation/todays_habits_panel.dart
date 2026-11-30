import 'package:habits_plugin/habits_logic.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_button_styles.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/ui/app_scroll_behavior.dart';
import 'package:life_os/features/habits/presentation/widgets/habit_card.dart';

/// Сегодняшние привычки: панель для экрана Pulse.
///
/// Показывает только запланированные на сегодня и ещё активные привычки
/// с возможностью отметить выполненной или пропустить.
///
/// Модель принадлежит владельцу панели. Панель инициализирует её,
/// но не вызывает dispose.
class TodaysHabitsPanel extends StatefulWidget {
  const TodaysHabitsPanel({
    super.key,
    required this.viewModel,
    required this.onOpenCalendar,
    this.onEditHabits,
    this.expand = true,
    this.backgroundColor = AppColors.surfaceDim,
  });

  final HabitsViewModel viewModel;

  /// Открывает карту выполненных дней (коллапсируемую шторку).
  final VoidCallback onOpenCalendar;
  final VoidCallback? onEditHabits;
  final bool expand;
  final Color backgroundColor;

  @override
  State<TodaysHabitsPanel> createState() => _TodaysHabitsPanelState();
}

class _TodaysHabitsPanelState extends State<TodaysHabitsPanel> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.initialize();
  }

  @override
  Widget build(BuildContext context) {
    final list = ColoredBox(
      color: widget.backgroundColor,
      child: ScrollConfiguration(
        behavior: AppScrollBehavior(fadeColor: widget.backgroundColor),
        child: StreamBuilder<HabitsScreenState>(
          stream: widget.viewModel.state,
          initialData: const HabitsLoading(),
          builder: (context, snapshot) {
            final state = snapshot.data ?? const HabitsLoading();
            return state.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_) => Center(child: Text(context.l10n.habitsLoadError)),
              loaded: (items) {
                final todayItems = items
                    .where((item) => item.isScheduled && !item.isExpired)
                    .toList();
                if (todayItems.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text(
                        context.l10n.noHabitsToday,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: todayItems.length,
                  shrinkWrap: !widget.expand,
                  physics: widget.expand
                      ? null
                      : const NeverScrollableScrollPhysics(),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = todayItems[index];
                    return HabitCard(
                      item: item,
                      onToggle: () => widget.viewModel.toggleHabit(
                        item.habit,
                        widget.viewModel.selectedDate,
                      ),
                      onSkip: () => widget.viewModel.skipHabit(
                        item.habit,
                        widget.viewModel.selectedDate,
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: AppMargins.md),

            if (widget.onEditHabits != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                style: AppButtonStyles.menuButtonStyle(),
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
                tooltip: context.l10n.editHabits,
                onPressed: widget.onEditHabits,
              ),
            Expanded(
              child: Text(
                context.l10n.habits,
                style: AppTypography.headlineLg,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            IconButton(
              visualDensity: VisualDensity.compact,
              style: AppButtonStyles.menuButtonStyle(),
              icon: const Icon(Icons.calendar_month, color: Colors.white),
              tooltip: context.l10n.habitMap,
              onPressed: widget.onOpenCalendar,
            ),
            const SizedBox(width: AppMargins.md),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (widget.expand)
          Flexible(child: ClipRect(child: list))
        else
          ClipRect(child: list),
      ],
    );
  }
}
