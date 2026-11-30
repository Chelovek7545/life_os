import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:goals_plugin/goals_plugin.dart' show goalsChildAction;
import 'package:graph_api/graph_api.dart';
import 'package:life_os/core/ui/graph_edit_fields.dart';
import 'package:life_os/core/ui/graph_task_progress.dart';

const goalGraphComponent = GraphNodeComponentSpec(
  kind: 'goal',
  label: 'ЦЕЛЬ',
  icon: Icons.flag_rounded,
  size: Size(180, 100),
  editTitle: 'Редактировать цель',
  createTitle: 'Добавить цель',
  details: _goalProgress,
  editFields: _goalFields,
);

Widget _goalFields(
  BuildContext context,
  Map<String, Object?> attributes,
  ValueChanged<Map<String, Object?>> onChanged,
) => GraphNodeEditLayout.maybeOf(context) == null
    ? const SizedBox.shrink()
    : GraphEditDateField(
        label: context.l10n.taskDueDate,
        value: attributes['dueDate'] as DateTime?,
        onChanged: (date) => onChanged({'dueDate': date}),
      );

Widget? _goalProgress(
  BuildContext context,
  GraphNodeData node,
  GraphNodeInteraction state,
) {
  final progress = state.descendantProgress;
  if (progress == null) return null;
  return GraphTaskProgress(
    progress: progress,
    color: graphColor(node.color, fallback: state.accent),
  );
}

GraphNodeEditor goalsGraphEditor() => graphNodeEditor(goalGraphComponent);
GraphChildAction goalsGraphChildAction() => goalsChildAction(
  (_, actions) => graphChildForm(goalGraphComponent, actions),
);
