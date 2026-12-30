import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/graph_edit_fields.dart';
import 'package:life_os/core/ui/pill_switcher.dart';
import 'task_status_visuals.dart';
import 'graph_task_schedule_fields.dart';

GraphNodeComponentSpec taskGraphComponent({
  bool subtask = false,
  Future<void> Function(String, TaskStatus)? setStatus,
  ProjectsQueries? projects,
  Widget? sequence,
}) => GraphNodeComponentSpec(
  kind: subtask ? 'subTask' : 'task',
  label: subtask ? 'ПОДЗАДАЧА' : 'ЗАДАЧА',
  icon: Icons.task_alt_rounded,
  size: const Size(160, 120),
  editTitle: subtask ? 'Редактировать подзадачу' : 'Редактировать задачу',
  createTitle: subtask ? 'Добавить Подзадачу' : 'Добавить задачу',
  editColor: false,
  descriptionForEdit: (node) =>
      node.attributes['taskDescription'] as String? ?? node.subtitle,
  createColor: subtask,
  createDescription: subtask,
  badge: _statusBadge,
  details: _taskDuration,
  leading: setStatus == null
      ? null
      : (_, node, state) => _GraphTaskCheckbox(
          completed: node.attributes['taskStatus'] == TaskStatus.done.name,
          accent: graphColor(node.color, fallback: state.accent),
          setStatus: (status) => setStatus(node.id, status),
        ),
  editFields: (context, attributes, onChanged) =>
      GraphNodeEditLayout.maybeOf(context) == null
      ? _statusFields(context, attributes, onChanged)
      : _TaskCanvasFields(
          attributes: attributes,
          onChanged: onChanged,
          projects: subtask ? null : projects,
          sequence: sequence,
        ),
  validateLocalizedEdit: _validateSchedule,
  createFields: subtask
      ? null
      : (_, _, onChanged) => GraphTaskScheduleFields(onChanged: onChanged),
);

String _statusLabel(BuildContext context, TaskStatus status) =>
    switch (status) {
      TaskStatus.done => context.l10n.graphTaskDone,
      TaskStatus.inProgress => context.l10n.taskStatusInProgress,
      TaskStatus.notStarted => context.l10n.graphTaskNotStarted,
      TaskStatus.open => context.l10n.graphTaskOpen,
    };

String? _validateSchedule(
  BuildContext context,
  GraphNodeData original,
  GraphNodeData updated,
) {
  final start = updated.attributes['startsAt'] as DateTime?;
  final end = updated.attributes['endsAt'] as DateTime?;
  if ((start != original.attributes['startsAt'] ||
          end != original.attributes['endsAt']) &&
      start != null &&
      end != null &&
      end.isBefore(start)) {
    return context.l10n.invalidTaskSchedule;
  }
  return null;
}

class _TaskCanvasFields extends StatelessWidget {
  const _TaskCanvasFields({
    required this.attributes,
    required this.onChanged,
    this.projects,
    this.sequence,
  });

  final Map<String, Object?> attributes;
  final ValueChanged<Map<String, Object?>> onChanged;
  final ProjectsQueries? projects;
  final Widget? sequence;

  @override
  Widget build(BuildContext context) {
    final priority = attributes['priority'] as int? ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xs,
          children: [
            Text(context.l10n.taskStatus, style: context.typography.bodySm),
            _taskStatusSwitcher(context, attributes, onChanged),
          ],
        ),
        graphEditSelect(
          label: context.l10n.priority,
          value: priority,
          options: {
            0: context.l10n.priorityLow,
            1: context.l10n.priorityNormal,
            2: context.l10n.priorityHigh,
            if (priority < 0 || priority > 2) priority: '$priority',
          },
          onChanged: (value) => onChanged({'priority': value}),
        ),
        if (projects case final queries?)
          _TaskProjectField(
            queries: queries,
            value: attributes['projectId'] as String?,
            onChanged: (id) => onChanged({'projectId': id}),
          ),
        ?sequence,
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            context.l10n.planning,
            style: context.typography.bodyMd.copyWith(
              color: context.colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        for (final (key, label, withTime) in [
          ('startsAt', context.l10n.taskStartsAt, true),
          ('endsAt', context.l10n.taskEndsAt, true),
          ('dueDate', context.l10n.taskDueDate, false),
        ])
          GraphEditDateField(
            label: label,
            value: attributes[key] as DateTime?,
            onChanged: (value) => onChanged({key: value}),
            withTime: withTime,
          ),
      ],
    );
  }
}

class _TaskProjectField extends StatefulWidget {
  const _TaskProjectField({
    required this.queries,
    required this.value,
    required this.onChanged,
  });

  final ProjectsQueries queries;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<_TaskProjectField> createState() => _TaskProjectFieldState();
}

