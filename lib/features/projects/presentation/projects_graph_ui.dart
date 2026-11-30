import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:projects_plugin/projects_plugin.dart';
import 'package:graph_api/graph_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/graph_edit_fields.dart';
import 'package:life_os/core/ui/graph_task_progress.dart';

const projectGraphComponent = GraphNodeComponentSpec(
  kind: 'project',
  label: 'ПРОЕКТ',
  icon: Icons.folder_rounded,
  size: Size(180, 100),
  editTitle: 'Редактировать проект',
  createTitle: 'Добавить проект',
  details: _projectDetails,
  editFields: _projectFields,
);

Widget _projectFields(
  BuildContext context,
  Map<String, Object?> attributes,
  ValueChanged<Map<String, Object?>> onChanged,
) => GraphNodeEditLayout.maybeOf(context) == null
    ? const SizedBox.shrink()
    : Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          GraphEditDateField(
            label: context.l10n.taskDueDate,
            value: attributes['dueDate'] as DateTime?,
            onChanged: (date) => onChanged({'dueDate': date}),
          ),
          graphEditSelect(
            label: context.l10n.projectState,
            value: attributes['isArchived'] == true,
            options: {
              false: context.l10n.projectActive,
              true: context.l10n.projectArchived,
            },
            onChanged: (value) => onChanged({'isArchived': value}),
          ),
        ],
      );

Widget? _projectDetails(
  BuildContext context,
  GraphNodeData node,
  GraphNodeInteraction state,
) {
  final date = node.attributes['dueDate'];
  final deadline = date is DateTime
      ? GraphNodeMetaChip(
          icon: Icons.calendar_today_outlined,
          label: context.l10n.dueBefore(
            MaterialLocalizations.of(context).formatCompactDate(date.toLocal()),
          ),
        )
      : null;
  final progress = state.descendantProgress;
  if (progress == null || progress.total == 0) return deadline;

  final completion = GraphTaskProgress(
    progress: progress,
    color: graphColor(node.color, fallback: state.accent),
    showPercentage: true,
  );
  if (deadline == null) return completion;

  return Row(
    spacing: AppSpacing.xs,
    children: [
      Expanded(child: completion),
      Expanded(child: deadline),
    ],
  );
}

GraphNodeEditor projectsGraphEditor() => graphNodeEditor(projectGraphComponent);
List<GraphChildAction> projectsGraphChildActions() => projectsChildActions(
  (_, actions) => graphChildForm(projectGraphComponent, actions),
);
