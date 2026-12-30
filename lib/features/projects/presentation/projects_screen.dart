import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/features/projects/presentation/widgets/project_card.dart';
import 'package:life_os/features/projects/presentation/widgets/project_editing_card.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart';
import 'widgets/project_details_panel.dart';
import 'widgets/project_tree_row.dart';
import 'widgets/project_task_menu.dart';

enum _ProjectFilter {
  all,
  active,
  completed,
  archived;

  String label(BuildContext context) => switch (this) {
    all => context.l10n.all,
    active => context.l10n.activeProjects,
    completed => context.l10n.completedProjects,
    archived => context.l10n.archivedProjects,
  };
}

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.viewModel, this.notesBuilder});

  final ProjectsViewModel viewModel;
  final Widget Function(BuildContext, String)? notesBuilder;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  void _createTask(TaskCreationRequest request) {
    final tree = _tree;
    if (!mounted ||
        tree == null ||
        (request.projectId != null &&
            !tree.projects.containsKey(request.projectId)) ||
        (request.parentTaskId != null &&
            !tree.tasks.containsKey(request.parentTaskId))) {
      return;
    }
    PluginScreenScope.maybeOf(
      context,
    )?.openScreen('tasks', argument: request, select: false);
  }

  Widget _taskMenu(Project project, Widget child) => ProjectTaskMenu(
    label: context.l10n.addTask,
    onCreate: () => _createTask(TaskCreationRequest(projectId: project.id)),
    child: child,
  );
  _ProjectFilter _filter = _ProjectFilter.all;
  bool _grid = true;
  bool _hierarchy = false;
  bool _searchOpen = false;
  String _query = '';
  final _searchController = TextEditingController();
  String? _selectedId;
  double? _detailsWidth;
  final _expanded = <String>{};
  List<Project>? _projectSnapshot;
  List<Task>? _taskSnapshot;
  ProjectTree? _tree;

  late Stream<List<Task>> _tasks;

  @override
  void initState() {
    super.initState();
    _tasks = widget.viewModel.watchAllTasks();
  }

  @override
  void didUpdateWidget(covariant ProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      _tasks = widget.viewModel.watchAllTasks();
      _selectedId = null;
      _tree = null;
      _projectSnapshot = null;
      _taskSnapshot = null;
      _expanded.clear();
    }
  }

  Future<void> _openProjectDialog({
    Project? project,
    bool isCompleted = false,
  }) async {
    final viewModel = widget.viewModel;
    await showGeneralDialog<void>(
      context: context,
      barrierColor: context.colors.surfaceDim.withValues(alpha: 0.65),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      transitionBuilder: (_, _, _, child) => child,
      pageBuilder: (dialogContext, animation, _) {
        final entrance = animation.drive(
          CurveTween(curve: Curves.easeOutCubic),
        );
        return SafeArea(
          child: Dialog(
            alignment: Alignment.topCenter,
            insetPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            constraints: const BoxConstraints(maxWidth: 760),
            backgroundColor: Colors.transparent,
            shape: const RoundedRectangleBorder(),
            elevation: 0,
            child: SlideTransition(
              position: entrance.drive(
                Tween(begin: const Offset(0, -1), end: Offset.zero),
              ),
              child: FadeTransition(
                opacity: entrance,
                child: SingleChildScrollView(
                  child: EditProjectCard(
                    project: project,
                    isCompleted: isCompleted,
                    onSave: (draft) async {
                      if (!mounted || !identical(widget.viewModel, viewModel)) {
                        throw StateError('Projects screen has changed');
                      }
                      if (project == null) {
                        await viewModel.addProjects(draft);
                      } else {
                        await viewModel.updateProject(draft);
                      }
                      if (dialogContext.mounted &&
                          ModalRoute.of(dialogContext)?.isCurrent == true) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
                    onCancel: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildFilters() => SingleChildScrollView(
    key: const ValueKey('projects.filters'),
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final filter in _ProjectFilter.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              showCheckmark: false,
              selected: _filter == filter,
              selectedColor: context.colors.surfaceContainerHigh,
              backgroundColor: context.colors.surfaceContainerLow,
              side: BorderSide(color: context.colors.borderGlass),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    filter.label(context),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: context.colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.surfaceGlass,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_tree?.projects.values.where((p) => _matches(_tree!, p, filter: filter)).length ?? 0}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              onSelected: (_) => setState(() {
                _filter = filter;
                if (_filter != _ProjectFilter.all && _tree != null) {
                  _expanded.addAll(_tree!.projects.keys);
                }
              }),
            ),
          ),
      ],
    ),
  );

  Widget _buildViewControls() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.colors.borderGlass),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _viewButton(
          Icons.grid_view_rounded,
          context.l10n.grid,
          !_hierarchy && _grid,
          () {
            _grid = true;
            _hierarchy = false;
          },
        ),
        _viewButton(
          Icons.account_tree_outlined,
          context.l10n.hierarchy,
          _hierarchy,
          () {
            _hierarchy = !_hierarchy;
          },
        ),
        _viewButton(
          Icons.view_list_rounded,
          context.l10n.taskListView,
          !_hierarchy && !_grid,
          () {
            _grid = false;
            _hierarchy = false;
          },
        ),
      ],
    ),
  );

  Widget _viewButton(
    IconData icon,
    String label,
    bool selected,
    VoidCallback action,
  ) => IconButton(
    tooltip: label,
    isSelected: selected,
    onPressed: () => setState(action),
    style: IconButton.styleFrom(
      minimumSize: const Size(36, 36),
      maximumSize: const Size(40, 40),
      padding: const EdgeInsets.all(8),
      backgroundColor: selected
          ? context.colors.primaryContainer.withValues(alpha: .18)
          : Colors.transparent,
      foregroundColor: selected
          ? context.colors.primary
          : context.colors.onSurfaceVariant,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    icon: Icon(icon, size: 20),
  );

  bool _matches(ProjectTree tree, Project project, {_ProjectFilter? filter}) {
    if (_query.isNotEmpty &&
        !'${project.name} ${project.description}'.toLowerCase().contains(
          _query,
        )) {
      return false;
    }
    final completed = tree.progress(project.id).isCompleted;
    return switch (filter ?? _filter) {
      _ProjectFilter.all => true,
      _ProjectFilter.active => !project.isArchived && !completed,
      _ProjectFilter.completed => !project.isArchived && completed,
      _ProjectFilter.archived => project.isArchived,
    };
  }

  Widget _buildProjects(ProjectTree tree, double width) {
    final projects = tree.projects.values;
    final visible = projects.where((p) => _matches(tree, p)).toList();
    if (_hierarchy && visible.isNotEmpty) {
      final included = visible.map((p) => p.id).toSet();
      for (final p in visible) {
        var parent = tree.parentId(p.id);
        while (parent != null && included.add(parent)) {
          parent = tree.parentId(parent);
        }
      }
      final rows = <(String, List<bool>, List<String>)>[];
      final pending = tree.roots
          .where(included.contains)
          .map((id) => (id, const <bool>[]))
          .toList()
          .reversed
          .toList();
      while (pending.isNotEmpty) {
        final (id, branch) = pending.removeLast();
        final children = tree.childIds(id).where(included.contains).toList();
        rows.add((id, branch, children));
        if (_expanded.contains(id)) {
          for (var index = children.length - 1; index >= 0; index--) {
            pending.add((
              children[index],
              [...branch, index < children.length - 1],
            ));
          }
        }
      }
      return SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (_, index) {
          final (id, branch, children) = rows[index];
          return _taskMenu(
            tree.projects[id]!,
            ProjectTreeRow(
              key: ValueKey('gallery.tree.$id'),
              project: tree.projects[id]!,
              progress: tree.progress(id),
              branch: branch,
              selected: _selectedId == id,
              hasChildren: children.isNotEmpty,
              expanded: _expanded.contains(id),
              onOpen: () => setState(() => _selectedId = id),
              onToggle: () => setState(() {
                if (!_expanded.remove(id)) _expanded.add(id);
              }),
            ),
          );
        },
      );
    }
    final maxColumns = !_grid || width < 540
        ? 1
        : width < 1100
        ? 2
        : 3;
    final rows = <List<Project>>[];
    var offset = 0;
    while (offset < visible.length) {
      final count = maxColumns;
      final end = (offset + count).clamp(0, visible.length);
      rows.add(visible.sublist(offset, end));
      offset = end;
    }
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 8),
      sliver: SliverList.builder(
        itemCount: rows.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            if (visible.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 64,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 48,
                      color: context.colors.primary,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _query.isNotEmpty
                          ? context.l10n.nothingFound
                          : projects.isEmpty
                          ? context.l10n.noProjectsTitle
                          : context.l10n.noProjectsInCategory,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    if (_query.isEmpty)
                      Text(
                        projects.isEmpty
                            ? context.l10n.firstProjectHelp
                            : context.l10n.projectCategoryHelp,
                        style: TextStyle(
                          color: (context.colors.isDark
                              ? const Color(0xFFAAA5A2)
                              : context.colors.onSurfaceVariant),
                        ),
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          }
          return Padding(
            padding: EdgeInsets.only(bottom: index == rows.length ? 0 : 18),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < rows[index - 1].length; i++) ...[
                    if (i > 0) const SizedBox(width: 18),
                    Expanded(child: _projectCard(rows[index - 1][i], tree)),
                  ],
                  for (var i = rows[index - 1].length; i < maxColumns; i++) ...[
                    const SizedBox(width: 18),
                    const Expanded(child: SizedBox()),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _projectCard(Project project, ProjectTree tree) {
    return _taskMenu(
      project,
      ProjectCard(
        key: ValueKey(project.id),
        title: project.name,
        description: project.description,
        color: parseHexColor(project.color),
        dueDate: project.dueDate,
        project: project,
        viewModel: widget.viewModel,
        tasks: tree.ownTasks(project.id).toList(),
        branchProgress: tree.progress(project.id),
        selected: project.id == _selectedId,
        onOpen: () => setState(() => _selectedId = project.id),
        onCreateTaskRequested: () =>
            _createTask(TaskCreationRequest(projectId: project.id)),
        onEditRequested: () {
          _openProjectDialog(
            project: project,
            isCompleted: tree.progress(project.id).isCompleted,
          );
        },
      ),
    );
  }

  Widget _buildGallery(ProjectTree? tree, String? error) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pinHeader =
            constraints.maxHeight >= 480 &&
            MediaQuery.textScalerOf(context).scale(14) <= 21;
        final header = pinHeader
            ? PinnedHeaderSliver(
                child: DecoratedBox(
                  key: const ValueKey('projects.header.gradient'),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.colors.surfaceDim,
                        context.colors.surfaceDim.withValues(alpha: .85),
                        context.colors.surfaceDim.withValues(alpha: .48),
                        context.colors.surfaceDim.withValues(alpha: 0),
                      ],
                      stops: const [0, .35, .76, 1],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: _buildHeader(),
                  ),
                ),
              )
            : SliverToBoxAdapter(child: _buildHeader());
        return CustomScrollView(
          key: const PageStorageKey('projects.gallery'),
          primary: false,
          scrollBehavior: AppScrollBehavior(
            fadeExtent: 24,
            fadeColor: context.colors.surfaceDim,
            fadeStart: !pinHeader,
            stretchOverscroll: false,
          ),
          slivers: [
            header,
            if (!pinHeader)
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            if (error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(error)),
              )
            else if (tree == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else
              _buildProjects(tree, constraints.maxWidth),
          ],
        );
      },
    );
  }

  Widget _buildHeader() => LayoutBuilder(
    builder: (context, constraints) {
      final title = Text(
        context.l10n.projects,
        style: context.typography.headlineMd.copyWith(
          fontFamilyFallback: const ['Inter'],
        ),
      );
      final create = FilledButton.icon(
        onPressed: _openProjectDialog,
        style: FilledButton.styleFrom(
          backgroundColor: context.colors.accentFill,
          foregroundColor: context.colors.isDark
              ? context.colors.surfaceDim
              : context.colors.onAccentFill,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text(context.l10n.newProjectOption),
      );
      final search = IconButton(
        tooltip: context.l10n.searchProjects,
        isSelected: _searchOpen,
        style: IconButton.styleFrom(
          backgroundColor: context.colors.surfaceContainerLow,
          foregroundColor: _searchOpen
              ? context.colors.primary
              : context.colors.onSurfaceVariant,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: () => setState(() {
          _searchOpen = !_searchOpen;
          if (!_searchOpen) {
            _query = '';
            _searchController.clear();
          }
        }),
        icon: const Icon(Icons.search_rounded, size: 22),
      );
      return Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (constraints.maxWidth >= 620 &&
                MediaQuery.textScalerOf(context).scale(14) <= 21)
              Row(
                children: [
                  Expanded(child: title),
                  search,
                  const SizedBox(width: 8),
                  _buildViewControls(),
                  const SizedBox(width: 12),
                  create,
                ],
              )
            else ...[
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [title, create],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  search,
                  const SizedBox(width: 8),
                  _buildViewControls(),
                ],
              ),
            ],
            const SizedBox(height: 16),
            if (_searchOpen) ...[
              TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (value) => setState(() {
                  _query = value.trim().toLowerCase();
                  if (_query.isNotEmpty && _tree != null) {
                    _expanded.addAll(_tree!.projects.keys);
                  }
                }),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
                decoration: InputDecoration(
                  hintText: context.l10n.searchProjects,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: context.l10n.clearSearch,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _searchController.clear();
                      _query = '';
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _buildFilters(),
          ],
        ),
      );
    },
  );

  ProjectTree _treeFor(List<Project> projects, List<Task> tasks) {
    if (!identical(projects, _projectSnapshot) ||
        !identical(tasks, _taskSnapshot)) {
      _projectSnapshot = projects;
      _taskSnapshot = tasks;
      _tree = ProjectTree(projects, tasks);
      if (!_tree!.projects.containsKey(_selectedId)) _selectedId = null;
    }
    return _tree!;
  }

  Widget _layout(ProjectTree? tree, {String? error}) => LayoutBuilder(
    builder: (context, constraints) {
      final selected = tree?.projects[_selectedId];
      final compact = constraints.maxWidth < 1100;
      final panelWidth = compact
          ? constraints.maxWidth
          : (_detailsWidth ?? (constraints.maxWidth * .5).clamp(480.0, 760.0))
                .clamp(420.0, constraints.maxWidth - 280);
      return PopScope(
        canPop: selected == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _selectedId = null);
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(
                  right: !compact && selected != null ? panelWidth + 16 : 0,
                ),
                child: Offstage(
                  offstage: compact && selected != null,
                  child: _buildGallery(tree, error),
                ),
              ),
            ),
            if (selected != null)
              Positioned(
                top: 16,
                right: 0,
                bottom: 16,
                width: panelWidth,
                child: ProjectDetailsPanel(
                  notesBuilder: widget.notesBuilder,
                  key: ValueKey(selected.id),
                  tree: tree!,
                  projectId: selected.id,
                  onClose: () => setState(() => _selectedId = null),
                  onEdit: (project) => _openProjectDialog(
                    project: project,
                    isCompleted: tree.progress(project.id).isCompleted,
                  ),
                  onOpenTask: (task) => PluginScreenScope.maybeOf(
                    context,
                  )?.openScreen('tasks', argument: task, select: false),
                  onTaskStatus: widget.viewModel.setTaskStatus,
                  onCreateTask: _createTask,
                ),
              ),
            if (selected != null && !compact)
              Positioned(
                top: 24,
                bottom: 24,
                right: panelWidth - 8,
                width: 16,
                child: _ProjectPanelResizeHandle(
                  width: panelWidth,
                  maximum: constraints.maxWidth - 280,
                  onResize: (width) => setState(
                    () => _detailsWidth = width.clamp(
                      420.0,
                      constraints.maxWidth - 280,
                    ),
                  ),
                  onReset: () => setState(() => _detailsWidth = null),
                ),
              ),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: StreamBuilder<ProjectsScreenState>(
      key: ObjectKey(widget.viewModel),
      stream: widget.viewModel.state,
      builder: (context, projectsSnapshot) {
        final state = projectsSnapshot.data;
        if (projectsSnapshot.hasError || state is ProjectsError) {
          return _layout(null, error: context.l10n.projectLoadError);
        }
        if (state is! ProjectsLoaded) return _layout(null);
        return StreamBuilder<List<Task>>(
          stream: _tasks,
          builder: (context, tasksSnapshot) {
            if (tasksSnapshot.hasError) {
              return _layout(null, error: context.l10n.projectTasksReadError);
            }
            if (!tasksSnapshot.hasData) return _layout(null);
            return _layout(_treeFor(state.projects, tasksSnapshot.data!));
          },
        );
      },
    ),
  );
}

