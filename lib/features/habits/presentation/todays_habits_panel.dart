import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:habits_plugin/habits_logic.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/features/habits/presentation/widgets/habit_card.dart';
import 'package:habits_api/habits_api.dart' show formatDateKey;
import 'package:habits_plugin/habits_panels.dart'
    show habitColorFor, habitIconFor;
import 'package:life_os/core/ui/pulse_style.dart';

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
    this.backgroundColor,
    this.dashboard = false,
  });

  final HabitsViewModel viewModel;

  /// Открывает карту выполненных дней (коллапсируемую шторку).
  final VoidCallback onOpenCalendar;
  final VoidCallback? onEditHabits;
  final bool expand;
  final Color? backgroundColor;
  final bool dashboard;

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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => _panel(
      context,
      showWeek:
          widget.dashboard &&
          bounds.maxWidth >= 450 &&
          MediaQuery.textScalerOf(context).scale(14) < 20,
    ),
  );

  Widget _panel(BuildContext context, {required bool showWeek}) {
    final list = ColoredBox(
      color: widget.dashboard
          ? Colors.transparent
          : widget.backgroundColor ?? context.colors.surfaceDim,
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
                      style: TextStyle(
                        color: context.colors.mutedInk(0x62),
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }
              if (showWeek) return _habitWeek(context, todayItems);
              return ListView.separated(
                primary: widget.dashboard ? false : null,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: todayItems.length,
                shrinkWrap: !widget.expand,
                physics: widget.expand
                    ? null
                    : const NeverScrollableScrollPhysics(),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = todayItems[index];
                  void toggle() => widget.viewModel.toggleHabit(
                    item.habit,
                    widget.viewModel.selectedDate,
                  );
                  return HabitCard(
                    item: item,
                    onTap: widget.dashboard ? toggle : null,
                    onToggle: toggle,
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
    );

    return Column(
      children: [
        if (widget.dashboard)
          PulsePanelHeader(
            icon: Icons.task_alt_rounded,
            title: context.l10n.habits,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.l10n.habitMap,
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: widget.onOpenCalendar,
                ),
                if (widget.onEditHabits != null)
                  IconButton(
                    tooltip: context.l10n.editHabits,
                    icon: const Icon(Icons.more_horiz),
                    onPressed: widget.onEditHabits,
                  ),
              ],
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              const SizedBox(width: AppMargins.md),

              if (widget.onEditHabits != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  style: context.buttons.menuButtonStyle(),
                  icon: Icon(
                    Icons.edit_outlined,
                    color: context.colors.neutralInk,
                  ),
                  tooltip: context.l10n.editHabits,
                  onPressed: widget.onEditHabits,
                ),
              Expanded(
                child: Text(
                  context.l10n.habits,
                  style: context.typography.headlineLg,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              IconButton(
                visualDensity: VisualDensity.compact,
                style: context.buttons.menuButtonStyle(),
                icon: Icon(
                  Icons.calendar_month,
                  color: context.colors.neutralInk,
                ),
                tooltip: context.l10n.habitMap,
                onPressed: widget.onOpenCalendar,
              ),
              const SizedBox(width: AppMargins.md),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        if (widget.expand) Flexible(child: list) else list,
      ],
    );
  }

  Widget _habitWeek(BuildContext context, List<HabitWithEntry> items) {
    final end = widget.viewModel.selectedDate;
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(end.year, end.month, end.day - i),
    ];
    final formatter = context.dateFormat('E');
    return ListView.separated(
      primary: false,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Row(
            children: [
              const Spacer(),
              for (final day in days)
                SizedBox(
                  width: 31,
                  child: Text(
                    formatter.format(day).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(width: 62),
            ],
          );
        }
        final item = items[index - 1];
        final habit = item.habit;
        void toggle() => widget.viewModel.toggleHabit(habit, end);
        final completed = widget.viewModel.completedDateKeysOf(habit.id);
        final accent = habitColorFor(habit.colorHex);
        final planned = days
            .where(
              (day) =>
                  habit.schedule.isScheduledOn(day) &&
                  habit.schedule.isActiveOn(day, createdAt: habit.createdAt),
            )
            .toList();
        final done = planned
            .where((day) => completed.contains(formatDateKey(day)))
            .length;
        final fraction = planned.isEmpty ? 0.0 : done / planned.length;
        final progressLabel = '${(fraction * 100).round()}%';
        return Container(
          padding: const EdgeInsetsDirectional.only(start: 6),
          decoration: PulseStyle.surfaceFor(context.colors, radius: 9),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: Semantics(
                    toggled: item.isCompleted,
                    child: InkWell(
                      onTap: toggle,
                      borderRadius: BorderRadius.circular(7),
                      child: SizedBox(
                        height: 36,
                        child: Row(
                          spacing: 8,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .17),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Icon(
                                habitIconFor(habit.icon),
                                color: accent,
                                size: 15,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                habit.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              for (final day in days)
                SizedBox(
                  width: 31,
                  height: 36,
                  child: Semantics(
                    label: context.dateFormat('yMMMd').format(day),
                    toggled: completed.contains(formatDateKey(day)),
                    child: InkWell(
                      onTap: () => widget.viewModel.toggleHabit(habit, day),
                      onSecondaryTap: DateUtils.isSameDay(day, end)
                          ? () => widget.viewModel.skipHabit(habit, end)
                          : null,
                      borderRadius: BorderRadius.circular(6),
                      child: Center(
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: completed.contains(formatDateKey(day))
                                ? const Color(0xFF608A63)
                                : planned.contains(day)
                                ? context.colors.surfaceBright
                                : Colors.transparent,
                            border: Border.all(
                              color: context.colors.surfaceContainerHigh,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: DateUtils.isSameDay(day, end) && item.isSkipped
                              ? Icon(
                                  Icons.remove,
                                  size: 12,
                                  color: context.colors.onSurfaceVariant,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 62,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 5,
                  children: [
                    SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(
                        value: fraction,
                        strokeWidth: 2,
                        color: context.colors.primary,
                        backgroundColor: context.colors.surfaceContainerHigh,
                        semanticsLabel: progressLabel,
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          progressLabel,
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
