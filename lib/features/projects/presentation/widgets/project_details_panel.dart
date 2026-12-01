import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/app_scroll_behavior.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart';

import 'project_tree_row.dart';
import 'project_task_menu.dart';

class ProjectDetailsPanel extends StatefulWidget {
  const ProjectDetailsPanel({
    super.key,
    required this.tree,
    required this.projectId,
    required this.onClose,
    required this.onEdit,
    required this.onOpenTask,
    required this.onTaskStatus,
    this.onCreateTask,
  });

  final ProjectTree tree;
  final String projectId;
  final VoidCallback onClose;
  final ValueChanged<Project> onEdit;
  final ValueChanged<Task> onOpenTask;
  final Future<void> Function(String, TaskStatus) onTaskStatus;
  final ValueChanged<TaskCreationRequest>? onCreateTask;

  @override
  State<ProjectDetailsPanel> createState() => _ProjectDetailsPanelState();
}

class _ProjectDetailsPanelState extends State<ProjectDetailsPanel> {
  int _tab = 0;
  late final _expanded = <String>{widget.projectId};
  final _collapsedTasks = <String>{};
  final _saving = <String>{};

  void _createTask(String projectId) {
    setState(() => _expanded.add(projectId));
    widget.onCreateTask?.call(TaskCreationRequest(projectId: projectId));
  }

  void _createSubtask(Task task) {
    setState(() => _collapsedTasks.remove(task.id));
    widget.onCreateTask?.call(
      TaskCreationRequest(
        projectId: widget.tree.projectForTask(task.id)?.id,
        parentTaskId: task.id,
      ),
    );
  }

  Widget _projectMenu(String id, Widget child) => ProjectTaskMenu(
    label: context.l10n.addTask,
    onCreate: widget.onCreateTask == null ? null : () => _createTask(id),
    child: child,
  );

  // Keep the tree's separators and controls inside an untransformed viewport.
  static const _scrollBehavior = AppScrollBehavior(
    fadeColor: AppColors.surface,
    stretchOverscroll: false,
  );

  void _toggle(String id) => setState(() {
    if (!_expanded.remove(id)) _expanded.add(id);
  });

