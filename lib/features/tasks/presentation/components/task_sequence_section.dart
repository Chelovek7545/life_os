import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:projects_api/projects_api.dart';
import '../widgets/existing_task_picker_dialog.dart';

typedef OnTaskSequenceChange =
    Future<void> Function(
      String id,
      TaskSequenceDirection direction, {
      required String? oldTaskId,
      required String? newTaskId,
      String? newTaskTitle,
    });

class TaskSequenceSection extends StatefulWidget {
  const TaskSequenceSection({
    super.key,
    required this.taskId,
    required this.watchTasks,
    this.onSequenceChange,
    this.onOpenLinkedTask,
    this.projects,
  });

  final String taskId;
  final Stream<List<Task>> Function() watchTasks;
  final OnTaskSequenceChange? onSequenceChange;
  final Future<void> Function(String id)? onOpenLinkedTask;
  final Stream<List<Project>>? projects;

  @override
  State<TaskSequenceSection> createState() => _TaskSequenceSectionState();
}

class _TaskSequenceSectionState extends State<TaskSequenceSection> {
  late Stream<List<Task>> _tasks = widget.watchTasks();
  bool _removingSequenceLink = false;

  @override
  void didUpdateWidget(covariant TaskSequenceSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.watchTasks != widget.watchTasks) {
      _tasks = widget.watchTasks();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Task>>(
      stream: _tasks,
      builder: (context, snapshot) {
        final tasks = {
          for (final task in snapshot.data ?? const <Task>[]) task.id: task,
        };
        final task = tasks[widget.taskId];
        if (task == null) return const SizedBox.shrink();
        final successors = tasks.values
            .where(
              (candidate) => candidate.predecessorTaskIds.contains(task.id),
            )
            .toList();
        final predecessors = task.predecessorTaskIds;
        final canChange =
            widget.onSequenceChange != null && !_removingSequenceLink;

        Widget step(TaskSequenceDirection direction, String? linkedId) {
          final previous = direction == TaskSequenceDirection.previous;
          return _sequenceStep(
            icon: previous ? Icons.arrow_upward : Icons.arrow_downward,
            child: _sequenceField(
              previous ? context.l10n.taskPrevious : context.l10n.taskNext,
              tasks[linkedId]?.title,
              onPick: canChange
                  ? () => _pickSequenceTask(tasks, task, direction, linkedId)
                  : null,
              onRemove: canChange && linkedId != null
                  ? () => _removeSequenceLink(task.id, direction, linkedId)
                  : null,
              onOpen:
                  canChange &&
                      tasks[linkedId] != null &&
                      widget.onOpenLinkedTask != null
                  ? () => widget.onOpenLinkedTask!(linkedId!)
                  : null,
            ),
          );
        }

        return _sequenceCard(
          key: const ValueKey('task-editor.sequence'),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.link_rounded, color: context.colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.taskLinks, style: _sectionTitle),
                        Text(context.l10n.taskSequence, style: _secondaryText),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Stack(
                children: [
                  PositionedDirectional(
                    start: 11,
                    top: 24,
                    bottom: 24,
                    child: Container(
                      width: 1,
                      color: context.colors.primary.withValues(alpha: .44),
                    ),
                  ),
                  Column(
                    children: [
                      if (predecessors.isEmpty)
                        step(TaskSequenceDirection.previous, null)
                      else
                        for (final (index, predecessor) in predecessors.indexed)
                          Padding(
                            padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
                            child: step(
                              TaskSequenceDirection.previous,
                              predecessor,
                            ),
                          ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: _sequenceStep(
                          icon: Icons.circle,
                          current: true,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.colors.primary.withValues(
                                  alpha: .11,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Text(
                                  context.l10n.taskCurrent,
                                  style: TextStyle(
                                    color: context.colors.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (successors.isEmpty)
                        step(TaskSequenceDirection.next, null)
                      else
                        for (final (index, successor) in successors.indexed)
                          Padding(
                            padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
                            child: step(
                              TaskSequenceDirection.next,
                              successor.id,
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sequenceStep({
    required IconData icon,
    required Widget child,
    bool current = false,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: current
              ? context.colors.primary
              : (context.colors.isDark
                    ? const Color(0xFF503B33)
                    : context.colors.inputBorderGlass),
          child: Icon(
            icon,
            size: current ? 8 : 15,
            color: current ? context.colors.surface : context.colors.primary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: child),
      ],
    );
  }

  Widget _sequenceField(
    String label,
    String? title, {
    required VoidCallback? onPick,
    required VoidCallback? onRemove,
    required VoidCallback? onOpen,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.colors.borderGlass),
    );
    return Material(
      color: context.colors.surfaceBright,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onPick,
              onLongPress: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            title ?? context.l10n.taskNoLink,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _secondaryText,
                          ),
                        ],
                      ),
                    ),
                    if (widget.onSequenceChange != null)
                      Icon(
                        title == null
                            ? Icons.add_rounded
                            : Icons.swap_horiz_rounded,
                        color: context.colors.primary,
                        size: 20,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: context.l10n.taskUnlink,
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 18),
            ),
        ],
      ),
    );
  }

  Future<void> _removeSequenceLink(
    String id,
    TaskSequenceDirection direction,
    String linkedId,
  ) async {
    if (_removingSequenceLink) return;
    setState(() => _removingSequenceLink = true);
    try {
      await widget.onSequenceChange!(
        id,
        direction,
        oldTaskId: linkedId,
        newTaskId: null,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskUnlinkFailed)));
      }
    } finally {
      if (mounted) setState(() => _removingSequenceLink = false);
    }
  }

  void _pickSequenceTask(
    Map<String, Task> tasks,
    Task task,
    TaskSequenceDirection direction,
    String? oldTaskId,
  ) {
    final change = widget.onSequenceChange!;
    final previous = direction == TaskSequenceDirection.previous;
    final candidates =
        tasks.values.where((candidate) {
          if (candidate.id == task.id || candidate.id == oldTaskId) {
            return false;
          }
          final source = previous ? candidate : task;
          final target = previous ? task : candidate;
          return !target.predecessorTaskIds.contains(source.id) &&
              !wouldCreateSequenceCycle(
                source.id,
                target.id,
                (id) => tasks[id]?.predecessorTaskIds ?? const [],
              );
        }).toList()..sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );

    Future<void> apply(String? newTaskId, {String? newTaskTitle}) async {
      if (!mounted ||
          widget.taskId != task.id ||
          widget.onSequenceChange != change) {
        throw StateError('Редактор задачи закрыт.');
      }
      await change(
        task.id,
        direction,
        oldTaskId: oldTaskId,
        newTaskId: newTaskId,
        newTaskTitle: newTaskTitle,
      );
    }

    showDialog<void>(
      context: context,
      builder: (context) => ExistingTaskPickerDialog(
        title: previous ? context.l10n.taskPrevious : context.l10n.taskNext,
        tasks: candidates,
        projects: widget.projects,
        emptyText: context.l10n.taskNoLinkCandidates,
        errorText: context.l10n.taskLinkChangeFailed,
        onSelect: apply,
        onCreate: (title) => apply(null, newTaskTitle: title),
        onRemove: oldTaskId == null ? null : () => apply(null),
      ),
    );
  }

  TextStyle? get _sectionTitle => Theme.of(context).textTheme.titleMedium
      ?.copyWith(color: context.colors.onSurface, fontWeight: FontWeight.w700);

  TextStyle? get _secondaryText => Theme.of(context).textTheme.bodySmall
      ?.copyWith(color: context.colors.onSurface.withValues(alpha: .72));

  Widget _sequenceCard({required Key key, required Widget child}) => Container(
    key: key,
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          context.colors.surfaceBright,
          context.colors.surfaceContainerLow,
        ],
      ),
      borderRadius: BorderRadius.circular(AppRadius.xl),
      border: Border.all(color: context.colors.borderGlass),
    ),
    child: child,
  );
}
