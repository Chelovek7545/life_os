import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:life_os/l10n/l10n.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/core/ui/fixed_fade_mask.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'date_header.dart';
import 'timeline.dart';

/// Connects the existing timeline to a screen-owned tasks model.
class TaskCalendar extends StatefulWidget {
  const TaskCalendar({
    super.key,
    required this.viewModel,
    required this.isWeek,
    required this.topPadding,
    this.onOpenTask,
    this.includeTask,
    this.showDayHeader = false,
    this.showDurationPanel = true,
    this.showWeekNavigation = true,
    this.showUnscheduledToggle = false,
    this.showDateOnlyPanel,
    this.onToggleDateOnlyPanel,
  });
  final TasksViewModel viewModel;
  final bool isWeek;
  final double topPadding;
  final ValueChanged<Task>? onOpenTask;
  final bool Function(TaskWithProject)? includeTask;
  final bool showDayHeader;
  final bool showDurationPanel, showWeekNavigation;
  final bool showUnscheduledToggle;
  final bool? showDateOnlyPanel;
  final VoidCallback? onToggleDateOnlyPanel;

  @override
  State<TaskCalendar> createState() => TaskCalendarState();
}

class TaskCalendarState extends State<TaskCalendar> {
  static const _dayHeaderSpace = 80.0;
  final _schedulePreviews = <String, Task>{};

  bool _sameSchedule(Task a, Task b) =>
      a.startsAt == b.startsAt &&
      a.endsAt == b.endsAt &&
      listEquals(a.selectedDates, b.selectedDates);

  Future<void> _changeSchedule(
    Task preview,
    Future<void> Function() save,
  ) async {
    setState(() => _schedulePreviews[preview.id] = preview);
    try {
      await save();
      // The write can finish before the query publishes its new snapshot.
    } catch (_) {
      if (mounted && identical(_schedulePreviews[preview.id], preview)) {
        setState(() => _schedulePreviews.remove(preview.id));
      }
      rethrow;
    }
  }

  List<TaskWithProject> _applySchedulePreviews(List<TaskWithProject> items) {
    if (_schedulePreviews.isEmpty) return items;
    final byId = {for (final item in items) item.task.id: item.task};
    _schedulePreviews.removeWhere((id, preview) {
      final saved = byId[id];
      return saved == null || _sameSchedule(saved, preview);
    });
    return [
      for (final item in items)
        if (_schedulePreviews[item.task.id] case final preview?)
          TaskWithProject(
            project: item.project,
            task: item.task.copyWith(
              startsAt: Wrapped(preview.startsAt),
              endsAt: Wrapped(preview.endsAt),
              selectedDates: preview.selectedDates,
            ),
          )
        else
          item,
    ];
  }

  Stream<List<Task>> _watchUnscheduled() => widget.viewModel.state.map(
    (state) => state is TasksLoaded
        ? [for (final item in state.unscheduledTasks) item.task]
        : const <Task>[],
  );

  // Browsing weeks changes the query period, but keeps the chosen day intact.
  late DateTime _lastAnchorDate =
      widget.viewModel.currentFilterValue.anchorDate;
  late DateTime _selectedDate = _lastAnchorDate;

