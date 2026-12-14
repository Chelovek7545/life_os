import 'package:flutter/material.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulseScreenViewModel;
import 'package:spheres_api/spheres_api.dart';

import 'annual_focus_editor.dart';

class AnnualFocusPanel extends StatelessWidget {
  const AnnualFocusPanel({
    super.key,
    required this.viewModel,
    required this.currentYear,
    required this.year,
    required this.horizontal,
    required this.onYearChanged,
  });

  final PulseScreenViewModel viewModel;
  final int currentYear;
  final int year;
  final bool horizontal;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: SettingsService.annualFocus,
    builder: (context, plans, _) => StreamBuilder<List<Goal>>(
      stream: viewModel.goalsStream,
      initialData: viewModel.goals,
      builder: (context, goals) {
        final ids = plans[year] ?? const <String>[];
        final goalsById = {
          for (final goal in goals.data ?? const <Goal>[]) goal.id: goal,
        };
        final selected = ids.map((id) => goalsById[id]).nonNulls.toList();
        final years = {
          currentYear,
          currentYear + 1,
          year,
          ...plans.keys,
        }.toList()..sort();
        final l10n = context.l10n;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.annualFocus,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        PopupMenuButton<int>(
                          tooltip: l10n.annualFocusSelectYear,
                          initialValue: year,
                          onSelected: onYearChanged,
                          itemBuilder: (context) => [
                            for (final option in years)
                              PopupMenuItem(
                                value: option,
                                child: Text('$option'),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('$year'),
                                const Icon(Icons.arrow_drop_down, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => AnnualFocusEditor(
                          year: year,
                          goalIds: ids,
                          viewModel: viewModel,
                        ),
                      ),
                      child: Text(
                        selected.isEmpty
                            ? l10n.annualFocusChooseGoals
                            : l10n.edit,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              if (selected.isNotEmpty)
                StreamBuilder<List<Sphere>>(
                  stream: viewModel.spheresStream,
                  initialData: viewModel.spheres,
                  builder: (context, spheres) {
                    final names = {
                      for (final sphere in spheres.data ?? const <Sphere>[])
                        sphere.id: sphere.name,
                    };
                    final cards = [
                      for (final goal in selected)
                        _GoalCard(goal: goal, sphereName: names[goal.sphereId]),
                    ];
                    if (horizontal) {
                      return Row(
                        spacing: AppSpacing.sm,
                        children: [
                          for (
                            var i = 0;
                            i < SettingsService.annualFocusLimit;
                            i++
                          )
                            Expanded(
                              child: i < cards.length
                                  ? cards[i]
                                  : const SizedBox(),
                            ),
                        ],
                      );
                    }
                    return Column(
                      spacing: AppSpacing.xs,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: cards,
                    );
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.sphereName});

  final Goal goal;
  final String? sphereName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    final sphere = sphereName;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.borderGlass),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: () => _showGoal(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.circle, size: 8, color: parseHexColor(goal.color)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (sphere != null)
                      Text(
                        sphere,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showGoal(BuildContext context) {
    final due = goal.dueDate;
    final details = [
      if (sphereName case final String sphere) sphere,
      if (due != null)
        context.l10n.dueBefore(context.dateFormat('yMMMd').format(due)),
      if (goal.description.trim().isNotEmpty) goal.description,
    ];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(goal.name),
        scrollable: true,
        content: details.isEmpty ? null : SelectableText(details.join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.close),
          ),
        ],
      ),
    );
  }
}
