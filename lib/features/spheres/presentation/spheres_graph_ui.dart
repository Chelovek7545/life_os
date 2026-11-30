import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:graph_api/graph_api.dart';

const sphereGraphComponent = GraphNodeComponentSpec(
  kind: 'sphere',
  label: 'СФЕРА',
  icon: Icons.public_rounded,
  size: Size(140, 140),
  round: true,
  descriptionForEdit: _sphereDescription,
  editTitle: 'Редактировать сферу',
  createTitle: 'Добавить ',
  details: _sphereTaskCount,
);

String? _sphereDescription(GraphNodeData _) => null;

Widget? _sphereTaskCount(
  BuildContext context,
  GraphNodeData node,
  GraphNodeInteraction state,
) {
  final count = state.descendantProgress?.total;
  if (count == null) return null;
  return Text(
    context.l10n.graphTaskCount(count),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: GraphComponentPalette.of(context).onSurfaceVariant,
      fontSize: 11,
    ),
  );
}

GraphNodeEditor spheresGraphEditor() => graphNodeEditor(sphereGraphComponent);