class _TaskProjectFieldState extends State<_TaskProjectField> {
  late final _projects = widget.queries.watchAllProjects();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Project>>(
    stream: _projects,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Text(
          context.l10n.projectLoadError,
          style: context.typography.bodySm,
        );
      }
      if (!snapshot.hasData) {
        return LinearProgressIndicator(
          semanticsLabel: context.l10n.loadingProjects,
        );
      }
      final options = {
        '': context.l10n.noProject,
        for (final project in snapshot.data!)
          if (!project.isArchived || project.id == widget.value)
            project.id: project.name,
      };
      final selected = widget.value ?? '';
      options.putIfAbsent(selected, () => context.l10n.unavailableProject);
      return graphEditSelect(
        label: context.l10n.graphProject,
        value: selected,
        options: options,
        onChanged: (id) => widget.onChanged(id.isEmpty ? null : id),
      );
    },
  );
}

Widget? _statusBadge(BuildContext context, GraphNodeData node) {
  final value = node.attributes['taskStatus'];
  if (value is! String) return null;
  final status = taskStatusFromStorage(value);
  return GraphNodeMetaChip(
    label: _statusLabel(context, status),
    accent: status.color,
  );
}

class _GraphTaskCheckbox extends StatefulWidget implements GraphCardPaintValue {
  @override
  Future<void> Function() get graphPaintTap =>
      () => setStatus(completed ? TaskStatus.inProgress : TaskStatus.done);
  @override
  String get graphPaintText => '';
  @override
  IconData get graphPaintIcon =>
      completed ? Icons.check_box : Icons.check_box_outline_blank;
  @override
  double? get graphPaintProgress => null;
  @override
  Color get graphPaintColor => accent;
  const _GraphTaskCheckbox({
    required this.completed,
    required this.accent,
    required this.setStatus,
  });

  final bool completed;
  final Color accent;
  final Future<void> Function(TaskStatus) setStatus;

  @override
  State<_GraphTaskCheckbox> createState() => _GraphTaskCheckboxState();
}

class _GraphTaskCheckboxState extends State<_GraphTaskCheckbox> {
  bool _saving = false;

  Future<void> _setCompleted(bool? checked) async {
    if (_saving || checked == null) return;
    setState(() => _saving = true);
    try {
      await widget.setStatus(checked ? TaskStatus.done : TaskStatus.inProgress);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.graphTaskStatusError)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.completed
        ? context.l10n.reopenTask
        : context.l10n.graphMarkTaskDone;
    final palette = GraphComponentPalette.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: SizedBox(
        width: 24,
        height: 28,
        child: Checkbox(
          value: widget.completed,
          onChanged: _saving ? null : _setCompleted,
          semanticLabel: label,
          //shape: const CircleBorder(),
          //side: BorderSide(color: widget.accent, width: 1.7),
          //activeColor: widget.accent,
          checkColor: palette.surfaceDim,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

Widget? _taskDuration(
  BuildContext context,
  GraphNodeData node,
  GraphNodeInteraction state,
) {
  final minutes = node.attributes['durationMinutes'];
  if (minutes is! int || minutes <= 0) return null;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  final label = [
    if (hours > 0) context.l10n.graphDurationHours(hours),
    if (rest > 0) context.l10n.graphDurationMinutes(rest),
  ].join(' ');
  return GraphNodeMetaChip(icon: Icons.schedule_outlined, label: label);
}

Widget _statusFields(
  BuildContext context,
  Map<String, Object?> attributes,
  ValueChanged<Map<String, Object?>> onChanged,
) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    const SizedBox(height: 12),
    Text(
      context.l10n.taskStatus,
      style: TextStyle(color: context.colors.onSurface),
    ),
    const SizedBox(height: 8),
    _taskStatusSwitcher(context, attributes, onChanged),
  ],
);

Widget _taskStatusSwitcher(
  BuildContext context,
  Map<String, Object?> attributes,
  ValueChanged<Map<String, Object?>> onChanged,
) {
  final value = attributes['taskStatus'];
  final status = value is String
      ? taskStatusFromStorage(value)
      : TaskStatus.open;
  return PillSwitcher(
    options: [
      for (final option in TaskStatus.values)
        Semantics(
          selected: option == status,
          child: Tooltip(
            message: _statusLabel(context, option),
            child: Icon(
              option.icon,
              size: 20,
              color: option == status
                  ? context.colors.surfaceDim
                  : context.colors.onSurface,
            ),
          ),
        ),
    ],
    colors: [for (final option in TaskStatus.values) option.color],
    onSelectionChanged: (index) =>
        onChanged({'taskStatus': TaskStatus.values[index].name}),
    selectedIndex: status.index,
  );
}