class _ProjectPanelResizeHandle extends StatefulWidget {
  const _ProjectPanelResizeHandle({
    required this.width,
    required this.maximum,
    required this.onResize,
    required this.onReset,
  });
  final double width;
  final double maximum;
  final ValueChanged<double> onResize;
  final VoidCallback onReset;
  @override
  State<_ProjectPanelResizeHandle> createState() =>
      _ProjectPanelResizeHandleState();
}

class _ProjectPanelResizeHandleState extends State<_ProjectPanelResizeHandle> {
  double _startWidth = 0, _startX = 0;
  bool _active = false;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.projectResizePanel,
    value: '${widget.width.round()}',
    increasedValue:
        '${(widget.width + 24).clamp(420.0, widget.maximum).round()}',
    decreasedValue:
        '${(widget.width - 24).clamp(420.0, widget.maximum).round()}',
    onIncrease: widget.width < widget.maximum
        ? () => widget.onResize(widget.width + 24)
        : null,
    onDecrease: widget.width > 420
        ? () => widget.onResize(widget.width - 24)
        : null,
    child: Focus(
      onFocusChange: (focused) => setState(() => _active = focused),
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            widget.onResize(widget.width + 24);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            widget.onResize(widget.width - 24);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        onEnter: (_) => setState(() => _active = true),
        onExit: (_) => setState(() => _active = false),
        child: GestureDetector(
          key: const ValueKey('project.panel.resize'),
          behavior: HitTestBehavior.opaque,
          onDoubleTap: widget.onReset,
          onHorizontalDragStart: (details) {
            _startWidth = widget.width;
            _startX = details.globalPosition.dx;
          },
          onHorizontalDragUpdate: (details) => widget.onResize(
            _startWidth + _startX - details.globalPosition.dx,
          ),
          child: Tooltip(
            message: context.l10n.projectResizePanel,
            child: Center(
              child: Container(
                width: _active ? 3 : 1,
                decoration: BoxDecoration(
                  color: _active
                      ? context.colors.primary
                      : context.colors.borderGlass,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