  @override
  void didUpdateWidget(covariant TaskCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      _schedulePreviews.clear();
      _lastAnchorDate = widget.viewModel.currentFilterValue.anchorDate;
      _selectedDate = _lastAnchorDate;
    }
  }

  void browseWeek(DateTime date) => _changeWeek(date);

  void _changeWeek(DateTime date) {
    _lastAnchorDate = date;
    widget.viewModel.updateFilter((old) => old.copyWith(anchorDate: date));
    widget.viewModel.selectCalendarCreationDate(_selectedDate);
  }

  void _selectDay(DateTime date) {
    setState(() => _selectedDate = date);
    _changeWeek(date);
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action, {
    bool propagateError = false,
  }) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskSaveError)));
      }
      if (propagateError) rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<TaskWithProject>>(
    stream: widget.viewModel.watchCalendarTasks(
      bufferDays: widget.isWeek ? TimelineBody.weekBufferDays : 0,
      period: widget.isWeek ? DatePeriod.week : DatePeriod.day,
    ),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text(context.l10n.calendarLoadError));
      }
      final date = widget.viewModel.currentFilterValue.anchorDate;
      final all = _applySchedulePreviews(snapshot.data ?? <TaskWithProject>[]);
      final items = all.where((item) {
        if (widget.includeTask != null && !widget.includeTask!(item))
          return false;
        return widget.isWeek || item.task.occursOn(date);
      }).toList();
      if (date != _lastAnchorDate) {
        // Date controls outside the calendar still explicitly select a day.
        _lastAnchorDate = date;
        _selectedDate = date;
      }
      final hasDayHeader = !widget.isWeek && widget.showDayHeader;
      final dayHeaderSpace = hasDayHeader
          ? MediaQuery.textScalerOf(
              context,
            ).clamp(minScaleFactor: 1).scale(_dayHeaderSpace)
          : 0.0;
      final timeline = TimelineBody(
        key: ObjectKey(widget.viewModel),
        showDurationPanel: widget.showDurationPanel,
        showWeekNavigation: widget.showWeekNavigation,
        showDateOnlyPanel: widget.showDateOnlyPanel,
        onToggleDateOnlyPanel: widget.onToggleDateOnlyPanel,
        watchUnscheduled: widget.isWeek && widget.showUnscheduledToggle
            ? _watchUnscheduled
            : null,
        dateOnlyTasks: [
          for (final item in items)
            if (item.task.selectedDates.isNotEmpty ||
                (item.task.startsAt?.isDateOnly ?? false) ||
                isCalendarRange(item.task))
              item.task,
        ],
        onOpenTask: widget.onOpenTask ?? widget.viewModel.openTaskInEditor,
        onRangeChanged: (task, start, end) => _run(
          context,
          () => widget.viewModel.scheduleTask(task.id, start, end),
          propagateError: true,
        ),
        onDayTaskMoved: (task, source, target) => _run(
          context,
          () => _changeSchedule(
            moveTaskScheduleToDay(task, source, target),
            () => widget.viewModel.moveTaskToDay(task.id, source, target),
          ),
        ),
        onEventToDay: (task, day) => _run(
          context,
          () => _changeSchedule(
            task.copyWith(
              startsAt: Wrapped(
                DateTime(day.year, day.month, day.day, 0, 0, 0, 1),
              ),
              endsAt: const Wrapped(null),
            ),
            () => widget.viewModel.makeTaskDateOnly(task.id, day),
          ),
        ),
        events: [
          for (final item in items)
            if (item.task.selectedDates.isEmpty &&
                !isCalendarRange(item.task) &&
                item.task.startsAt != null &&
                !item.task.startsAt!.isDateOnly)
              TaskEvent(
                task: item.task,
                title: item.task.title,
                date: item.task.startsAt,
                startMinutes: item.task.startsAt!.durationInMinutes,
                durationMinutes: item.task.duration.inMinutes,
                isCompleted: item.task.isCompleted,
                accentColor: item.project != null
                    ? parseHexColor(item.project!.color)
                    : widget.isWeek
                    ? context.colors.primaryContainer
                    : context.colors.onSurface,
              ),
        ],
        weekStart: widget.isWeek ? getWeekStart(date) : null,
        anchorDate: widget.isWeek ? _selectedDate : date,
        onWeekChange: widget.isWeek ? _changeWeek : null,
        onDaySelected: widget.isWeek ? _selectDay : null,
        topPadding: widget.topPadding + dayHeaderSpace,
        onEventChanged: (task, {startMinutes, durationMinutes, newDate}) =>
            _run(
              context,
              () => widget.viewModel.rescheduleTask(
                task.id,
                startMinutes: startMinutes,
                durationMinutes: durationMinutes,
                newDate: newDate,
              ),
              propagateError: true,
            ),
        onExternalDrop: (task, startsAt, endsAt) => _run(
          context,
          () => _changeSchedule(
            task.copyWith(startsAt: Wrapped(startsAt), endsAt: Wrapped(endsAt)),
            () => widget.viewModel.scheduleTask(task.id, startsAt, endsAt),
          ),
        ),
        onToggleTask: (task) =>
            _run(context, () => widget.viewModel.toggleTask(task)),
        taskFormProjects: widget.viewModel.watchProjects(),
        onSubmitNewTask: widget.viewModel.addTask,
      );
      if (!hasDayHeader) return timeline;
      return Stack(
        fit: StackFit.expand,
        children: [
          FixedVerticalFadeMask(
            topFade: dayHeaderSpace + 20,
            bottomFade: 10,
            child: timeline,
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DateHeader(anchorDate: date, onDateChange: _selectDay),
          ),
        ],
      );
    },
  );
}
