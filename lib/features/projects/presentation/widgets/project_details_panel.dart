import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart' show TaskWithProject;

import 'project_tree_row.dart';
import 'project_task_menu.dart';
import 'project_overview_header.dart';
import 'project_tree_surface.dart';
import 'project_resource_view_controls.dart';

enum _CompletionFilter { all, open, completed }

enum _DeadlineFilter { all, scheduled, overdue, none }

enum _ProjectSort { original, name, deadline, progress }

enum _TaskView { list, kanban }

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
    this.notesBuilder,
  });

  final ProjectTree tree;
  final String projectId;
  final VoidCallback onClose;
  final ValueChanged<Project> onEdit;
  final ValueChanged<Task> onOpenTask;
  final Future<void> Function(String, TaskStatus) onTaskStatus;
  final ValueChanged<TaskCreationRequest>? onCreateTask;
  final Widget Function(BuildContext, String)? notesBuilder;

  @override
  State<ProjectDetailsPanel> createState() => _ProjectDetailsPanelState();
}

class _ProjectDetailsPanelState extends State<ProjectDetailsPanel> {
  final _resourceView = ProjectResourceViewController();

  @override
  void dispose() {
    _resourceView.dispose();
    super.dispose();
  }

  int _tab = 0;
  _TaskView _taskView = _TaskView.list;
  _CompletionFilter _completion = _CompletionFilter.all;
  _DeadlineFilter _deadlineFilter = _DeadlineFilter.all;
  _ProjectSort _sort = _ProjectSort.original;
  bool get _filtered =>
      _completion != _CompletionFilter.all ||
      _deadlineFilter != _DeadlineFilter.all;

  bool _matches(Object node) {
    final done = node is Task
        ? node.isCompleted
        : widget.tree.progress((node as Project).id).isCompleted;
    if (_completion == _CompletionFilter.open && done) return false;
    if (_completion == _CompletionFilter.completed && !done) return false;
    final due = node is Task ? node.dueDate : (node as Project).dueDate;
    return switch (_deadlineFilter) {
      _DeadlineFilter.all => true,
      _DeadlineFilter.scheduled => due != null,
      _DeadlineFilter.none => due == null,
      _DeadlineFilter.overdue =>
        !done &&
            due != null &&
            DateUtils.dateOnly(
              due,
            ).isBefore(DateUtils.dateOnly(DateTime.now())),
    };
  }

  String _name(Object node) =>
      node is Task ? node.title : (node as Project).name;
  DateTime? _due(Object node) =>
      node is Task ? node.dueDate : (node as Project).dueDate;
  double _progress(Object node) => node is Task
      ? (node.isCompleted ? 1 : 0)
      : widget.tree.progress((node as Project).id).fraction;
  int _compare(Object a, Object b) {
    var result = 0;
    if (_sort == _ProjectSort.deadline) {
      final x = _due(a), y = _due(b);
      result = x == null
          ? (y == null ? 0 : 1)
          : y == null
          ? -1
          : x.compareTo(y);
    } else if (_sort == _ProjectSort.progress) {
      result = _progress(b).compareTo(_progress(a));
    }
    return result != 0
        ? result
        : _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
  }

  List<T> _ordered<T extends Object>(Iterable<T> nodes) {
    final result = nodes.toList();
    if (_sort != _ProjectSort.original) result.sort(_compare);
    return result;
  }

  void _filter(Object value) => setState(() {
    if (value is _CompletionFilter) _completion = value;
    if (value is _DeadlineFilter) _deadlineFilter = value;
    if (value == 'reset') {
      _completion = _CompletionFilter.all;
      _deadlineFilter = _DeadlineFilter.all;
    }
    if (_filtered) {
      _expanded.addAll(
        widget.tree.branchProjects(widget.projectId).map((p) => p.id),
      );
      _collapsedTasks.clear();
    }
  });
  final _expanded = <String>{};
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
  AppScrollBehavior get _scrollBehavior => AppScrollBehavior(
    fadeColor: context.colors.surface,
    stretchOverscroll: false,
  );

