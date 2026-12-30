import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart' show Task, TaskStatus;

class ProjectCard extends StatefulWidget {
  const ProjectCard({
    super.key,
    required this.title,
    required this.description,
    required this.color,
    required this.project,
    required this.viewModel,
    required this.onEditRequested,
    this.dueDate,
    this.tasks,
    this.branchProgress,
    this.onOpen,
    this.selected = false,
    this.onCreateTaskRequested,
  });

  final String title;
  final String description;
  final Color color;
  final Project project;
  final ProjectsViewModel viewModel;
  final VoidCallback onEditRequested;
  final DateTime? dueDate;
  final List<Task>? tasks;
  final ProjectProgress? branchProgress;
  final VoidCallback? onOpen;
  final bool selected;
  final VoidCallback? onCreateTaskRequested;

  @override
  State<ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<ProjectCard> {
  bool _hovered = false;
  bool _expanded = false;
  Stream<List<Task>>? _tasks;

  @override
  void initState() {
    super.initState();
    _connectTasks();
  }

  void _connectTasks() {
    _tasks = widget.tasks == null
        ? widget.viewModel.watchTaskByProject(widget.project.id)
        : null;
  }

  @override
  void didUpdateWidget(covariant ProjectCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.id != widget.project.id ||
        oldWidget.viewModel != widget.viewModel ||
        (oldWidget.tasks == null) != (widget.tasks == null)) {
      _connectTasks();
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.projectChangeError)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tasks != null) return _buildCard(widget.tasks!);
    return StreamBuilder<List<Task>>(
      stream: _tasks,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.l10n.projectTaskListError),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _buildCard(snapshot.data!);
      },
    );
  }

  Widget _buildCard(List<Task> tasks) {
    final done =
        widget.branchProgress?.completed ??
        tasks.where((task) => task.isCompleted).length;
    final total = widget.branchProgress?.total ?? tasks.length;
    final progress = total == 0 ? 0.0 : done / total;
    final archived = widget.project.isArchived;
    final completed = total > 0 && done == total;
    final status = archived
        ? context.l10n.projectArchived
        : completed
        ? context.l10n.projectCompleted
        : context.l10n.projectActive;
    final statusColor = archived
        ? context.colors.onSurfaceVariant
        : completed
        ? context.colors.primary
        : context.colors.secondary;
    final highlighted = _hovered || _expanded || widget.selected;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        selected: widget.selected,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: highlighted
                    ? [
                        context.colors.surfaceContainerHigh,
                        context.colors.surfaceContainerLow,
                      ]
                    : [
                        context.colors.surfaceBright,
                        context.colors.surfaceContainerLow,
                      ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: highlighted
                    ? context.colors.primaryContainer
                    : context.colors.borderGlass,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: highlighted
                      ? context.colors.primaryContainer.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.12),
                  blurRadius: highlighted ? 20 : 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 278),
              child: InkWell(
                onTap: widget.onOpen,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _cardContent(
                    tasks,
                    done,
                    total,
                    progress,
                    status,
                    statusColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardContent(
    List<Task> tasks,
    int done,
    int total,
    double progress,
    String status,
    Color statusColor,
  ) {
    final theme = Theme.of(context);
    final archived = widget.project.isArchived;
    final tags = tasks
        .expand((task) => task.tags)
        .map((tag) => tag.name)
        .toSet()
        .take(3);
    final secondary = context.colors.onSurfaceVariant;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: widget.color.withValues(alpha: 0.12)),
              ),
              child: Icon(
                Icons.folder_outlined,
                color: context.colors.isDark
                    ? Color.lerp(widget.color, Colors.white, 0.35)
                    : context.colors.readableAccent(widget.color),
                size: 27,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                widget.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor.withValues(alpha: 0.10)),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
            SizedBox(
              width: 32,
              child: PopupMenuButton<String>(
                tooltip: context.l10n.projectActions,
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: secondary,
                  size: 23,
                ),
                onSelected: (value) {
                  if (value == 'createTask') {
                    widget.onCreateTaskRequested?.call();
                  } else if (value == 'edit') {
                    widget.onEditRequested();
                  } else if (value == 'archive') {
                    _perform(
                      () => widget.viewModel.updateProject(
                        widget.project.copyWith(isArchived: !archived),
                      ),
                    );
                  } else if (value == 'delete') {
                    _perform(
                      () => widget.viewModel.deleteProject(widget.project.id),
                    );
                  }
                },
                itemBuilder: (_) => [
                  if (widget.onCreateTaskRequested != null)
                    PopupMenuItem(
                      value: 'createTask',
                      child: Text(context.l10n.addTask),
                    ),
                  PopupMenuItem(value: 'edit', child: Text(context.l10n.edit)),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(
                      archived
                          ? context.l10n.restoreProject
                          : context.l10n.archiveProject,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(context.l10n.delete),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          widget.description.isEmpty
              ? context.l10n.addProjectDescription
              : widget.description,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 14, height: 1.55, color: secondary),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Text(
              '${(progress * 100).round()}%',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.colors.onSurface,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap:
                      widget.onOpen ??
                      (tasks.isEmpty
                          ? null
                          : () => setState(() => _expanded = !_expanded)),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            total == 0
                                ? context.l10n.noTasks
                                : context.l10n.projectTaskCount(done, total),
                            style: TextStyle(fontSize: 13, color: secondary),
                          ),
                        ),
                        if (total > 0 && widget.onOpen == null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            _expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 18,
                            color: secondary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            color: context.colors.primary,
            backgroundColor: context.colors.neutralInk.withValues(alpha: 0.09),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 17, color: secondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.dueDate == null
                    ? context.l10n.noProjectDeadline
                    : context.l10n.dueBefore(
                        MaterialLocalizations.of(
                          context,
                        ).formatCompactDate(widget.dueDate!),
                      ),
                style: TextStyle(fontSize: 12, color: secondary),
              ),
            ),
          ],
        ),
        if ((widget.branchProgress?.subprojects ?? 0) > 0) ...[
          const SizedBox(height: 8),
          Text(
            context.l10n.projectSubprojectCount(
              widget.branchProgress!.subprojects,
            ),
            style: TextStyle(fontSize: 12, color: secondary),
          ),
        ],
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: tags
                .map(
                  (tag) => Container(
                    constraints: const BoxConstraints(maxWidth: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.neutralInk.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: context.colors.neutralInk.withValues(
                          alpha: 0.04,
                        ),
                      ),
                    ),
                    child: Text(
                      tag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: secondary),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (_expanded) ...[
          const SizedBox(height: 16),
          Divider(color: context.colors.borderGlass),
          for (final task in tasks)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: context.colors.primaryContainer,
              value: task.isCompleted,
              onChanged: (_) => _perform(
                () => widget.viewModel.setTaskStatus(
                  task.id,
                  task.isCompleted ? TaskStatus.open : TaskStatus.done,
                ),
              ),
              title: Text(
                task.title,
                style: TextStyle(
                  fontSize: 13,
                  color: secondary,
                  decoration: task.isCompleted
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
