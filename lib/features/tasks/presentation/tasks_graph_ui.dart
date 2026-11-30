import 'package:flutter/widgets.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:tasks_api/tasks_api.dart';
import 'widgets/existing_task_picker_dialog.dart';

GraphFormBuilder tasksGraphAttachForm(
  Stream<List<Task>> Function() watchTasks, {
  required bool subtask,
}) =>
    (_, actions) => StreamBuilder<List<Task>>(
      stream: watchTasks(),
      builder: (context, snapshot) => ExistingTaskPickerDialog(
        title: subtask
            ? context.l10n.taskAttachExistingSubtask
            : context.l10n.taskAttachExisting,
        emptyText: subtask
            ? context.l10n.taskNoSubtaskCandidates
            : context.l10n.taskNoUnassignedToAttach,
        tasks: (snapshot.data ?? const <Task>[])
            .where(
              (task) => subtask
                  ? task.id != actions.node.id && task.parentTaskId == null
                  : task.projectId == null && task.parentTaskId == null,
            )
            .toList(),
        onSelect: (id) => actions.attachNode(subtask ? 'subTask' : 'task', id),
      ),
    );
