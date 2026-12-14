import 'package:flutter/material.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulseScreenViewModel;
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart' show ProjectTree;
import 'package:rxdart/rxdart.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:tasks_api/tasks_api.dart';

import 'annual_focus_editor.dart';

const _panelColor = Color(0xFF1D1D1D);
const _cardColor = Color(0xFF242323);
const _borderColor = Color(0xFF383535);
const _textColor = Color(0xFFECE8E6);
const _mutedColor = Color(0xFFA8A09D);
const _accentColor = Color(0xFFE8AD95);
const _priorityColors = [_accentColor, Color(0xFFFF7B42), Color(0xFF88A981)];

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
        final headerButtonStyle = horizontal
            ? IconButton.styleFrom(
                minimumSize: const Size.square(36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null;
        void edit() => showDialog<void>(
          context: context,
          builder: (_) =>
              AnnualFocusEditor(year: year, goalIds: ids, viewModel: viewModel),
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _panelColor,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: _borderColor),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      const Icon(
                        Icons.track_changes_rounded,
                        color: _accentColor,
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.annualFocus,
                            style: AppTypography.bodyMd.copyWith(
                              color: _textColor,
                              fontSize: 18,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      PopupMenuButton<int>(
                        icon: const Icon(Icons.more_horiz_rounded),
                        iconColor: _mutedColor,
                        style: headerButtonStyle,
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
                      ),
                    ],
                  ),
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: Text(
                          selected.isEmpty
                              ? '$year'
                              : l10n.annualFocusSummary(year, selected.length),
                          style: AppTypography.bodySm.copyWith(
                            color: _mutedColor,
                          ),
                        ),
                      ),
                      if (selected.isEmpty)
                        Flexible(
                          child: TextButton(
                            onPressed: edit,
                            child: Text(
                              l10n.annualFocusChooseGoals,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: _mutedColor,
                          style: headerButtonStyle,
                          tooltip: l10n.edit,
                          onPressed: edit,
                        ),
                    ],
                  ),
                  if (selected.isNotEmpty)
                    _GoalCards(
                      viewModel: viewModel,
                      goals: selected,
                      horizontal: horizontal,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

typedef _GoalProgress = ({int completed, int total});

class _GoalCards extends StatefulWidget {
  const _GoalCards({
    required this.viewModel,
    required this.goals,
    required this.horizontal,
  });

  final PulseScreenViewModel viewModel;
  final List<Goal> goals;
  final bool horizontal;

  @override
  State<_GoalCards> createState() => _GoalCardsState();
}

class _GoalCardsState extends State<_GoalCards> {
  late Stream<_GoalCardData> _updates = _watch(widget.viewModel);

  @override
  void didUpdateWidget(covariant _GoalCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.viewModel != oldWidget.viewModel) {
      _updates = _watch(widget.viewModel);
    }
  }

  Stream<_GoalCardData> _watch(PulseScreenViewModel model) => Rx.combineLatest3(
    model.spheresStream,
    model.projectsStream,
    model.tasksStream,
    _GoalCardData.new,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<_GoalCardData>(
    stream: _updates,
    builder: (context, snapshot) {
      final model = widget.viewModel;
      final data =
          snapshot.data ??
          _GoalCardData(model.spheres, model.projects, model.tasks);
      final cards = [
        for (final (index, goal) in widget.goals.indexed)
          _GoalCard(
            key: ValueKey(goal.id),
            goal: goal,
            priority: index + 1,
            titleLines: widget.horizontal ? 1 : 2,
            sphereName: data.sphereNames[goal.sphereId],
            progress: data.progress[goal.id] ?? (completed: 0, total: 0),
          ),
      ];
      return widget.horizontal
          ? Row(
              spacing: AppSpacing.sm,
              children: [
                for (final card in cards) Expanded(key: card.key, child: card),
                for (
                  var i = cards.length;
                  i < SettingsService.annualFocusLimit;
                  i++
                )
                  const Spacer(),
              ],
            )
          : Column(
              spacing: AppSpacing.sm,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cards,
            );
    },
  );
}

class _GoalCardData {
  _GoalCardData(List<Sphere> spheres, List<Project> projects, List<Task> tasks)
    : sphereNames = {for (final sphere in spheres) sphere.id: sphere.name} {
    final tree = ProjectTree(projects, tasks);
    for (final root in tree.roots) {
      final goalId = tree.projects[root]!.goalId;
      if (goalId == null) continue;
      final branch = tree.progress(root);
      final previous = progress[goalId] ?? (completed: 0, total: 0);
      progress[goalId] = (
        completed: previous.completed + branch.completed,
        total: previous.total + branch.total,
      );
    }
  }

  final Map<String, String> sphereNames;
  final progress = <String, _GoalProgress>{};
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    super.key,
    required this.goal,
    required this.priority,
    required this.titleLines,
    required this.sphereName,
    required this.progress,
  });

  final Goal goal;
  final int priority;
  final int titleLines;
  final String? sphereName;
  final _GoalProgress progress;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(9));
    final rank = '$priority'.padLeft(2, '0');
    final sphere = sphereName?.toUpperCase();
    final fraction = progress.total == 0
        ? 0.0
        : progress.completed / progress.total;
    final percent = '${(fraction * 100).round()}%';
    return Material(
      color: _cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: _borderColor),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: () => _showGoal(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                sphere == null || sphere.isEmpty ? rank : '$rank  /  $sphere',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm.copyWith(
                  color: _accentColor,
                  fontSize: 11,
                  height: 1.2,
                  letterSpacing: .4,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                spacing: AppSpacing.sm,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      goal.name,
                      maxLines: titleLines,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMd.copyWith(
                        color: _textColor,
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Text(
                      percent,
                      style: AppTypography.bodySm.copyWith(
                        color: _accentColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: fraction,
                minHeight: 5,
                borderRadius: BorderRadius.circular(AppRadius.full),
                backgroundColor: _borderColor,
                color: _priorityColors[priority - 1],
                trackGap: 0,
                stopIndicatorRadius: 0,
                semanticsLabel: context.l10n.graphTaskProgress(
                  progress.completed,
                  progress.total,
                ),
                semanticsValue: percent,
              ),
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
