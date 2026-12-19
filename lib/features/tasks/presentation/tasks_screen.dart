import 'package:tasks_plugin/tasks_logic.dart';
import 'package:tasks_api/tasks_api.dart'
    show WorkLogsApi, Task, TaskCreationRequest, Wrapped;
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/empty_placeholder.dart';
import 'package:life_os/core/ui/fixed_fade_mask.dart';
import 'package:life_os/core/ui/glassPopUpMenuButton.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/pill_switcher.dart';
import 'package:life_os/core/ui/segmented_pill_controller.dart';
import 'package:life_os/core/ui/resizable_panel.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/core/ui/task_drag.dart';
import 'components/task_hierarchy.dart';
import 'package:life_os/core/ui/task_work_logs.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/tasks/presentation/components/collapsible_task_form.dart';
import 'package:life_os/features/tasks/presentation/components/date_header.dart';
import 'package:life_os/features/tasks/presentation/components/day_calendar.dart';
import 'package:life_os/features/tasks/presentation/components/task_calendar.dart';
import 'package:life_os/features/tasks/presentation/components/calendar_task_hint.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';

Widget? _taskRangeIndicator(
  BuildContext context,
  Task task, {
  double size = 18,
}) {
  final start = task.startsAt;
  final end = task.endsAt;
  if (start == null ||
      end == null ||
      !end.isAfter(start) ||
      DateUtils.isSameDay(start, end)) {
    return null;
  }
  final formatDate = MaterialLocalizations.of(context).formatCompactDate;
  return CalendarTaskHint(
    message: context.l10n.taskDateRange(formatDate(start), formatDate(end)),
    child: Icon(
      Icons.date_range_outlined,
      size: size,
      color: AppColors.primary,
    ),
  );
}

const double _kHeaderHeight = 42.0;
const double _kPeriodTabsHeight = 45.0;
const double _kCalendarHeight = 90.0;
const double _kDateHeaderHeight = 60.0;
const double _kTimelineTopPadding = 60.0 + _kDateHeaderHeight;
const double _kWeekTimelineTopPadding =
    _kTimelineTopPadding - _kDateHeaderHeight;
const double _kWideBreakpoint = 760.0;

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    super.key,
    required this.viewModel,
    this.onFormVisibilityChanged,
    this.workLogs,
    this.embeddedEditor = true,
  });

  final TasksViewModel viewModel;
  final WorkLogsApi? workLogs;
  final bool embeddedEditor;
  final ValueChanged<bool>? onFormVisibilityChanged;

  @override
  State<TasksScreen> createState() => TasksScreenState();
}

class TasksScreenState extends State<TasksScreen> {
  bool _weekHorizontal = false;
  bool get _wideWeek =>
      _weekHorizontal &&
      !_kanbanMode &&
      !widget.viewModel.currentUiFlags.isEventMode &&
      widget.viewModel.currentFilterValue.period == DatePeriod.week;
  bool _kanbanMode = false;
  bool _showKanbanUnscheduled = false;
  bool _showUnscheduledOverlay = false;
  bool _showDateOnlyPanel = true;
  bool _draggingFromOverlay = false;
  bool _showHierarchyOverlay = false;

  void _setDraggingFromOverlay(bool dragging) {
    if (mounted) setState(() => _draggingFromOverlay = dragging);
  }

