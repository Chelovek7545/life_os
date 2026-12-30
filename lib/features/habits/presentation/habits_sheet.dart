import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/l10n/l10n.dart';
import 'habit_labels.dart';
import 'package:habits_plugin/habits_logic.dart';
import 'package:habits_api/habits_api.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:habits_plugin/habits_panels.dart'
    show habitIconFor, habitColorFor;
import 'package:life_os/features/habits/presentation/widgets/habit_edit_form.dart';
import 'package:life_os/features/habits/presentation/widgets/habit_panel_style.dart';

/// Окно со списком всех привычек.
///
/// По тапу на привычку открывается форма редактирования, кнопка «+» —
/// создание новой.
Future<void> showAllHabitsSheet({
  required BuildContext context,
  required HabitsViewModel viewModel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.9,
      child: _AllHabitsSheet(viewModel: viewModel),
    ),
  );
}

/// Форма создания/редактирования привычки в виде нижнего окна.
Future<void> showHabitEditSheet({
  required BuildContext context,
  required HabitsViewModel viewModel,
  Habit? habit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: habitPanelMaxWidth),
    builder: (context) => AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.94,
        child: HabitEditForm(
          initial: habit,
          onDelete: habit == null
              ? null
              : () async {
                  viewModel.editingHabit = habit;
                  await viewModel.deleteEditingHabit();
                  if (context.mounted) Navigator.of(context).pop();
                },
          onSave: (updated) async {
            viewModel.editingHabit = habit;
            await viewModel.saveDraft(updated);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    ),
  );
}

class _AllHabitsSheet extends StatelessWidget {
  const _AllHabitsSheet({required this.viewModel});

  final HabitsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: 0,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Text(
                  context.l10n.habits.toUpperCase(),
                  style: context.typography.codeLabel,
                ),
                const Spacer(),
                IconButton(
                  tooltip: context.l10n.newHabit,
                  icon: const Icon(Icons.add),
                  onPressed: () => showHabitEditSheet(
                    context: context,
                    viewModel: viewModel,
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<HabitsScreenState>(
              stream: viewModel.state,
              initialData: const HabitsLoading(),
              builder: (context, snapshot) {
                final state = snapshot.data ?? const HabitsLoading();
                return state.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_) =>
                      Center(child: Text(context.l10n.habitsLoadError)),
                  loaded: (items) {
                    if (items.isEmpty) {
                      return Center(
                        child: Text(
                          context.l10n.noHabits,
                          style: TextStyle(
                            color: context.colors.mutedInk(0x62),
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _HabitListTile(
                          item: item,
                          onTap: () {
                            viewModel.startEditing(item.habit);
                            showHabitEditSheet(
                              context: context,
                              viewModel: viewModel,
                              habit: item.habit,
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitListTile extends StatelessWidget {
  const _HabitListTile({required this.item, required this.onTap});

  final HabitWithEntry item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final habit = item.habit;
    final accent = habitColorFor(habit.colorHex);

    return Material(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: Icon(habitIconFor(habit.icon), color: accent, size: 18),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      habit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.onSurface,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      habitScheduleLabel(context, habit.schedule),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.edit_outlined,
                size: 16,
                color: context.colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