  Future<void> _toggleTask(Task task) async {
    if (_saving.contains(task.id)) return;
    setState(() => _saving.add(task.id));
    try {
      await widget.onTaskStatus(
        task.id,
        task.isCompleted ? TaskStatus.open : TaskStatus.done,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.projectChangeError)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(task.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.tree.projects[widget.projectId]!;
    final progress = widget.tree.progress(project.id);
    final tabs = [
      context.l10n.projectStructure,
      context.l10n.tasks,
      context.l10n.projectDeadlines,
    ];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          key: const ValueKey('projects.details'),
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppColors.borderGlass),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final summaryContent = Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border(
                    bottom: BorderSide(color: AppColors.inputBorderGlass),
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer.withValues(
                              alpha: .12,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.folder_outlined,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            project.name,
                            style: AppTypography.headlineLgMobile.copyWith(
                              color: AppColors.onSurface,
                              fontSize: 20,
                              fontFamilyFallback: const ['Inter'],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.edit,
                          onPressed: () => widget.onEdit(project),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: context.l10n.close,
                          onPressed: widget.onClose,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    if (project.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        project.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: progress.fraction,
                            minHeight: 6,
                            color: AppColors.primaryContainer,
                            backgroundColor: AppColors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          '${(progress.fraction * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _metric(
                          Icons.check_box_outlined,
                          context.l10n.projectTaskCount(
                            progress.completed,
                            progress.total,
                          ),
                        ),
                        _metric(
                          Icons.account_tree_outlined,
                          context.l10n.projectSubprojectCount(
                            progress.subprojects,
                          ),
                        ),
                        if (project.dueDate != null)
                          _metric(
                            Icons.calendar_today_outlined,
                            context.l10n.dueBefore(
                              MaterialLocalizations.of(
                                context,
                              ).formatCompactDate(project.dueDate!),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
              final summary = _projectMenu(project.id, summaryContent);
              final tabBar = Container(
                key: const ValueKey('projects.details.tabs'),
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderGlass),
                ),
                child: Row(
                  children: [
                    for (var index = 0; index < tabs.length; index++)
                      Expanded(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 10,
                            ),
                            backgroundColor: _tab == index
                                ? AppColors.primaryContainer.withValues(
                                    alpha: .22,
                                  )
                                : Colors.transparent,
                            foregroundColor: _tab == index
                                ? AppColors.onSurface
                                : AppColors.onSurfaceVariant,
                            textStyle: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => setState(() => _tab = index),
                          child: Text(tabs[index], textAlign: TextAlign.center),
                        ),
                      ),
                  ],
                ),
              );
              if (constraints.maxHeight >= 700 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 21) {
                return Column(
                  children: [
                    summary,
                    tabBar,
                    Expanded(
                      child: CustomScrollView(
                        key: PageStorageKey(
                          'project.details.${project.id}.$_tab',
                        ),
                        primary: false,
                        scrollBehavior: _scrollBehavior,
                        slivers: [_content(project, constraints.maxWidth)],
                      ),
                    ),
                  ],
                );
              }
              return CustomScrollView(
                key: PageStorageKey('project.details.${project.id}.$_tab'),
                primary: false,
                scrollBehavior: _scrollBehavior,
                slivers: [
                  SliverToBoxAdapter(child: summary),
                  SliverToBoxAdapter(child: tabBar),
                  _content(project, constraints.maxWidth),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _content(Project project, double width) {
    final tree = widget.tree;
    final rows = <Widget Function()>[];
    if (_tab == 0) {
      final pending = <(Object, List<bool>)>[(project, const [])];
      while (pending.isNotEmpty) {
        final (node, branch) = pending.removeLast();
        final List<Object> children;
        if (node is Project) {
          final id = node.id;
          final expanded = _expanded.contains(id);
          final hasChildren =
              tree.childIds(id).isNotEmpty || tree.progress(id).total > 0;
          rows.add(
            () => _projectMenu(
              id,
              ProjectTreeRow(
                key: ValueKey('details.tree.$id'),
                project: node,
                progress: tree.progress(id),
                branch: branch,
                expanded: expanded,
                hasChildren: hasChildren,
                onToggle: () => _toggle(id),
                onOpen: hasChildren ? () => _toggle(id) : null,
              ),
            ),
          );
          children = expanded
              ? [
                  ...tree.rootTasks(id),
                  ...tree.childIds(id).map((id) => tree.projects[id]!),
                ]
              : const [];
        } else {
          final task = node as Task;
          rows.add(() => _taskRow(task, width, branch: branch));
          children = _collapsedTasks.contains(task.id)
              ? const []
              : tree
                    .taskChildIds(task.id)
                    .map((id) => tree.tasks[id]!)
                    .toList();
        }
        for (var index = children.length - 1; index >= 0; index--) {
          pending.add((
            children[index],
            [...branch, index < children.length - 1],
          ));
        }
      }
    } else if (_tab == 1) {
      for (final p in tree.branchProjects(project.id)) {
        for (final task in tree.ownTasks(p.id)) {
          rows.add(() => _taskRow(task, width, subtitle: p.name));
        }
      }
    } else {
      final deadlines =
          <(DateTime, Project?, Task?)>[
            for (final p in tree.branchProjects(project.id))
              if (p.dueDate != null) (p.dueDate!, p, null),
            for (final t in tree.branchTasks(project.id))
              if (t.dueDate != null) (t.dueDate!, null, t),
          ]..sort((a, b) {
            final aDone =
                a.$3?.isCompleted ?? tree.progress(a.$2!.id).isCompleted;
            final bDone =
                b.$3?.isCompleted ?? tree.progress(b.$2!.id).isCompleted;
            if (aDone != bDone) return aDone ? 1 : -1;
            return a.$1.compareTo(b.$1);
          });
      for (final (due, p, task) in deadlines) {
        rows.add(
          () => task != null
              ? _taskRow(
                  task,
                  width,
                  subtitle: tree.projectForTask(task.id)?.name,
                )
              : _projectMenu(
                  p!.id,
                  Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: const Icon(
                        Icons.folder_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(p.name),
                      subtitle: _deadline(
                        due,
                        completed: tree.progress(p.id).isCompleted,
                      ),
                      onTap: () => widget.onEdit(p),
                    ),
                  ),
                ),
        );
      }
    }
    if (rows.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text(
            _tab == 2 ? context.l10n.projectNoDeadlines : context.l10n.noTasks,
          ),
        ),
      );
    }
    return SliverPadding(
      padding: _tab == 0
          ? const EdgeInsets.only(bottom: 16)
          : const EdgeInsets.fromLTRB(16, 8, 16, 16),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (_, index) => rows[index](),
      ),
    );
  }

  Widget _taskRow(
    Task task,
    double width, {
    String? subtitle,
    List<bool> branch = const [],
  }) {
    final inTree = branch.isNotEmpty;
    final hasChildren = inTree && widget.tree.taskChildIds(task.id).isNotEmpty;
    final inlineDate =
        width >= 480 &&
        task.dueDate != null &&
        MediaQuery.textScalerOf(context).scale(14) <= 21;
    final row = ProjectTreeBranch(
      key: ValueKey('project.task.${task.id}'),
      branch: branch,
      width: width,
      divider: !inTree,
      rootIndent: inTree ? 32 : 0,
      expanded: !_collapsedTasks.contains(task.id),
      onToggle: hasChildren
          ? () => setState(() {
              if (!_collapsedTasks.remove(task.id)) {
                _collapsedTasks.add(task.id);
              }
            })
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Checkbox(
                  value: task.isCompleted,
                  activeColor: AppColors.primary,
                  checkColor: AppColors.surfaceDim,
                  side: BorderSide(
                    color: AppColors.onSurfaceVariant.withValues(alpha: .65),
                    width: 1.5,
                  ),
                  onChanged: _saving.contains(task.id)
                      ? null
                      : (_) => _toggleTask(task),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => widget.onOpenTask(task),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tooltip(
                          message: task.title,
                          triggerMode: widget.onCreateTask == null
                              ? null
                              : TooltipTriggerMode.manual,
                          child: Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              height: 1.35,
                              fontWeight: task.isCompleted
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                              color: task.isCompleted
                                  ? AppColors.onSurface.withValues(alpha: .6)
                                  : AppColors.onSurface,
                              decoration: task.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        if (task.dueDate != null && !inlineDate)
                          _deadline(
                            task.dueDate!,
                            completed: task.isCompleted,
                            compact: inTree,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (inlineDate) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.inputBorderGlass),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      _deadline(
                        task.dueDate!,
                        completed: task.isCompleted,
                        compact: inTree,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return ProjectTaskMenu(
      label: context.l10n.createSubtask,
      onCreate: widget.onCreateTask == null ? null : () => _createSubtask(task),
      child: row,
    );
  }

  Widget _metric(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
      const SizedBox(width: 8),
      Text(
        label,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          color: AppColors.onSurfaceVariant,
        ),
      ),
    ],
  );

  Widget _deadline(
    DateTime date, {
    required bool completed,
    bool compact = false,
  }) {
    final now = DateTime.now();
    final overdue =
        !completed &&
        DateTime(
          date.year,
          date.month,
          date.day,
        ).isBefore(DateTime(now.year, now.month, now.day));
    final formatted = compact
        ? DateFormat.MMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(date)
        : MaterialLocalizations.of(context).formatCompactDate(date);
    return Text(
      overdue && !compact
          ? context.l10n.projectOverdueDate(formatted)
          : formatted,
      semanticsLabel: overdue && compact
          ? context.l10n.projectOverdueDate(formatted)
          : null,
      style: TextStyle(
        fontSize: 12,
        color: overdue ? AppColors.primary : AppColors.onSurfaceVariant,
      ),
    );
  }
}