  Future<void> _runTaskDrop(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskMoveError)));
      }
    }
  }

  void _toggleUnscheduledOverlay() {
    setState(() {
      _showUnscheduledOverlay = !_showUnscheduledOverlay;
      _showHierarchyOverlay = false;
    });
  }

  void _toggleHierarchyOverlay() {
    setState(() {
      _showHierarchyOverlay = !_showHierarchyOverlay;
      _showUnscheduledOverlay = false;
    });
  }

  Widget _buildUnscheduledOverlay(DateTime today, double overlayWidth) {
    if (!_showUnscheduledOverlay) return const SizedBox.shrink();
    return Positioned(
      top: AppSpacing.sm + _kHeaderHeight + AppSpacing.sm,
      left: 8,
      width: overlayWidth,
      child: IgnorePointer(
        ignoring: _draggingFromOverlay,
        child: DragTarget<TaskDrag>(
          key: const ValueKey('tasks.unscheduled'),
          onWillAcceptWithDetails: (details) =>
              details.data.task.startsAt != null,
          onAcceptWithDetails: (details) => _runTaskDrop(
            () =>
                widget.viewModel.scheduleTask(details.data.task.id, null, null),
          ),
          builder: (context, candidates, _) {
            final hovering = candidates.isNotEmpty;
            return DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: hovering ? Border.all(color: AppColors.primary) : null,
              ),
              child: GlassPanel(
                padding: EdgeInsets.zero,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 400),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ColoredBox(
                        color: hovering
                            ? taskDropFill(Colors.transparent)
                            : Colors.transparent,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  hovering
                                      ? context.l10n.dropToUnschedule
                                      : context.l10n.unscheduledTasks,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: hovering ? AppColors.primary : null,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: context.l10n.hideUnscheduledTasks,
                                icon: const Icon(Icons.close),
                                onPressed: _toggleUnscheduledOverlay,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      Flexible(
                        child: StreamBuilder<TaskScreenState>(
                          stream: widget.viewModel.state,
                          builder: (context, snapshot) {
                            final items =
                                snapshot.data?.maybeWhen(
                                  loaded: (_, _, _, _, unscheduled) =>
                                      unscheduled,
                                  orElse: () => null,
                                ) ??
                                const <TaskWithProject>[];
                            if (items.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(context.l10n.noTasks),
                              );
                            }
                            return ListView.builder(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(8),
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return Padding(
                                  key: ValueKey(item.task.id),
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: TaskDraggable(
                                    task: item.task,
                                    onDragStarted: () =>
                                        _setDraggingFromOverlay(true),
                                    onDragEnd: () =>
                                        _setDraggingFromOverlay(false),
                                    child: _buildUnscheduledCard(item, today),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildUnscheduledCard(TaskWithProject item, DateTime today) {
    return TaskCard(
      workLogs: widget.workLogs,
      task: item.task,
      indicator: _taskRangeIndicator(context, item.task),
      projectTitle: item.project?.name,
      leftBorderColor: item.project != null
          ? parseHexColor(item.project!.color)
          : null,
      isOverdue: item.task.dueDate?.isBefore(today) ?? false,
      onCheckChanged: () {
        widget.viewModel.toggleTask(item.task);
      },
      onTap: () => _openTaskEditor(item),
      onDelete: () => widget.viewModel.deleteTask(item.task.id),
      swipeToDelete: false,
      isSelected: false,
    );
  }

  Widget _buildHierarchyOverlay(double overlayWidth) {
    if (!_showHierarchyOverlay) {
      return const SizedBox.shrink();
    }
    return Positioned(
      top: AppSpacing.sm + _kHeaderHeight + AppSpacing.sm,
      left: 8,
      width: overlayWidth,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg + 2),
        ),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          color: Colors.transparent,
          child: GlassPanel(
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Text(
                          context.l10n.hierarchy,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => _showHierarchyOverlay = false),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(child: _buildHierarchyContent()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHierarchyContent() {
    return StreamBuilder<List<Project>>(
      stream: widget.viewModel.watchProjects(),
      initialData: const [],
      builder: (context, projectSnapshot) {
        final projects = projectSnapshot.data ?? const <Project>[];
        return StreamBuilder<List<Task>>(
          stream: widget.viewModel.watchAllTasks(),
          initialData: const [],
          builder: (context, taskSnapshot) {
            final tasks = taskSnapshot.data ?? const <Task>[];
            return TaskHierarchy(
              height: 500,
              tasks: tasks,
              projects: projects,
              onMoveUnder: widget.viewModel.moveTaskUnder,
            );
          },
        );
      },
    );
  }

  Widget _buildTaskBody(double overlayHeight, DateTime today) {
    if (_kanbanMode) {
      return StreamBuilder<TaskScreenState>(
        stream: widget.viewModel.state,
        builder: (context, snapshot) {
          Widget board(List<TaskWithProject> items) => Column(
            children: [
              Expanded(
                child: TaskKanbanBoard(
                  items: items,
                  topPadding: overlayHeight,
                  workLogs: widget.workLogs,
                  onOpen: _openTaskEditor,
                  onToggle: widget.viewModel.toggleTask,
                  onMove: (task, status) async {
                    try {
                      await widget.viewModel.setTaskStatus(task.id, status);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.l10n.taskStatusError)),
                        );
                      }
                    }
                  },
                ),
              ),
              _buildTaskRefreshButton(),
            ],
          );
          return (snapshot.data ?? const TasksLoading()).when(
            loading: () => _withTaskRefresh(const CircularProgressIndicator()),
            empty: (_, _) => board(const []),
            error: (_) => _withTaskRefresh(Text(context.l10n.taskLoadError)),
            loaded: (items, _, _, _, unscheduled) =>
                board([...items, if (_showKanbanUnscheduled) ...unscheduled]),
          );
        },
      );
    }
    return StreamBuilder<TaskScreenState>(
      stream: widget.viewModel.state,
      initialData: const TasksLoading(),
      builder: (context, snapshot) {
        final state = snapshot.data ?? const TasksLoading();

        return state.when(
          loading: () => _withTaskRefresh(const CircularProgressIndicator()),
          empty: (_, _) =>
              widget.viewModel.currentFilterValue.period == DatePeriod.week
              ? _buildWeekTasks(const [], const {}, overlayHeight)
              : _withTaskRefresh(const EmptyPlaceholder()),
          error: (_) => _withTaskRefresh(Text(context.l10n.taskLoadError)),
          loaded: (items, selectedTasks, _, _, _) {
            if (items.isEmpty &&
                widget.viewModel.currentFilterValue.period != DatePeriod.week) {
              return _withTaskRefresh(const EmptyPlaceholder());
            }

            final selectedIds = selectedTasks.map((task) => task.id).toSet();
            final period = widget.viewModel.currentFilterValue.period;

            return switch (period) {
              DatePeriod.week => _buildWeekTasks(
                items,
                selectedIds,
                overlayHeight,
              ),
              DatePeriod.day => _TaskList(
                key: ValueKey(widget.viewModel.currentFilterValue.anchorDate),
                items: items,
                selectedIds: selectedIds,
                overlayHeight: overlayHeight,
                today: today,
                onToggleTask: widget.viewModel.toggleTask,
                onEditTask: _openTaskEditor,
                onToggleSelection: widget.viewModel.toggleTaskSelection,
                onDeleteTask: widget.viewModel.deleteTask,
                workLogs: widget.workLogs,
                footer: _buildTaskRefreshButton(),
              ),
              _ => _TaskList(
                key: ValueKey(widget.viewModel.currentFilterValue.anchorDate),
                items: items,
                selectedIds: selectedIds,
                overlayHeight: overlayHeight,
                today: today,
                onToggleTask: widget.viewModel.toggleTask,
                onEditTask: _openTaskEditor,
                onToggleSelection: widget.viewModel.toggleTaskSelection,
                onDeleteTask: widget.viewModel.deleteTask,
                workLogs: widget.workLogs,
                footer: _buildTaskRefreshButton(),
              ),
            };
          },
        );
      },
    );
  }

  Widget _buildTaskRefreshButton() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
    child: Center(
      child: Tooltip(
        message: context.l10n.refreshTasks,
        child: TextButton.icon(
          key: const ValueKey('tasks.refresh'),
          onPressed: widget.viewModel.refresh,
          icon: const Icon(Icons.refresh),
          label: Text(context.l10n.refreshTasks),
        ),
      ),
    ),
  );

  Widget _withTaskRefresh(Widget child) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [child, _buildTaskRefreshButton()],
    ),
  );

  Widget _buildEventBody(bool isWeek) => TaskCalendar(
    key: ValueKey(isWeek),
    viewModel: widget.viewModel,
    isWeek: isWeek,
    topPadding: isWeek ? _kWeekTimelineTopPadding : _kTimelineTopPadding,
    showDateOnlyPanel: _showDateOnlyPanel,
    onToggleDateOnlyPanel: isWeek ? _toggleDateOnlyPanel : null,
  );

  void _toggleDateOnlyPanel() {
    setState(() => _showDateOnlyPanel = !_showDateOnlyPanel);
  }

  Widget _buildWeekTasks(
    List<TaskWithProject> items,
    Set<String> selectedIds,
    double overlayHeight,
  ) => _WeekTasksList(
    items: items,
    selectedIds: selectedIds,
    overlayHeight: overlayHeight,
    anchorDate: widget.viewModel.currentFilterValue.anchorDate,
    horizontal: _weekHorizontal,
    onAddTask: widget.viewModel.currentUiFlags.isFormVisible
        ? null
        : (date) => widget.viewModel.openNewTaskInEditor(
            TaskCreationRequest(startsAt: date.startOfDay),
          ),
    onMove: (drag, target) {
      final source = drag.sourceDay ?? drag.task.startsAt;
      if (source == null) {
        return widget.viewModel.makeTaskDateOnly(drag.task.id, target);
      }
      final moved = moveTaskScheduleToDay(drag.task, source, target);
      return widget.viewModel.scheduleTask(
        moved.id,
        moved.startsAt,
        moved.endsAt,
      );
    },
    onToggleTask: widget.viewModel.toggleTask,
    onEditTask: _openTaskEditor,
    onToggleSelection: widget.viewModel.toggleTaskSelection,
    onDeleteTask: widget.viewModel.deleteTask,
    workLogs: widget.workLogs,
    footer: _buildTaskRefreshButton(),
  );
  Widget _buildHeaderPanel(
    bool isEventMode,
    double tasksScreenWidth, {
    bool isWeek = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: AppSpacing.sm),
        _TasksHeader(
          selectedMode: _kanbanMode
              ? 2
              : widget.viewModel.currentUiFlags.isEventMode
              ? 1
              : 0,
          vm: widget.viewModel,
          tasksScreenWidth: tasksScreenWidth,
          onAddPressed: widget.viewModel.currentUiFlags.isFormVisible
              ? () {
                  widget.viewModel.hideForm();
                  if (!widget.embeddedEditor) widget.viewModel.disableForm();
                }
              : () {
                  if (isEventMode && !isWeek) {
                    widget.viewModel.selectCalendarCreationDate(
                      widget.viewModel.currentFilterValue.anchorDate,
                    );
                  }
                  widget.viewModel.showForm();
                },
          onModeChanged: _onModeChanged,
          onToggleUnscheduled: _toggleUnscheduledOverlay,
          isDateOnlyPanelVisible: _showDateOnlyPanel,
          onToggleDateOnlyPanel: isEventMode && !isWeek
              ? _toggleDateOnlyPanel
              : null,
          onToggleHierarchy: _toggleHierarchyOverlay,
        ),
        const SizedBox(height: AppSpacing.sm),

        StreamBuilder<TaskFilterConfig>(
          stream: widget.viewModel.currentFilter,
          initialData: widget.viewModel.currentFilterValue,
          builder: (context, snapshot) {
            final currentFilter =
                snapshot.data ?? widget.viewModel.currentFilterValue;

            return Column(
              children: [
                if (isEventMode && !isWeek)
                  DateHeader(
                    anchorDate: currentFilter.anchorDate,
                    onDateChange: (value) => widget.viewModel.updateFilter(
                      (old) => old.copyWith(anchorDate: value),
                    ),
                  ),

                if (!isEventMode) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppMargins.sm,
                    ),

                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: SegmentedPillControl(
                            tabs: [
                              context.l10n.dayView,
                              context.l10n.weekView,
                              context.l10n.monthView,
                            ],
                            currentIdx: currentFilter.period.index,
                            onTabChanged: _onPeriodChanged,
                          ),
                        ),
                        if (_kanbanMode) _buildKanbanFilterButton(),
                        if (currentFilter.period == DatePeriod.week &&
                            !_kanbanMode)
                          IconButton(
                            key: const ValueKey('tasks.week-layout'),
                            tooltip: _weekHorizontal
                                ? context.l10n.verticalWeekDays
                                : context.l10n.horizontalWeekDays,
                            onPressed: () => setState(
                              () => _weekHorizontal = !_weekHorizontal,
                            ),
                            icon: Icon(
                              _weekHorizontal
                                  ? Icons.view_agenda_outlined
                                  : Icons.view_week_outlined,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (currentFilter.period == DatePeriod.day) ...[
                    const SizedBox(height: AppSpacing.sm),

                    SizedBox(
                      width: 550,
                      child: CalendarRow(
                        selectedDate: currentFilter.anchorDate,
                        onDaySelected: (date) {
                          widget.viewModel.updateFilter(
                            (old) => old.copyWith(anchorDate: date),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildKanbanFilterButton() => PopupMenuTheme(
    data: AppMenuStyles.popup,
    child: PopupMenuButton<bool>(
      key: const ValueKey('tasks.kanban-filters'),
      tooltip: context.l10n.kanbanFilters,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(
        _showKanbanUnscheduled ? Icons.filter_alt : Icons.filter_alt_outlined,
        color: _showKanbanUnscheduled ? AppColors.primary : null,
      ),
      onSelected: (show) => setState(() => _showKanbanUnscheduled = show),
      itemBuilder: (_) => [
        CheckedPopupMenuItem<bool>(
          value: !_showKanbanUnscheduled,
          checked: _showKanbanUnscheduled,
          child: Text(context.l10n.kanbanShowUndatedTasks),
        ),
      ],
    ),
  );

  Widget _buildTaskForm(
    BuildContext context,
    bool isFormVisible,
    double width,
  ) {
    if (!widget.embeddedEditor) return const SizedBox.shrink();
    double _kFormExpandedHeight = MediaQuery.sizeOf(context).height * 0.8;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 600),
      right: 0,
      width: width,
      curve: Curves.easeInOut,
      bottom: isFormVisible ? 0 : -_kFormExpandedHeight,
      height: _kFormExpandedHeight,
      onEnd: () {
        if (!isFormVisible && mounted) {
          setState(widget.viewModel.disableForm);
        }
      },
      child: widget.viewModel.shouldRenderForm
          ? _buildForm()
          : const SizedBox.shrink(),
    );
  }

  void _openTaskEditor(TaskWithProject item) {
    widget.viewModel.startEditingTask(item);
    widget.viewModel.showForm();
  }

  void _onModeChanged(int index) {
    if (index < 0 || index > 2) return;
    setState(() => _kanbanMode = index == 2);
    if (widget.viewModel.currentUiFlags.isEventMode != (index == 1)) {
      widget.viewModel.toggleEventMode();
    }
  }

  void _onPeriodChanged(int index) {
    if (index < 0 || index >= DatePeriod.values.length) {
      return;
    }

    final period = DatePeriod.values[index];
    widget.viewModel.updateFilter((old) => old.copyWith(period: period));
  }

  Future<void> _submitTask(Task task) async {
    if (widget.viewModel.activeTaskWithProject != null) {
      await widget.viewModel.updateTaskFromEditor(task);
    } else {
      await widget.viewModel.addTask(task);
    }
    widget.viewModel.hideForm();
  }

  static const Gradient maskingFadeGradient = LinearGradient(
    colors: [
      Colors.transparent,
      Colors.black,
      Colors.black,
      Colors.transparent,
    ],
    stops: [0.0, 0.20, 0.96, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return StreamBuilder<TasksUiFlags>(
      stream: widget.viewModel.uiFlags,
      initialData: TasksUiFlags(),
      builder: (context, snapshot) {
        final uiFlags = snapshot.data ?? TasksUiFlags();
        final today = DateTime.now().startOfDay;

        return StreamBuilder<TaskFilterConfig>(
          stream: widget.viewModel.currentFilter,
          initialData: widget.viewModel.currentFilterValue,
          builder: (context, snapshot) {
            final period =
                (snapshot.data ?? widget.viewModel.currentFilterValue).period;
            final overlayHeight =
                _kHeaderHeight +
                _kPeriodTabsHeight +
                AppSpacing.sm * 2 +
                (period == DatePeriod.day && !uiFlags.isEventMode
                    ? _kCalendarHeight + AppSpacing.sm
                    : 0);

            if (isLandscape) {
              return _buildLandscapeLayout(
                overlayHeight,
                today,
                widget.embeddedEditor && uiFlags.isFormVisible,
                uiFlags.isEventMode,
                period,
              );
            }
            return _buildPortraitLayout(
              overlayHeight,
              today,
              uiFlags.isFormVisible,
              uiFlags.isEventMode,
            );
          },
        );
      },
    );
  }

  Widget _buildPortraitLayout(
    double overlayHeight,
    DateTime today,
    bool isFormVisible,
    bool isEventMode,
  ) {
    return Stack(
      alignment: AlignmentDirectional.topCenter,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _kanbanMode || _wideWeek ? double.infinity : 550,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FixedVerticalFadeMask(
              topFade: 100,
              child: isEventMode
                  ? _buildEventBody(false)
                  : _buildTaskBody(overlayHeight, today),
            ),
          ),
        ),
        _buildHeaderPanel(isEventMode, MediaQuery.sizeOf(context).width),
        _buildUnscheduledOverlay(
          today,
          MediaQuery.sizeOf(context).width > 400
              ? 400
              : MediaQuery.sizeOf(context).width,
        ),
        _buildHierarchyOverlay(
          MediaQuery.sizeOf(context).width > 400
              ? 400
              : MediaQuery.sizeOf(context).width,
        ),
        _buildTaskForm(
          context,
          isFormVisible,
          MediaQuery.sizeOf(context).width,
        ),
      ],
    );
  }

  double _panelWidth = 350;
  Widget _buildLandscapeLayout(
    double overlayHeight,
    DateTime today,
    bool isFormVisible,
    bool isEventMode,
    DatePeriod period,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        // Ширина левой части = totalWidth - ширина панели (если видна)
        final leftWidth = isFormVisible
            ? totalWidth -
                  _panelWidth // _panelWidth храним в State
            : totalWidth;

        final isWeek =
            isEventMode &&
            period != DatePeriod.day &&
            leftWidth >= _kWideBreakpoint;

        //print(leftWidth);
        //print(totalWidth);
        //print(_panelWidth);
        return Row(
          children: [
            Expanded(
              child: Stack(
                alignment: AlignmentDirectional.topCenter,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isWeek || _kanbanMode || _wideWeek
                          ? double.infinity
                          : 550,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: isWeek
                          ? _buildEventBody(true)
                          : FixedVerticalFadeMask(
                              topFade: 100,
                              bottomFade: 10,
                              child: isEventMode
                                  ? _buildEventBody(false)
                                  : _buildTaskBody(overlayHeight, today),
                            ),
                    ),
                  ),
                  _buildHeaderPanel(isEventMode, leftWidth, isWeek: isWeek),
                  _buildUnscheduledOverlay(
                    today,
                    leftWidth > 400 ? 400 : leftWidth,
                  ),
                  _buildHierarchyOverlay(leftWidth > 400 ? 400 : leftWidth),
                  if (isFormVisible && leftWidth <= 330)
                    _buildTaskForm(context, isFormVisible, 310),
                ],
              ),
            ),
            if (isFormVisible && leftWidth > 330)
              ResizablePanel(
                initialWidth: _panelWidth,
                minWidth: 310,
                maxWidth: 500,
                onWidthChanged: (w) => setState(() => _panelWidth = w),
                child: _buildForm(forceExpanded: true),
              ),
          ],
        );
      },
    );
  }

  Widget _buildForm({bool forceExpanded = false}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CollapsibleTaskForm(
          workLogs: widget.workLogs,
          watchTasks: widget.viewModel.watchAllTasks,
          onSequenceChange: widget.viewModel.replaceTaskSequenceLink,
          onChanged: (draft) {
            widget.viewModel.draftTask = draft;
          },
          forceExpanded: forceExpanded,
          onFormVisibilityChanged: (value) =>
              widget.onFormVisibilityChanged?.call(value),
          onCancel: () {
            widget.viewModel.hideForm();
            if (forceExpanded) widget.viewModel.disableForm();
          },
          height: forceExpanded
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height * 0.8,
          task: widget.viewModel.draftTask,
          projects: widget.viewModel.watchProjects(),
          isEditMode: widget.viewModel.activeTaskWithProject != null,
          onDelete: (taskId) {
            widget.viewModel.deleteTask(taskId);
            widget.viewModel.hideForm();
            if (forceExpanded) widget.viewModel.disableForm();
          },
          onSubmit: (task) {
            _submitTask(task);
            if (forceExpanded) widget.viewModel.disableForm();
          },
        );
      },
    );
  }
}

//TaskList
class _TaskList extends StatefulWidget {
  const _TaskList({
    super.key,
    required this.items,
    required this.selectedIds,
    required this.overlayHeight,
    required this.today,
    required this.onToggleTask,
    required this.onEditTask,
    required this.onToggleSelection,
    required this.onDeleteTask,
    required this.footer,
    this.workLogs,
  });

  final List<TaskWithProject> items;
  final Set<String> selectedIds;
  final double overlayHeight;
  final DateTime today;
  final ValueChanged<Task> onToggleTask;
  final ValueChanged<TaskWithProject> onEditTask;
  final ValueChanged<Task> onToggleSelection;
  final ValueChanged<String> onDeleteTask;
  final WorkLogsApi? workLogs;
  final Widget footer;

  @override
  State<_TaskList> createState() => _TaskListState();
}

class _TaskListState extends State<_TaskList>
    with SingleTickerProviderStateMixin {
  final _listKey = GlobalKey<AnimatedListState>();
  final _items = <TaskWithProject>[];
  late final _stretch = AnimationController(
    vsync: this,
    upperBound: .04,
    duration: const Duration(milliseconds: 220),
  );
  bool _fitsViewport = false;

  @override
  void dispose() {
    _stretch.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    final fits = notification.metrics.maxScrollExtent <= 0;
    if (fits != _fitsViewport) {
      setState(() => _fitsViewport = fits);
      _stretch.value = 0;
    }
    return false;
  }

  bool _onScroll(ScrollNotification notification) {
    if (!_fitsViewport || notification.depth != 0) return false;
    if (notification is OverscrollNotification &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context)) {
      _stretch.stop();
      final extent = notification.metrics.viewportDimension;
      if (extent > 0) {
        _stretch.value =
            (_stretch.value + notification.overscroll.abs() / extent * .08)
                .clamp(0, _stretch.upperBound);
      }
    } else if (notification is ScrollEndNotification) {
      _stretch.animateBack(0, curve: Curves.easeOutCubic);
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _items.addAll(widget.items);
  }

  @override
  void didUpdateWidget(_TaskList oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldIds = oldWidget.items.map((e) => e.task.id).toSet();
    final newIds = widget.items.map((e) => e.task.id).toSet();

    for (int i = _items.length - 1; i >= 0; i--) {
      if (!newIds.contains(_items[i].task.id)) {
        final removed = _items.removeAt(i);
        _listKey.currentState?.removeItem(
          i,
          (context, animation) => SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildCard(removed),
            ),
          ),
          duration: const Duration(milliseconds: 300),
        );
      }
    }

    for (int i = 0; i < widget.items.length; i++) {
      final newItem = widget.items[i];
      if (!oldIds.contains(newItem.task.id)) {
        _items.insert(i, newItem);
        _listKey.currentState?.insertItem(i);
      } else {
        // КЛЮЧЕВОЙ МОМЕНТ: Заменяем объект в _items, чтобы обновить title, completed статус и т.д.
        final indexInLocalList = _items.indexWhere(
          (e) => e.task.id == newItem.task.id,
        );
        if (indexInLocalList != -1) {
          _items[indexInLocalList] = newItem;
        }
      }
    }

    // Вызываем setState только если данные действительно изменились
    final changed =
        _items.length != widget.items.length ||
        _items.asMap().entries.any((e) => e.value != widget.items[e.key]);
    if (changed) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(
            context,
          ).copyWith(overscroll: !_fitsViewport),
          child: AnimatedBuilder(
            animation: _stretch,
            builder: (context, child) => Transform.scale(
              scaleY: 1 + _stretch.value,
              alignment: Alignment.topCenter,
              child: child,
            ),
            child: AnimatedList(
              key: _listKey,
              primary: false,
              physics: _fitsViewport
                  ? const AlwaysScrollableScrollPhysics()
                  : null,
              initialItemCount: _items.length + 1,
              padding: EdgeInsets.only(
                top: widget.overlayHeight + AppSpacing.sm,
                bottom: AppSpacing.sm,
              ),
              itemBuilder: (context, index, animation) {
                if (index == _items.length) return widget.footer;
                return SizeTransition(
                  sizeFactor: animation,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildCard(_items[index]),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(TaskWithProject item) {
    return TaskDraggable(
      task: item.task,
      child: TaskCard(
        key: ValueKey(item.task.id),
        workLogs: widget.workLogs,
        task: item.task,
        indicator: _taskRangeIndicator(context, item.task),
        leftBorderColor: item.project != null
            ? parseHexColor(item.project!.color)
            : null,
        isOverdue: item.task.dueDate?.isBefore(widget.today) ?? false,
        onCheckChanged: () => widget.onToggleTask(item.task),
        onTap: () => widget.onEditTask(item),
        onDelete: () => widget.onDeleteTask(item.task.id),
        swipeToDelete: false,
        projectTitle: item.project?.name,
        isSelected: widget.selectedIds.contains(item.task.id),
        onSelected: () => widget.onToggleSelection(item.task),
      ),
    );
  }
}

//Week view
class _WeekTasksList extends StatefulWidget {
  const _WeekTasksList({
    required this.items,
    required this.selectedIds,
    required this.overlayHeight,
    required this.anchorDate,
    required this.horizontal,
    required this.onAddTask,
    required this.onMove,
    required this.onToggleTask,
    required this.onEditTask,
    required this.onToggleSelection,
    required this.onDeleteTask,
    required this.footer,
    this.workLogs,
  });
  final List<TaskWithProject> items;
  final Set<String> selectedIds;
  final double overlayHeight;
  final DateTime anchorDate;
  final bool horizontal;
  final ValueChanged<DateTime>? onAddTask;
  final Future<void> Function(TaskDrag, DateTime) onMove;
  final ValueChanged<Task> onToggleTask;
  final ValueChanged<TaskWithProject> onEditTask;
  final ValueChanged<Task> onToggleSelection;
  final ValueChanged<String> onDeleteTask;
  final WorkLogsApi? workLogs;
  final Widget footer;

  @override
  State<_WeekTasksList> createState() => _WeekTasksListState();
}

class _WeekTaskMove {
  _WeekTaskMove(this.task);

  final Task task;
  bool saving = true;

  bool matches(Task task) =>
      task.startsAt == this.task.startsAt && task.endsAt == this.task.endsAt;
}

class _WeekTasksListState extends State<_WeekTasksList> {
  final _pendingMoves = <String, _WeekTaskMove>{};
  final _cardKeys = <(String, int), GlobalKey>{};

  Key _cardKey(Task task, DateTime day) {
    final start = task.startsAt!;
    final offset = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    return _cardKeys.putIfAbsent((task.id, offset), GlobalKey.new);
  }

  @override
  void didUpdateWidget(covariant _WeekTasksList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tasks = {for (final item in widget.items) item.task.id: item.task};
    _pendingMoves.removeWhere((id, moved) {
      final saved = tasks[id];
      return saved == null || (!moved.saving && moved.matches(saved));
    });
    _cardKeys.removeWhere((key, _) => !tasks.containsKey(key.$1));
  }

  Future<void> _move(TaskDrag drag, DateTime target) async {
    final id = drag.task.id;
    final source = drag.sourceDay ?? drag.task.startsAt;
    final preview =
        source != null && widget.items.any((item) => item.task.id == id)
        ? _WeekTaskMove(moveTaskScheduleToDay(drag.task, source, target))
        : null;
    if (preview != null) setState(() => _pendingMoves[id] = preview);
    try {
      await widget.onMove(drag, target);
      if (!mounted || !identical(_pendingMoves[id], preview)) return;
      preview?.saving = false;
      if (preview != null &&
          widget.items.any(
            (item) => item.task.id == id && preview.matches(item.task),
          )) {
        setState(() => _pendingMoves.remove(id));
      }
    } catch (_) {
      if (!mounted) return;
      if (identical(_pendingMoves[id], preview)) {
        setState(() => _pendingMoves.remove(id));
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.taskMoveError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final anchorDate = widget.anchorDate;
    final items = widget.items;
    final horizontal = widget.horizontal;
    final selectedIds = widget.selectedIds;
    final overlayHeight = widget.overlayHeight;
    final onToggleTask = widget.onToggleTask;
    final onEditTask = widget.onEditTask;
    final onToggleSelection = widget.onToggleSelection;
    final onDeleteTask = widget.onDeleteTask;
    final workLogs = widget.workLogs;
    final onAddTask = widget.onAddTask;
    final days = getDatesForWeek(anchorDate);
    final today = DateUtils.dateOnly(DateTime.now());
    final grouped = <DateTime, List<TaskWithProject>>{};
    for (final stored in items) {
      final pending = _pendingMoves[stored.task.id];
      final item = pending == null
          ? stored
          : TaskWithProject(
              task: stored.task.copyWith(
                startsAt: Wrapped(pending.task.startsAt),
                endsAt: Wrapped(pending.task.endsAt),
              ),
              project: stored.project,
            );
      final start = item.task.startsAt;
      if (start == null) continue;
      final end = item.task.endsAt;
      final last = end != null && !end.isBefore(start) ? end : start;
      for (final day in days) {
        final date = DateUtils.dateOnly(day);
        if (!date.isBefore(DateUtils.dateOnly(start)) &&
            !date.isAfter(DateUtils.dateOnly(last))) {
          grouped.putIfAbsent(date, () => []).add(item);
        }
      }
    }
    Widget section(DateTime day) => _WeekDaySection(
      date: DateUtils.dateOnly(day),
      isToday: DateUtils.isSameDay(day, today),
      horizontal: horizontal,
      items: grouped[DateUtils.dateOnly(day)] ?? const [],
      selectedIds: selectedIds,
      onAddTask: onAddTask == null ? null : () => onAddTask(day),
      onMove: _move,
      cardKey: (task) => _cardKey(task, day),
      onToggleTask: onToggleTask,
      onEditTask: onEditTask,
      onToggleSelection: onToggleSelection,
      onDeleteTask: onDeleteTask,
      workLogs: workLogs,
    );
    if (!horizontal) {
      return ListView.builder(
        key: const ValueKey('tasks.week.vertical'),
        padding: EdgeInsets.only(top: overlayHeight, bottom: AppSpacing.sm),
        itemCount: days.length + 1,
        itemBuilder: (_, index) =>
            index == days.length ? widget.footer : section(days[index]),
      );
    }
    const gap = AppSpacing.sm;
    const minDayWidth = 160.0;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              top: overlayHeight + AppSpacing.sm,
              bottom: 8,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final gapsWidth = gap * (days.length - 1);
                final width = ((constraints.maxWidth - gapsWidth) / days.length)
                    .clamp(minDayWidth, double.infinity);
                return SingleChildScrollView(
                  key: const ValueKey('tasks.week.horizontal'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < days.length; i++) ...[
                        if (i != 0) const SizedBox(width: gap),
                        SizedBox(width: width, child: section(days[i])),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        widget.footer,
      ],
    );
  }
}

class _WeekDaySection extends StatelessWidget {
  static const _horizontalTaskSpacing = 6.0;

  const _WeekDaySection({
    required this.date,
    required this.isToday,
    required this.horizontal,
    required this.items,
    required this.selectedIds,
    required this.onAddTask,
    required this.onMove,
    required this.cardKey,
    required this.onToggleTask,
    required this.onEditTask,
    required this.onToggleSelection,
    required this.onDeleteTask,
    this.workLogs,
  });
  final DateTime date;
  final bool isToday;
  final bool horizontal;
  final List<TaskWithProject> items;
  final Set<String> selectedIds;
  final VoidCallback? onAddTask;
  final void Function(TaskDrag, DateTime) onMove;
  final Key Function(Task) cardKey;
  final ValueChanged<Task> onToggleTask;
  final ValueChanged<TaskWithProject> onEditTask;
  final ValueChanged<Task> onToggleSelection;
  final ValueChanged<String> onDeleteTask;
  final WorkLogsApi? workLogs;

  Widget _card(TaskWithProject item) => RepaintBoundary(
    key: cardKey(item.task),
    child: LayoutBuilder(
      builder: (context, constraints) => TaskWorkLogsBuilder(
        taskId: item.task.id,
        repository: workLogs,
        compact: horizontal,
        builder: (footer) {
          Widget card() => TaskCard(
            key: ValueKey(item.task.id),
            compact: horizontal,
            footer: footer,
            task: item.task,
            indicator: _taskRangeIndicator(
              context,
              item.task,
              size: horizontal ? 13 : 18,
            ),
            leftBorderColor: item.project == null
                ? null
                : parseHexColor(item.project!.color),
            onCheckChanged: () => onToggleTask(item.task),
            onTap: () => onEditTask(item),
            onDelete: horizontal ? null : () => onDeleteTask(item.task.id),
            swipeToDelete: false,
            projectTitle: item.project?.name,
            isSelected: selectedIds.contains(item.task.id),
            onSelected: () => onToggleSelection(item.task),
          );
          return Padding(
            padding: EdgeInsets.only(
              bottom: horizontal ? _horizontalTaskSpacing : AppSpacing.sm,
            ),
            child: TaskDraggable(
              key: ValueKey(('week.task', date, item.task.id)),
              task: item.task,
              sourceDay: date,
              feedback: Material(
                key: ValueKey(('week.feedback', date, item.task.id)),
                color: Colors.transparent,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.primary, width: 1.2),
                    ),
                    child: card(),
                  ),
                ),
              ),
              child: card(),
            ),
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DragTarget<TaskDrag>(
    key: ValueKey(('week.day', date)),
    onWillAcceptWithDetails: (details) => !DateUtils.isSameDay(
      details.data.sourceDay ?? details.data.task.startsAt,
      date,
    ),
    onAcceptWithDetails: (details) => onMove(details.data, date),
    builder: (context, candidates, _) {
      final dateLabel = MaterialLocalizations.of(
        context,
      ).formatMediumDate(date);
      final color = candidates.isNotEmpty
          ? taskDropFill(AppColors.surfaceContainerLow)
          : AppColors.surfaceContainerLow;
      final header = Padding(
        padding: EdgeInsets.only(
          top: horizontal ? AppSpacing.lg : AppSpacing.xl,
          left: 4,
          bottom: AppSpacing.xs,
        ),
        child: Row(
          children: [
            if (isToday) ...[
              Icon(
                Icons.circle,
                size: horizontal ? 6 : 8,
                color: AppColors.primaryContainer,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  dateLabel.replaceRange(0, 1, dateLabel[0].toUpperCase()),
                  style: AppTypography.headlineLgMobile.copyWith(
                    fontSize: horizontal ? 16 : null,
                    color: isToday
                        ? AppColors.primaryContainer
                        : AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (horizontal)
              SizedBox(
                width: 28,
                height: 22,
                child: IconButton(
                  key: ValueKey(('week.add-task', date)),
                  tooltip: '${context.l10n.addTask} · $dateLabel',
                  onPressed: onAddTask,
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  icon: const Icon(Icons.add_rounded),
                ),
              ),
          ],
        ),
      );
      final empty = Padding(
        padding: const EdgeInsets.fromLTRB(8, 36, 8, 8),
        child: Text(
          context.l10n.noTasks,
          style: AppTypography.bodySm.copyWith(
            color: AppColors.onSurfaceVariant.withValues(alpha: .5),
          ),
        ),
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: horizontal || candidates.isNotEmpty
              ? color
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: horizontal || candidates.isNotEmpty
              ? Border.all(
                  color: candidates.isEmpty
                      ? AppColors.borderGlass
                      : AppColors.primary,
                )
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontal ? 6 : 8,
            //vertical: 16
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 8),
                  if (!horizontal) header,
                  if (horizontal)
                    Expanded(
                      child: ClipRect(
                        child: ScrollConfiguration(
                          behavior: AppScrollBehavior(fadeColor: color),
                          child: items.isEmpty
                              ? Align(
                                  alignment: Alignment.topLeft,
                                  child: empty,
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: _horizontalTaskSpacing + 24,
                                  ),
                                  itemCount: items.length,
                                  itemBuilder: (_, index) =>
                                      _card(items[index]),
                                ),
                        ),
                      ),
                    )
                  else if (items.isEmpty)
                    empty
                  else
                    ...items.map(_card),
                ],
              ),
              if (horizontal) header,
            ],
          ),
        ),
      );
    },
  );
}

// Header elements
class _TasksHeader extends StatelessWidget {
  const _TasksHeader({
    required this.onAddPressed,
    required this.onModeChanged,
    required this.vm,
    required this.tasksScreenWidth,
    required this.onToggleUnscheduled,
    required this.isDateOnlyPanelVisible,
    this.onToggleDateOnlyPanel,
    required this.onToggleHierarchy,
    required this.selectedMode,
  });
  final TasksViewModel vm;
  final VoidCallback onAddPressed;
  final ValueChanged<int> onModeChanged;
  final double tasksScreenWidth;
  final VoidCallback onToggleUnscheduled;
  final bool isDateOnlyPanelVisible;
  final VoidCallback? onToggleDateOnlyPanel;
  final VoidCallback onToggleHierarchy;
  final int selectedMode;

  @override
  Widget build(BuildContext context) {
    final hasPanelToggle = onToggleDateOnlyPanel != null;
    final l10n = context.l10n;
    final compact = hasPanelToggle && tasksScreenWidth < 400;
    final density = compact ? VisualDensity.compact : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppMargins.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (MediaQuery.orientationOf(context) == Orientation.portrait)
            SettingsButton(visualDensity: density),
          Badge(
            label: StreamBuilder<TaskScreenState>(
              stream: vm.state,
              initialData: const TasksLoading(),
              builder: (context, snap) {
                final state = snap.data ?? const TasksLoading();
                final count = state.maybeWhen(
                  loaded: (_, _, _, _, unscheduled) => unscheduled.length,
                  orElse: () => 0,
                );
                return Text(
                  count.toString(),
                  style: const TextStyle(fontSize: 10),
                );
              },
            ),
            child: IconButton(
              visualDensity: density,
              tooltip: l10n.unscheduledTasks,
              onPressed: onToggleUnscheduled,
              icon: const Icon(Icons.inbox_rounded, color: Colors.white),
            ),
          ),
          if (hasPanelToggle)
            IconButton(
              visualDensity: density,
              tooltip: isDateOnlyPanelVisible
                  ? l10n.hideTasksWithoutTime
                  : l10n.showTasksWithoutTime,
              icon: const Icon(Icons.event_note_outlined, size: 20),
              selectedIcon: const Icon(Icons.event_note, size: 20),
              isSelected: isDateOnlyPanelVisible,
              onPressed: onToggleDateOnlyPanel,
            ),
          if (tasksScreenWidth > (hasPanelToggle ? 450 : 410))
            IconButton(
              tooltip: l10n.hierarchy,
              onPressed: onToggleHierarchy,
              icon: const Icon(Icons.account_tree_rounded, color: Colors.white),
            ),
          Spacer(),
          SizedBox(
            width: compact ? 120 : 150,
            child: PillSwitcher(
              selectedIndex: selectedMode,
              outerPadding: 1,
              paddingBetweenOptions: 1,
              innerPadding: 1,
              options: [
                Tooltip(
                  message: l10n.taskListView,
                  child: const Icon(Icons.check_box),
                ),
                Tooltip(
                  message: l10n.taskCalendarView,
                  child: const Icon(Icons.event),
                ),
                Tooltip(
                  message: l10n.taskKanbanView,
                  child: const Icon(Icons.view_kanban_outlined),
                ),
              ],
              onSelectionChanged: onModeChanged,
            ),
          ),
          Spacer(),
          GlassPanel(
            padding: EdgeInsets.all(4),
            child: Row(
              children: [
                StreamBuilder(
                  stream: vm.state,
                  builder: (_, snap) {
                    Widget? ico;
                    if (snap.hasData) {
                      snap.data!.when(
                        loading: () {},
                        empty: (_, _) {},
                        loaded: (_, selected, _, _, _) {
                          if (selected.isEmpty) return null;

                          final screenWidth = tasksScreenWidth;
                          //MediaQuery.sizeOf(context).width
                          final int maxVisibleActions = switch (screenWidth) {
                            < 450 => 1,
                            < 500 => 2,
                            < 600 => 3,
                            _ => 4, // Для больших экранов
                          };

                          // Список всех имеющихся действий
                          final actions = [
                            PopUpMenuAction(
                              icon: Icons.clear,
                              label: l10n.clearSelection,
                              onTap: () => vm.clearTaskSelection(),
                            ),
                            PopUpMenuAction(
                              icon: Icons.delete_forever,
                              label: l10n.delete,
                              onTap: () => vm.deleteSelectedTask().then(
                                (_) => vm.clearTaskSelection(),
                              ),
                            ),
                            PopUpMenuAction(
                              icon: Icons.done_all,
                              label: l10n.markDone,
                              onTap: () => vm.markSelectedAsDone().then(
                                (_) => vm.clearTaskSelection(),
                              ),
                            ),
                            // Сюда можно добавлять новые кнопки (например: Архив, Завершить и т.д.)
                          ];

                          final bool isOverflowed =
                              actions.length > maxVisibleActions;
                          final visibleActions = isOverflowed
                              ? actions.take(maxVisibleActions - 1).toList()
                              : actions;
                          final overflowActions = isOverflowed
                              ? actions.skip(maxVisibleActions - 1).toList()
                              : <PopUpMenuAction>[];

                          ico = Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 1. Отображаем основные (видимые) кнопки
                              ...visibleActions.map(
                                (action) => IconButton(
                                  style: IconButton.styleFrom(
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: action.onTap,
                                  tooltip: action.label,
                                  icon: Icon(action.icon),
                                ),
                              ),

                              // 2. Отображаем меню "3 точки" для переполнения
                              if (isOverflowed)
                                GlassPopUpMenuButton(
                                  overflowActions: overflowActions,
                                ),
                              // 3. Счетчик выделенных элементов
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  selected.length.toString(),
                                  style: AppTypography.bodyMd,
                                ),
                              ),
                            ],
                          );
                        },
                        error: (_) {},
                      );
                    }

                    return AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      child: ico ?? const SizedBox.shrink(),
                    );
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.all(5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onAddPressed,
                  child: Tooltip(
                    message: l10n.addTask,
                    child: const Icon(Icons.add),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CalendarRow extends StatefulWidget {
  const CalendarRow({
    super.key,
    required this.selectedDate,
    required this.onDaySelected,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDaySelected;

  @override
  State<CalendarRow> createState() => _CalendarRowState();
}

class _CalendarRowState extends State<CalendarRow> {
  static const _weekSwipeThreshold = 72.0;
  final _controller = ScrollController();
  double _dragOverflow = 0;
  double _wheelOverflow = 0;
  bool _wheelChangedWeek = false;
  Timer? _wheelIdle;

  @override
  void dispose() {
    _wheelIdle?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CalendarRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldWeek = getWeekStart(oldWidget.selectedDate);
    final newWeek = getWeekStart(widget.selectedDate);
    if (oldWeek == newWeek) return;
    _dragOverflow = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.jumpTo(
        newWeek.isAfter(oldWeek) ? 0 : _controller.position.maxScrollExtent,
      );
    });
  }

  void _changeWeek(double overflow) {
    final date = widget.selectedDate;
    widget.onDaySelected(
      DateTime(date.year, date.month, date.day + (overflow > 0 ? 7 : -7)),
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _dragOverflow = 0;
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      final delta = notification.overscroll;
      if (delta.sign != _dragOverflow.sign) _dragOverflow = 0;
      _dragOverflow += delta;
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      _dragOverflow = 0;
    } else if (notification is ScrollEndNotification) {
      final overflow = _dragOverflow;
      _dragOverflow = 0;
      if (overflow.abs() >= _weekSwipeThreshold) _changeWeek(overflow);
    }
    return false;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_controller.hasClients) return;
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final shift =
        keys.contains(LogicalKeyboardKey.shiftLeft) ||
        keys.contains(LogicalKeyboardKey.shiftRight);
    var delta = shift ? event.scrollDelta.dy : event.scrollDelta.dx;
    final position = _controller.position;
    if (position.axisDirection == AxisDirection.left) delta = -delta;
    if (delta == 0) return;
    _wheelIdle?.cancel();
    _wheelIdle = Timer(const Duration(milliseconds: 220), () {
      _wheelOverflow = 0;
      _wheelChangedWeek = false;
    });
    final atEdge = delta > 0
        ? position.pixels >= position.maxScrollExtent
        : position.pixels <= position.minScrollExtent;
    if (!atEdge) {
      _wheelOverflow = 0;
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!mounted || _wheelChangedWeek) return;
      if (delta.sign != _wheelOverflow.sign) _wheelOverflow = 0;
      _wheelOverflow += delta;
      if (_wheelOverflow.abs() >= _weekSwipeThreshold) {
        _wheelChangedWeek = true;
        _wheelOverflow = 0;
        _changeWeek(delta);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final weekDates = getDatesForWeek(widget.selectedDate);
    final weekdayFormat = context.dateFormat('E');

    // The date cells blur the task list behind this overlay. Viewport effects
    // isolate that backdrop in an offscreen layer, so keep this strip unfiltered.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: SizedBox(
        height: 90,
        child: Listener(
          onPointerSignal: _onPointerSignal,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView.separated(
              controller: _controller,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppMargins.sm),
              clipBehavior: Clip.hardEdge,
              scrollDirection: Axis.horizontal,
              itemCount: weekDates.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final date = weekDates[index];
                final isSelected = date.startOfDay.isAtSameMomentAs(
                  widget.selectedDate.startOfDay,
                );

                return DateTimelineCard(
                  weekday: weekdayFormat.format(date).toUpperCase(),
                  day: '${date.day}',
                  isSelected: isSelected,
                  onTap: () => widget.onDaySelected(date),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