  void _toggle(String id) => setState(() {
    if (!_expanded.remove(id)) _expanded.add(id);
  });

  Future<void> _toggleTask(Task task) => _setTaskStatus(
    task,
    task.isCompleted ? TaskStatus.open : TaskStatus.done,
  );

  Future<void> _setTaskStatus(Task task, TaskStatus status) async {
    if (_saving.contains(task.id)) return;
    setState(() => _saving.add(task.id));
    try {
      await widget.onTaskStatus(task.id, status);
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
      if (widget.notesBuilder != null) context.l10n.projectResources,
    ];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          key: const ValueKey('projects.details'),
          color: context.colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: context.colors.borderGlass),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final summaryContent = ProjectOverviewHeader(
                project: project,
                progress: progress,
                dense:
                    constraints.maxHeight < 520 ||
                    MediaQuery.textScalerOf(context).scale(14) > 21,
                onClose: widget.onClose,
                onEdit: () => widget.onEdit(project),
                onCreateTask: widget.onCreateTask == null
                    ? null
                    : () => _createTask(project.id),
              );
              final summary = KeyedSubtree(
                key: const ValueKey('projects.details.header'),
                child: _projectMenu(project.id, summaryContent),
              );
              final tabBar = _toolbar(tabs, constraints.maxWidth);
              return ProjectResourceViewScope(
                controller: _resourceView,
                child: Column(
                  children: [
                    summary,
                    tabBar,
                    Expanded(
                      child: _tab == 3 && widget.notesBuilder != null
                          ? widget.notesBuilder!(context, project.id)
                          : _tab == 1 && _taskView == _TaskView.kanban
                          ? _kanban(project)
                          : CustomScrollView(
                              key: PageStorageKey(
                                'project.details.${project.id}.$_tab',
                              ),
                              primary: false,
                              scrollBehavior: _scrollBehavior,
                              slivers: [
                                _content(project, constraints.maxWidth),
                              ],
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _kanban(Project project) => ScrollConfiguration(
    behavior: _scrollBehavior,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: TaskKanbanBoard(
        key: const ValueKey('projects.details.kanban'),
        items: [
          for (final task in _ordered(
            widget.tree.branchTasks(project.id).where(_matches),
          ))
            TaskWithProject(
              task: task,
              project: widget.tree.projectForTask(task.id),
            ),
        ],
        topPadding: 0,
        stretchOverscroll: false,
        onOpen: (item) => widget.onOpenTask(item.task),
        onToggle: _toggleTask,
        onMove: _setTaskStatus,
      ),
    ),
  );

  Widget _content(Project project, double width) {
    final tree = widget.tree;
    final rows = <Widget Function()>[];
    if (_tab == 0) {
      final projects = tree.branchProjects(project.id).toList();
      final tasks = tree.branchTasks(project.id).toList();
      final taskIds = tasks.map((t) => t.id).toSet();
      final keptTasks = <String>{};
      for (final task in tasks.where(_matches)) {
        Task? current = task;
        while (current != null &&
            taskIds.contains(current.id) &&
            keptTasks.add(current.id)) {
          current = tree.tasks[current.parentTaskId];
        }
      }
      final keptProjects = <String>{};
      void includeProject(String? id) {
        while (id != null && id != project.id && keptProjects.add(id)) {
          id = tree.parentId(id);
        }
      }

      for (final p in projects.where(_matches)) {
        includeProject(p.id);
      }
      for (final id in keptTasks) {
        includeProject(tree.projectForTask(id)?.id);
      }
      List<Object> projectChildren(String id) => _ordered<Object>([
        ...tree.rootTasks(id).where((t) => keptTasks.contains(t.id)),
        ...tree
            .childIds(id)
            .where(keptProjects.contains)
            .map((id) => tree.projects[id]!),
      ]);
      List<Task> taskChildren(String id) => _ordered(
        tree
            .taskChildIds(id)
            .where(keptTasks.contains)
            .map((id) => tree.tasks[id]!),
      );
      final roots = projectChildren(project.id);
      final pending = <(Object, List<bool>)>[
        for (var index = roots.length - 1; index >= 0; index--)
          (roots[index], [index < roots.length - 1]),
      ];
      while (pending.isNotEmpty) {
        final (node, branch) = pending.removeLast();
        final List<Object> children;
        if (node is Project) {
          final id = node.id;
          final expanded = _expanded.contains(id);
          final descendants = projectChildren(id);
          final hasChildren = descendants.isNotEmpty;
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
          children = expanded ? descendants : const [];
        } else {
          final task = node as Task;
          rows.add(
            () => _taskRow(
              task,
              width,
              branch: branch,
              inStructure: true,
              hasVisibleChildren: taskChildren(task.id).isNotEmpty,
            ),
          );
          children = _collapsedTasks.contains(task.id)
              ? const []
              : taskChildren(task.id);
        }
        for (var index = children.length - 1; index >= 0; index--) {
          pending.add((
            children[index],
            [...branch, index < children.length - 1],
          ));
        }
      }
    } else if (_tab == 1) {
      for (final task in _ordered(
        tree.branchTasks(project.id).where(_matches),
      )) {
        rows.add(
          () => _taskRow(
            task,
            width,
            subtitle: tree.projectForTask(task.id)?.name,
          ),
        );
      }
    } else {
      final deadlines =
          <(DateTime, Project?, Task?)>[
            for (final p in tree.branchProjects(project.id))
              if (p.dueDate != null && _matches(p)) (p.dueDate!, p, null),
            for (final t in tree.branchTasks(project.id))
              if (t.dueDate != null && _matches(t)) (t.dueDate!, null, t),
          ]..sort((a, b) {
            if (_sort != _ProjectSort.original) {
              return _compare(a.$2 ?? a.$3!, b.$2 ?? b.$3!);
            }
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
                      leading: Icon(
                        Icons.folder_outlined,
                        color: context.colors.primary,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _filtered
                    ? context.l10n.nothingFound
                    : _tab == 2
                    ? context.l10n.projectNoDeadlines
                    : context.l10n.noTasks,
              ),
              if (_filtered)
                TextButton(
                  onPressed: () => _filter('reset'),
                  child: Text(context.l10n.reset),
                ),
              if (_tab != 2 && widget.onCreateTask != null) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => _createTask(project.id),
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.addTask),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return SliverPadding(
      padding: _tab == 0
          ? const EdgeInsets.fromLTRB(8, 4, 4, 16)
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
    bool inStructure = false,
    bool? hasVisibleChildren,
  }) {
    final inTree = inStructure;
    final hasChildren =
        inTree &&
        (hasVisibleChildren ?? widget.tree.taskChildIds(task.id).isNotEmpty);
    final inlineDate =
        width >= 480 &&
        task.dueDate != null &&
        MediaQuery.textScalerOf(context).scale(14) <= 21;
    final row = ProjectTreeBranch(
      key: ValueKey('project.task.${task.id}'),
      branch: branch,
      width: width,
      rootIndent: inTree ? 32 : 0,
      expanded: !_collapsedTasks.contains(task.id),
      onToggle: hasChildren
          ? () => setState(() {
              if (!_collapsedTasks.remove(task.id)) {
                _collapsedTasks.add(task.id);
              }
            })
          : null,
      child: ProjectTreeSurface(
        onTap: () => widget.onOpenTask(task),
        muted: task.isCompleted,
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
                  activeColor: context.colors.primary,
                  checkColor: context.colors.surfaceDim,
                  side: BorderSide(
                    color: context.colors.onSurfaceVariant.withValues(
                      alpha: .65,
                    ),
                    width: 1.5,
                  ),
                  onChanged: _saving.contains(task.id)
                      ? null
                      : (_) => _toggleTask(task),
                ),
              ),
              Expanded(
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
                                ? context.colors.onSurface.withValues(alpha: .6)
                                : context.colors.onSurface,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colors.onSurfaceVariant,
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
              if (inlineDate) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: context.colors.inputBorderGlass),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 12,
                        color: context.colors.onSurfaceVariant,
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

  Widget _toolbar(List<String> labels, double width) {
    final compact = width < 600;
    final side = compact ? 8.0 : 12.0;
    final actionSize = compact ? 36.0 : 44.0;
    final gap = compact ? 4.0 : 8.0;
    final actionsWidth = actionSize * 4 + gap * 3;
    final separation = compact ? 6.0 : 16.0;
    final tabsWidth = (width - side * 2 - actionsWidth - separation).clamp(
      0.0,
      width,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, compact ? 8 : 12),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: tabsWidth,
                child: _tabs(labels, tabsWidth),
              ),
            ),
          ),
          SizedBox(width: separation),
          SizedBox(
            width: actionsWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_tab == 3)
                  ProjectResourceViewControls(
                    controller: _resourceView,
                    size: actionSize,
                  )
                else ...[
                  if (_tab == 1) ...[
                    _taskViewSwitcher(size: actionSize),
                    SizedBox(width: gap),
                  ],
                  _filterButton(size: actionSize),
                  SizedBox(width: gap),
                  _sortButton(size: actionSize),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _taskViewSwitcher({required double size}) => Container(
    key: const ValueKey('projects.details.task-view'),
    width: size * 2,
    height: size < 44 ? 40 : 44,
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.colors.inputBorderGlass),
    ),
    child: Row(
      children: [
        for (final view in _TaskView.values)
          Expanded(
            child: IconButton(
              key: ValueKey('projects.details.task-view.${view.name}'),
              tooltip: view == _TaskView.list
                  ? context.l10n.taskListView
                  : context.l10n.taskKanbanView,
              isSelected: _taskView == view,
              style: IconButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.all(4),
                foregroundColor: context.colors.onSurfaceVariant,
                backgroundColor: _taskView == view
                    ? context.colors.primary.withValues(alpha: .12)
                    : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              selectedIcon: Icon(
                view == _TaskView.list
                    ? Icons.view_list_outlined
                    : Icons.view_kanban_outlined,
                color: context.colors.primary,
                size: size < 44 ? 18 : 22,
              ),
              icon: Icon(
                view == _TaskView.list
                    ? Icons.view_list_outlined
                    : Icons.view_kanban_outlined,
                size: size < 44 ? 18 : 22,
              ),
              onPressed: () => setState(() => _taskView = view),
            ),
          ),
      ],
    ),
  );

  Widget _actionFrame(Widget child, {bool active = false, double size = 44}) =>
      Container(
        width: size,
        height: size < 44 ? 40 : 44,
        decoration: BoxDecoration(
          color: active
              ? context.colors.primary.withValues(alpha: .08)
              : context.colors.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? context.colors.primary.withValues(alpha: .35)
                : context.colors.inputBorderGlass,
          ),
        ),
        child: child,
      );

  Widget _filterButton({double size = 44}) => _actionFrame(
    PopupMenuButton<Object>(
      key: const ValueKey('projects.details.filters'),
      padding: const EdgeInsets.all(4),
      tooltip: context.l10n.projectFilters,
      icon: Badge(
        backgroundColor: context.colors.accentFill,
        textColor: context.colors.isDark
            ? context.colors.surfaceDim
            : context.colors.onAccentFill,
        isLabelVisible: _filtered,
        label: Text(
          '${(_completion == _CompletionFilter.all ? 0 : 1) + (_deadlineFilter == _DeadlineFilter.all ? 0 : 1)}',
        ),
        child: Icon(
          Icons.filter_alt_outlined,
          size: size < 44 ? 18 : 22,
          color: _filtered ? context.colors.primary : context.colors.onSurface,
        ),
      ),
      onSelected: _filter,
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(context.l10n.projectFilterCompletion),
        ),
        for (final value in _CompletionFilter.values)
          CheckedPopupMenuItem(
            value: value,
            checked: _completion == value,
            child: Text(switch (value) {
              _CompletionFilter.all => context.l10n.all,
              _CompletionFilter.open => context.l10n.projectFilterOpen,
              _CompletionFilter.completed => context.l10n.completedProjects,
            }),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(context.l10n.projectFilterDeadline),
        ),
        for (final value in _DeadlineFilter.values)
          CheckedPopupMenuItem(
            value: value,
            checked: _deadlineFilter == value,
            child: Text(switch (value) {
              _DeadlineFilter.all => context.l10n.allDates,
              _DeadlineFilter.scheduled => context.l10n.projectFilterScheduled,
              _DeadlineFilter.overdue => context.l10n.projectFilterOverdue,
              _DeadlineFilter.none => context.l10n.projectFilterNoDeadline,
            }),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'reset', child: Text(context.l10n.reset)),
      ],
    ),
    active: _filtered,
    size: size,
  );

  Widget _sortButton({double size = 44}) => _actionFrame(
    PopupMenuButton<_ProjectSort>(
      key: const ValueKey('projects.details.sort'),
      padding: const EdgeInsets.all(4),
      tooltip: context.l10n.projectSort,
      icon: Icon(
        Icons.swap_vert_rounded,
        size: size < 44 ? 18 : 22,
        color: _sort == _ProjectSort.original
            ? context.colors.onSurface
            : context.colors.primary,
      ),
      onSelected: (value) => setState(() => _sort = value),
      itemBuilder: (_) => [
        for (final value in _ProjectSort.values)
          CheckedPopupMenuItem(
            value: value,
            checked: _sort == value,
            child: Text(switch (value) {
              _ProjectSort.original => context.l10n.projectSortOriginal,
              _ProjectSort.name => context.l10n.sortCanvasesByName,
              _ProjectSort.deadline => context.l10n.projectSortDeadline,
              _ProjectSort.progress => context.l10n.projectSortProgress,
            }),
          ),
      ],
    ),
    active: _sort != _ProjectSort.original,
    size: size,
  );

  Widget _tabs(List<String> labels, double width) {
    const icons = [
      Icons.layers_outlined,
      Icons.check_box_outlined,
      Icons.calendar_today_outlined,
      Icons.description_outlined,
    ];
    final compact = width < 360;
    final fontSize = width < 260
        ? 11.0
        : compact
        ? 12.0
        : 14.0;
    final iconsOnly =
        width < 240 ||
        (compact &&
            MediaQuery.textScalerOf(context).scale(fontSize) > fontSize * 1.4);
    final inline =
        width >= 400 && MediaQuery.textScalerOf(context).scale(14) <= 21;
    return Container(
      key: const ValueKey('projects.details.tabs'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: context.colors.surfaceGlass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.inputBorderGlass),
      ),
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            if (index > 0)
              Container(
                width: 1,
                height: 24,
                color: _tab == index || _tab == index - 1
                    ? Colors.transparent
                    : context.colors.inputBorderGlass,
              ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: _tab == index
                      ? context.colors.primaryContainer.withValues(alpha: .10)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _tab == index
                        ? context.colors.primary.withValues(alpha: .18)
                        : Colors.transparent,
                  ),
                  boxShadow: [
                    if (_tab == index)
                      BoxShadow(
                        color: context.colors.primaryContainer.withValues(
                          alpha: .045,
                        ),
                        blurRadius: 16,
                        spreadRadius: -7,
                      ),
                  ],
                ),
                child: TextButton(
                  key: ValueKey('projects.details.tab.$index'),
                  style: TextButton.styleFrom(
                    minimumSize: Size(0, compact ? 36 : 44),
                    backgroundColor: Colors.transparent,
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 2 : 4,
                      vertical: compact ? 8 : 12,
                    ),
                    foregroundColor: _tab == index
                        ? context.colors.onSurface
                        : context.colors.onSurfaceVariant,
                    textStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: fontSize,
                      fontWeight: FontWeight.w500,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => setState(() => _tab = index),
                  child: Tooltip(
                    message: labels[index],
                    child: iconsOnly
                        ? Icon(icons[index], size: 20)
                        : inline
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icons[index], size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  labels[index],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[index],
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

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
        color: overdue
            ? context.colors.primary
            : context.colors.onSurfaceVariant,
      ),
    );
  }
}
