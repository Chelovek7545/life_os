import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:projects_api/projects_api.dart';
import 'dart:async';
import 'dart:math' as math;
import 'duration_task_strip.dart';
import 'duration_task_layout.dart';
import 'duration_panel_resize_handle.dart';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/ui/fixed_fade_mask.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/core/ui/task_drag.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:tasks_api/tasks_api.dart' show Task;

import 'mini_task_form.dart';
import 'calendar_task_hint.dart';

const _startHour = 0;
const _endHour = 24;

const _defaultHourHeight = 140.0;
const _weekHourHeight = 56.0;
const _minHourHeight = 40.0;
const _maxHourHeight = 240.0;

const _leftLabelWidth = 52.0;
const _minDayWidth = 150.0;
Color _weekGridLine(BuildContext context) => context.colors.isDark
    ? const Color(0x17FFFFFF)
    : context.colors.onSurface.withAlpha(0x17);
Color _weekGridSurface(BuildContext context) =>
    context.colors.isDark ? const Color(0xFF191717) : context.colors.surface;
Color _weekPanelTint(BuildContext context) => context.colors.isDark
    ? const Color(0xB3211E1E)
    : context.colors.surfaceContainerLow.withAlpha(0xB3);

const _snapMinutes = 15;
const _resizeHandleHeight = 18.0;
const _minDurationMinutes = 15;

const _weekBufferDays = TimelineBody.weekBufferDays;
const _weekTotalDays = _weekBufferDays * 2 + 7;

const _minDayWidthScale = 0.5;
const _maxDayWidthScale = 3.0;

const _kDraftFormWidth = 260.0;
const _kDraftFormHeight = 170.0;

bool isCalendarRange(Task task) =>
    task.selectedDates.isEmpty &&
    task.startsAt != null &&
    task.endsAt != null &&
    task.endsAt!.isAfter(task.startsAt!) &&
    !DateUtils.isSameDay(task.startsAt, task.endsAt);

class TaskEvent {
  const TaskEvent({
    required this.task,
    required this.title,
    required this.startMinutes,
    required this.durationMinutes,
    this.date,
    this.isCompleted = false,
    this.accentColor = const Color(0xFF2A2A2A),
  });

  final Task task;
  final String title;
  final int startMinutes;
  final int durationMinutes;
  final DateTime? date;
  final bool isCompleted;
  final Color accentColor;

  int get endMinutes => startMinutes + durationMinutes;

  TimeOfDay get startTime =>
      TimeOfDay(hour: (startMinutes ~/ 60) % 24, minute: startMinutes % 60);

  TimeOfDay get endTime =>
      TimeOfDay(hour: (endMinutes ~/ 60) % 24, minute: endMinutes % 60);

  TaskEvent copyWith({
    int? startMinutes,
    int? durationMinutes,
    bool? isCompleted,
    DateTime? date,
  }) {
    return TaskEvent(
      task: task,
      title: title,
      startMinutes: startMinutes ?? this.startMinutes,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      date: date ?? this.date,
      isCompleted: isCompleted ?? this.isCompleted,
      accentColor: accentColor,
    );
  }
}

class TimelineBody extends StatefulWidget {
  static const weekBufferDays = 7;
  const TimelineBody({
    super.key,
    required this.events,
    required this.onEventChanged,
    required this.onToggleTask,
    required this.topPadding,
    this.dateOnlyTasks = const [],
    this.onOpenTask,
    this.onDayTaskMoved,
    this.onRangeChanged,
    this.showDurationPanel = true,
    this.showWeekNavigation = true,
    this.onEventToDay,
    this.weekStart,
    this.anchorDate,
    this.onWeekChange,
    this.onDaySelected,
    this.taskFormProjects,
    this.onSubmitNewTask,
    this.onExternalDrop,
    this.watchUnscheduled,
    this.showDateOnlyPanel,
    this.onToggleDateOnlyPanel,
  });

  final bool showDurationPanel, showWeekNavigation;
  final List<TaskEvent> events;
  final List<Task> dateOnlyTasks;
  final Stream<List<Task>> Function()? watchUnscheduled;
  final bool? showDateOnlyPanel;
  final VoidCallback? onToggleDateOnlyPanel;
  final ValueChanged<Task>? onOpenTask;
  final void Function(Task task, DateTime sourceDay, DateTime targetDay)?
  onDayTaskMoved;
  final void Function(Task task, DateTime day)? onEventToDay;
  final Future<void> Function(Task, DateTime, DateTime)? onRangeChanged;
  final double topPadding;
  final DateTime? weekStart;
  final DateTime? anchorDate;
  final ValueChanged<DateTime>? onWeekChange;
  final ValueChanged<DateTime>? onDaySelected;
  final Stream<List<Project>>? taskFormProjects;
  final Future<void> Function(Task task)? onSubmitNewTask;
  final FutureOr<void> Function(
    Task task, {
    int? startMinutes,
    int? durationMinutes,
    DateTime? newDate,
  })
  onEventChanged;
  final void Function(Task task) onToggleTask;
  final void Function(Task task, DateTime startsAt, DateTime endsAt)?
  onExternalDrop;

  @override
  State<TimelineBody> createState() => _TimelineBodyState();
}

class _TimelineBodyState extends State<TimelineBody>
    with SingleTickerProviderStateMixin {
  final _pendingEventPlacements = <String, (TaskEvent, TaskEvent)>{};
  bool _localDateOnlyPanelVisible = true;
  bool get _dateOnlyPanelVisible =>
      widget.showDateOnlyPanel ?? _localDateOnlyPanelVisible;
  bool get _canToggleDateOnlyPanel =>
      widget.onToggleDateOnlyPanel != null || widget.showDateOnlyPanel == null;
  Stream<List<Task>>? _unscheduled;
  final _panelTasksByDay = <DateTime, List<Task>>{};
  int _panelMaxCount = 0;
  double? _panelHeight;
  double _panelMaxHeight = 360;
  final _dayPanelKey = GlobalKey();
  final _timedDragFeedbackVisible = ValueNotifier(true);
  DateTime? _hoveredPanelDay;
  bool get _showPanelDropTargets =>
      _dropTask != null &&
      (widget.onEventToDay != null || widget.onDayTaskMoved != null);

  Offset? _dayPanelPoint(Offset global) {
    if (!_dateOnlyPanelVisible) return null;
    final box = _dayPanelKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final local = box.globalToLocal(global);
    return (Offset.zero & box.size).contains(local) ? local : null;
  }

  DateTime? _panelDropDayAt(Offset local) {
    if (local.dx < _leftLabelWidth) return null;
    final week = widget.weekStart;
    if (week == null) return _dateOnly(widget.anchorDate ?? DateTime.now());
    if (_lastColumnWidth <= 0) return null;
    final offset = _horizontalController.hasClients
        ? _horizontalController.offset
        : 0.0;
    final index = ((local.dx - _leftLabelWidth + offset) / _lastColumnWidth)
        .floor();
    return index >= 0 && index < _weekTotalDays
        ? _addDays(_visibleStart(week), index)
        : null;
  }

  void _indexPanelTasks() {
    _panelTasksByDay.clear();
    _panelMaxCount = 0;
    final week = widget.weekStart;
    final first = week == null
        ? _dateOnly(widget.anchorDate ?? DateTime.now())
        : _visibleStart(week);
    _ranges = widget.dateOnlyTasks
        .where(
          (task) =>
              isCalendarRange(task) && (week != null || task.occursOn(first)),
        )
        .toList();
    _durationRowCount = layoutDurationTasks(
      tasks: _ranges,
      firstDay: first,
      dayCount: week == null ? 1 : _weekTotalDays,
    ).rowCount;
    final days = List.generate(
      week == null ? 1 : _weekTotalDays,
      (i) => _addDays(first, i),
    );
    for (final task in widget.dateOnlyTasks) {
      if (isCalendarRange(task)) continue;
      final start = task.startsAt;
      if (start == null && task.selectedDates.isEmpty) continue;

      for (final day in days) {
        if (!task.occursOn(day)) continue;
        final items = _panelTasksByDay.putIfAbsent(day, () => []);
        items.add(task);
        _panelMaxCount = math.max(_panelMaxCount, items.length);
      }
    }
  }

  List<Task> _dateOnlyTasksFor(DateTime day) =>
      _panelTasksByDay[_dateOnly(day)] ?? const [];

  double get _dateOnlyHeight {
    if (!_dateOnlyPanelVisible ||
        (_panelMaxCount == 0 && !_showPanelDropTargets)) {
      return 0;
    }
    final rowHeight = widget.weekStart == null ? 38.0 : 32.0;
    return (_panelHeight ?? (28 + math.min(_panelMaxCount, 3) * rowHeight + 18))
        .clamp(80.0, _panelMaxHeight)
        .toDouble();
  }

  // The day-task panel overlays the grid. Its height must not change the
  // scrollable content size or move hours while its resize handle is dragged.
  double get _gridTopPadding => widget.weekStart == null
      ? widget.topPadding + _rangeHeight
      : (widget.showWeekNavigation ? 200.0 : 106.0) + _rangeHeight;

  Widget _dateOnlyPanelButton() => _GlassBox(
    borderRadius: 999,
    child: IconButton(
      tooltip: _dateOnlyPanelVisible
          ? context.l10n.hideTasksWithoutTime
          : context.l10n.showTasksWithoutTime,
      isSelected: _dateOnlyPanelVisible,
      icon: const Icon(Icons.event_note_outlined, size: 20),
      selectedIcon: const Icon(Icons.event_note, size: 20),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      onPressed:
          widget.onToggleDateOnlyPanel ??
          () => setState(
            () => _localDateOnlyPanelVisible = !_localDateOnlyPanelVisible,
          ),
    ),
  );

  double? _durationPanelHeight;
  double get _durationMaximum =>
      math.max(68.0, _panelMaxHeight - math.max(0.0, _dateOnlyHeight - 80));
  final _durationScroll = ScrollController();
  double get _durationGap =>
      _rangeHeight > 0 && _dateOnlyHeight > 0 ? 8.0 : 0.0;

  List<Task> _ranges = const [];
  int _durationRowCount = 0;
  double get _rangeHeight {
    if (!widget.showDurationPanel) return 0;
    if (widget.weekStart == null && _ranges.isEmpty) return 0;
    final natural =
        math.max(
          44.0,
          _durationRowCount * 36.0 +
              8 +
              (widget.weekStart != null && widget.onSubmitNewTask != null
                  ? 36
                  : 0),
        ) +
        (widget.weekStart == null ? 24 : 12);
    const minimum = 68.0;
    return (_durationPanelHeight ?? natural).clamp(minimum, _durationMaximum);
  }

  Widget _buildRanges({double? columnWidth}) {
    final week = widget.weekStart;
    if (_rangeHeight == 0) return const SizedBox.shrink();
    final first = week == null
        ? _dateOnly(widget.anchorDate ?? DateTime.now())
        : _visibleStart(week);
    Widget strip(double width) => DurationTaskStrip(
      tasks: _ranges,
      firstDay: first,
      dayCount: week == null ? 1 : _weekTotalDays,
      onCreate: week == null ? null : widget.onSubmitNewTask,
      viewportOffset: week == null
          ? 0
          : (_horizontalController.hasClients
                ? _horizontalController.offset
                : _weekBufferDays * width),
      viewportWidth: week == null ? width : _lastMaxWidth - _leftLabelWidth,
      columnWidth: width,
      onOpen: (task) => widget.onOpenTask?.call(task),
      onChanged: (task, start, end) async {
        await widget.onRangeChanged?.call(task, start, end);
      },
    );
    return SizedBox(
      key: const ValueKey('duration.panel'),
      height: _rangeHeight,
      child: BackdropGroup(
        child: HeaderGlass(
          radius: 12,
          child: Container(
            decoration: BoxDecoration(
              color: week == null
                  ? context.colors.surfaceGlass
                  : _weekPanelTint(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.borderGlass),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (week == null)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: Text(
                      context.l10n.taskTypeDuration,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.readableAccent(
                          const Color(0xFF8BCAB7),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: _leftLabelWidth),
                    child: _ranges.isEmpty && widget.onSubmitNewTask == null
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Text(
                                context.l10n.taskNoDuration,
                                style: TextStyle(
                                  color: context.colors.mutedInk(0x62),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          )
                        : week == null
                        ? LayoutBuilder(
                            builder: (_, box) => SingleChildScrollView(
                              controller: _durationScroll,
                              primary: false,
                              child: strip(box.maxWidth),
                            ),
                          )
                        : ClipRect(
                            child: AnimatedBuilder(
                              animation: _horizontalController,
                              builder: (_, __) => Stack(
                                children: [
                                  Positioned(
                                    left: -(_horizontalController.hasClients
                                        ? _horizontalController.offset
                                        : _weekBufferDays * columnWidth!),
                                    top: 0,
                                    bottom: 0,
                                    width: _weekTotalDays * columnWidth!,
                                    child: SingleChildScrollView(
                                      controller: _durationScroll,
                                      primary: false,
                                      child: strip(columnWidth),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                DurationPanelResizeHandle(
                  onResize: (delta) => setState(
                    () => _durationPanelHeight = (_rangeHeight + delta).clamp(
                      68.0,
                      _durationMaximum,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateOnlyRow({double? columnWidth}) {
    final week = widget.weekStart;
    Widget column(DateTime day, double width) => SizedBox(
      key: ValueKey(('timeline.panel-day', _dateOnly(day))),
      width: width,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: DateUtils.isSameDay(day, _hoveredPanelDay)
              ? Border.all(color: context.colors.primary)
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: ColoredBox(
          color: DateUtils.isSameDay(day, _hoveredPanelDay)
              ? taskDropFill(context, Colors.transparent)
              : Colors.transparent,
          child: ListView.builder(
            primary: false,
            padding: const EdgeInsets.all(4),
            itemCount: _dateOnlyTasksFor(day).length,
            itemBuilder: (context, index) {
              final task = _dateOnlyTasksFor(day)[index];
              return Padding(
                key: ValueKey(task.id),
                padding: const EdgeInsets.only(bottom: 4),
                child: TaskDraggable(
                  task: task,
                  sourceDay: _dateOnly(day),
                  child: _dateOnlyCard(task, compact: week != null),
                ),
              );
            },
          ),
        ),
      ),
    );
    return SizedBox(
      key: const ValueKey('timeline.date-only'),
      height: _dateOnlyHeight + 2,

      //color: AppColors.surfaceContainerHigh,
      child: GlassPanel(
        key: _dayPanelKey,
        borderColor: _hoveredPanelDay == null ? null : context.colors.primary,
        borderRadius: 16,
        color: week == null ? null : _weekPanelTint(context),
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            SizedBox(
              height: 28,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.l10n.tasksForDay,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  const SizedBox(width: _leftLabelWidth),
                  Expanded(
                    child: week == null
                        ? LayoutBuilder(
                            builder: (_, constraints) => column(
                              widget.anchorDate ?? DateTime.now(),
                              constraints.maxWidth,
                            ),
                          )
                        : ClipRect(
                            child: AnimatedBuilder(
                              animation: _horizontalController,
                              child: RepaintBoundary(
                                child: Row(
                                  children: [
                                    for (var i = 0; i < _weekTotalDays; i++)
                                      column(
                                        _addDays(_visibleStart(week), i),
                                        columnWidth!,
                                      ),
                                  ],
                                ),
                              ),
                              builder: (_, child) => Stack(
                                children: [
                                  Positioned(
                                    left: -(_horizontalController.hasClients
                                        ? _horizontalController.offset
                                        : _weekBufferDays * columnWidth!),
                                    top: 0,
                                    bottom: 0,
                                    width: _weekTotalDays * columnWidth!,
                                    child: child!,
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.resizeUpDown,
              child: GestureDetector(
                key: const ValueKey('timeline.panel-resize'),
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (details) => setState(() {
                  _panelHeight = (_dateOnlyHeight + details.delta.dy)
                      .clamp(80.0, _panelMaxHeight)
                      .toDouble();
                }),
                child: SizedBox(
                  height: 10,
                  width: double.infinity,
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 3,
                      decoration: BoxDecoration(
                        color: context.colors.onSurfaceVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateOnlyCard(Task task, {bool compact = false}) => Material(
    color: context.colors.isDark
        ? (task.isCompleted ? const Color(0x802C2929) : const Color(0xD9322E2E))
        : context.colors.surfaceContainerHigh.withValues(
            alpha: task.isCompleted ? .5 : .85,
          ),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      key: ValueKey('timeline.date-only.${task.id}'),
      borderRadius: BorderRadius.circular(10),
      onTap: widget.onOpenTask == null ? null : () => widget.onOpenTask!(task),
      child: SizedBox(
        height: compact ? 28 : 34,
        child: Row(
          children: [
            CalendarTaskHint(
              message: task.isCompleted
                  ? context.l10n.reopenTask
                  : context.l10n.markDone,
              child: IconButton(
                constraints: BoxConstraints.tightFor(
                  width: compact ? 30 : 34,
                  height: compact ? 28 : 34,
                ),
                padding: EdgeInsets.zero,
                iconSize: compact ? 15 : 18,
                onPressed: () => widget.onToggleTask(task),
                icon: Icon(
                  task.isCompleted
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: task.isCompleted
                      ? context.colors.primary
                      : context.colors.onSurfaceVariant,
                ),
              ),
            ),
            if (task.selectedDates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: CalendarTaskHint(
                  message: context.l10n.taskTypeMulti,
                  child: Icon(
                    Icons.event_available_outlined,
                    size: 14,
                    color: context.colors.readableAccent(
                      const Color(0xFF8BCAB7),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: CalendarTaskHint(
                message: task.title,
                child: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: task.isCompleted
                        ? context.colors.onSurfaceVariant
                        : context.colors.onSurface,
                    decoration: task.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
            ),
            if (isCalendarRange(task))
              CalendarTaskHint(
                message: context.l10n.taskDateRange(
                  MaterialLocalizations.of(
                    context,
                  ).formatCompactDate(task.startsAt!),
                  MaterialLocalizations.of(
                    context,
                  ).formatCompactDate(task.endsAt!),
                ),
                child: Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.date_range_outlined,
                    size: 15,
                    color: context.colors.primary,
                  ),
                ),
              ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    ),
  );

  void _toggleUnscheduled() => setState(() {
    _unscheduled = _unscheduled == null
        ? widget.watchUnscheduled?.call()
        : null;
  });

  Widget _buildUnscheduledPanel(Stream<List<Task>> stream, double width) {
    return Positioned(
      top: widget.topPadding + 54,
      right: 8,
      width: math.max(0.0, math.min(320, width - 16)),
      child: GlassPanel(
        key: const ValueKey('timeline.unscheduled'),
        padding: const EdgeInsets.all(8),
        borderRadius: 16,
        color: (context.colors.isDark
            ? const Color(0xF0232020)
            : context.colors.surfaceContainerLow.withAlpha(0xF0)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(child: Text(context.l10n.unscheduledTasks)),
                IconButton(
                  tooltip: context.l10n.hideUnscheduledTasks,
                  onPressed: _toggleUnscheduled,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            StreamBuilder<List<Task>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(context.l10n.taskLoadError);
                }
                if (!snapshot.hasData) {
                  return const LinearProgressIndicator();
                }
                final tasks = snapshot.data!;
                if (tasks.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(context.l10n.noUnscheduledTasks),
                  );
                }
                return ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: _panelMaxHeight),
                  child: ListView.separated(
                    primary: false,
                    shrinkWrap: true,
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (_, index) {
                      final task = tasks[index];
                      return TaskDraggable(
                        task: task,
                        child: _dateOnlyCard(task, compact: true),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static const _totalMinutes = (_endHour - _startHour) * 60;

  // Width-only pinch (для шапки дней)
  final Map<int, Offset> _widthPinchPointers = {};
  double _widthPinchStartDistance = 0;
  double _widthPinchStartScale = 1.0;
  bool _widthPinching = false;

  // Width-only pan-zoom (для шапки дней)
  bool _widthPanZooming = false;
  double _widthPanZoomStartScale = 1.0;
  Timer? _widthPanZoomSafetyTimer;

  double _hourHeight = _defaultHourHeight;
  double get _totalHeight => (_endHour - _startHour) * _hourHeight;

  late final ScrollController _verticalController;
  late final _TimelineScrollController _horizontalController;
  final GlobalKey _verticalScrollKey = GlobalKey();

  // Pinch & Zoom State
  final Map<int, Offset> _pinchPointers = {};
  double _pinchStartDistance = 0;
  double _pinchStartHeight = _defaultHourHeight;
  bool _pinching = false;
  bool _panZooming = false;
  double _panZoomStartHeight = _defaultHourHeight;
  Timer? _panZoomSafetyTimer;
  late final AnimationController _zoomAnimationController;
  double _zoomFromHeight = _defaultHourHeight;
  double _zoomTargetHeight = _defaultHourHeight;
  double? _zoomFocalLocalDy;

  // Drag & Resize State
  String? _resizingId;
  double _resizeStartDy = 0;
  int _resizeStartDuration = 0;
  int? _ghostStart;
  int? _ghostDuration;

  // Layout Tracking (Для правильного ресайза)
  double _lastColumnWidth = 0;
  DateTime? _lastWeekStart;
  bool _pendingHeaderWeekChange = false;

  // Выделение области для создания новой задачи
  bool _isSelecting = false;
  int _selDayIndex = 0;
  int _selStartMinutes = 0;
  int _selEndMinutes = 0;
  bool _showDraftForm = false;
  double _lastMaxWidth = 0;
  bool _syncingHeaderScroll = false;
  double _lastDayViewWidth = 0;

  TaskDrag? _dropTask;
  ({DateTime day, int? minutes, int dayIndex, int duration})? _dropTarget;

  bool get _movingTimedEvent => identical(_dropTask?.sourceTimeline, this);

  void _handleHeaderWeekChange(DateTime date) {
    _pendingHeaderWeekChange = true;
    widget.onWeekChange?.call(date);
  }

  void _handleHeaderDaySelected(DateTime date) {
    _pendingHeaderWeekChange = true;
    (widget.onDaySelected ?? widget.onWeekChange)?.call(date);
  }

  // --- Создание задачи выделением области (long-press + drag) ---

  int _localDyToMinutes(double dy) {
    return (dy / _hourHeight * 60)
        .round()
        .clamp(_startHour * 60, _endHour * 60)
        .toInt();
  }

  double _eventHeight(int duration) {
    final slotHeight = duration / 60 * _hourHeight;
    return widget.weekStart == null
        ? math.max(30.0, slotHeight + 4)
        : math.max(8.0, slotHeight - 2);
  }

  Rect? _eventRect(
    TaskEvent event, {
    _EventLayoutInfo layout = const _EventLayoutInfo(0, 1),
  }) {
    final top = (event.startMinutes - _startHour * 60) / 60 * _hourHeight;
    final height = _eventHeight(event.durationMinutes);
    if (widget.weekStart != null) {
      final date = event.date;
      if (date == null) return null;
      final visibleStart = _visibleStart(widget.weekStart!);
      final dayIndex = _daysBetween(visibleStart, date);
      if (dayIndex < 0 || dayIndex >= _weekTotalDays) return null;
      final colW = _lastColumnWidth;
      final innerLeft = dayIndex * colW + 3;
      final innerWidth = math.max(0.0, colW - 6);
      final width = math.max(18.0, innerWidth * layout.widthFactor - 2);
      final left = innerLeft + innerWidth * layout.leftFactor + 1;
      return Rect.fromLTWH(left, top + 2, width, height);
    }
    final width = math.max(0.0, _lastDayViewWidth - 4);
    return Rect.fromLTWH(_leftLabelWidth + 12, top + 2, width, height);
  }

  bool _eventAt(Offset localPosition) {
    return widget.events.any(
      (event) =>
          _eventRect(_applyPendingPlacement(event))?.contains(localPosition) ??
          false,
    );
  }

  TaskEvent _applyPendingPlacement(TaskEvent event) {
    final placement = _pendingEventPlacements[event.task.id]?.$2;
    if (placement == null) return event;
    return event.copyWith(
      date: placement.date,
      startMinutes: placement.startMinutes,
      durationMinutes: placement.durationMinutes,
    );
  }

  Future<void> _saveEventPlacement(
    TaskEvent event, {
    int? startMinutes,
    int? durationMinutes,
    DateTime? newDate,
  }) async {
    final id = event.task.id;
    final placement = (
      event,
      event.copyWith(
        date: newDate,
        startMinutes: startMinutes,
        durationMinutes: durationMinutes,
      ),
    );
    setState(() => _pendingEventPlacements[id] = placement);
    try {
      await widget.onEventChanged(
        event.task,
        startMinutes: startMinutes,
        durationMinutes: durationMinutes,
        newDate: newDate,
      );
      // Keep the new position until the calendar stream publishes the change.
    } catch (_) {
      if (!mounted || _pendingEventPlacements[id] != placement) return;
      setState(() => _pendingEventPlacements.remove(id));
    }
  }

  Rect _selectionGhostRect() {
    final top = (_selStartMinutes - _startHour * 60) / 60 * _hourHeight;
    final height = math.max(
      30.0,
      (_selEndMinutes - _selStartMinutes) / 60 * _hourHeight + 4.0,
    );
    if (widget.weekStart != null) {
      final colW = _lastColumnWidth;
      final left = _selDayIndex * colW + 3;
      final width = math.max(0.0, colW - 6);
      return Rect.fromLTWH(left, top + 2, width, height);
    }
    final width = math.max(0.0, _lastDayViewWidth - 4);
    return Rect.fromLTWH(_leftLabelWidth + 12, top + 2, width, height);
  }

  void _onSelectionLongPressStart(LongPressStartDetails details) {
    if (_isInteracting || _showDraftForm) return;
    final pos = details.localPosition;
    if (_eventAt(pos)) return;
    final center =
        (_localDyToMinutes(pos.dy) / _snapMinutes).round() * _snapMinutes;
    final start = center
        .clamp(
          _startHour * 60,
          math.max(_startHour * 60, _endHour * 60 - _minDurationMinutes),
        )
        .toInt();
    final dayIndex = widget.weekStart != null
        ? (pos.dx / _lastColumnWidth)
              .floor()
              .clamp(0, _weekTotalDays - 1)
              .toInt()
        : 0;
    setState(() {
      _isSelecting = true;
      _selDayIndex = dayIndex;
      _selStartMinutes = start;
      _selEndMinutes = math.min(_endHour * 60, start + 60);
      _showDraftForm = false;
    });
  }

  void _onSelectionLongPressMove(LongPressMoveUpdateDetails details) {
    if (!_isSelecting) return;
    final end =
        (_localDyToMinutes(details.localPosition.dy) / _snapMinutes).round() *
        _snapMinutes;
    setState(() {
      _selEndMinutes = math.min(
        _endHour * 60,
        math.max(_selStartMinutes + _minDurationMinutes, end),
      );
    });
  }

  void _onSelectionLongPressEnd(LongPressEndDetails details) {
    if (!_isSelecting) return;
    setState(() {
      _isSelecting = false;
      _showDraftForm = true;
    });
  }

  DateTime _selectionStartDateTime() {
    final day = widget.weekStart != null
        ? _addDays(_visibleStart(widget.weekStart!), _selDayIndex)
        : _dateOnly(widget.anchorDate ?? DateTime.now());
    return DateTime(
      day.year,
      day.month,
      day.day,
      _selStartMinutes ~/ 60,
      _selStartMinutes % 60,
    );
  }

  void _clearDraftForm() {
    setState(() {
      _isSelecting = false;
      _showDraftForm = false;
      _selDayIndex = 0;
      _selStartMinutes = 0;
      _selEndMinutes = 0;
    });
  }

  TaskEvent? _localEvent(TaskDrag drag) {
    if (!identical(drag.sourceTimeline, this)) return null;
    for (final event in widget.events) {
      if (event.task.id == drag.task.id) return event;
    }
    return null;
  }

  bool _canMoveDayTask(Task task) =>
      task.selectedDates.isNotEmpty ||
      isCalendarRange(task) ||
      (task.startsAt?.isDateOnly ?? false);

  ({DateTime day, int? minutes, int dayIndex, int duration})? _targetFor(
    DragTargetDetails<TaskDrag> details,
  ) {
    if (_isSelecting ||
        _showDraftForm ||
        _resizingId != null ||
        _pinching ||
        _panZooming ||
        _widthPinching ||
        _widthPanZooming) {
      return null;
    }
    final drag = details.data;
    final task = drag.task;
    final pointer = drag.pointerAt(details.offset);
    final panelPoint = _dayPanelPoint(pointer);
    final panelDay = panelPoint == null ? null : _panelDropDayAt(panelPoint);
    final sourceDay = drag.sourceDay ?? task.startsAt;
    if (panelDay != null) {
      if (_canMoveDayTask(task)) {
        if (widget.onDayTaskMoved == null ||
            DateUtils.isSameDay(sourceDay, panelDay)) {
          return null;
        }
      } else if (widget.onEventToDay == null) {
        return null;
      }
      return (day: panelDay, minutes: null, dayIndex: 0, duration: 0);
    }

    final event = _localEvent(drag);
    if (event == null &&
        (widget.onExternalDrop == null ||
            task.selectedDates.isNotEmpty ||
            (isCalendarRange(task) && task.startsAt!.isDateOnly))) {
      return null;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final local = box.globalToLocal(pointer);
    if (!(Offset.zero & box.size).contains(local) ||
        local.dx < _leftLabelWidth ||
        local.dy < widget.topPadding) {
      return null;
    }
    final y = local.dy - _gridTopPadding + _verticalController.offset;
    if (y < 0 || y >= _totalHeight) return null;

    final week = widget.weekStart;
    var index = 0;
    var day = _dateOnly(widget.anchorDate ?? DateTime.now());
    if (week != null) {
      if (_lastColumnWidth <= 0) return null;
      final x = local.dx - _leftLabelWidth + _horizontalController.offset;
      index = (x / _lastColumnWidth).floor();
      if (index < 0 || index >= _weekTotalDays) return null;
      final firstDay = _visibleStart(week);
      if (event?.date case final eventDate?) {
        final delta = (pointer.dx - drag.startPosition.dx) / _lastColumnWidth;
        final shift = delta.abs() > .7 ? delta.round() : 0;
        index = _clampInt(
          _daysBetween(firstDay, eventDate) + shift,
          0,
          _weekTotalDays - 1,
        );
      }
      day = _addDays(firstDay, index);
    }
    final duration =
        event?.durationMinutes ??
        (task.startsAt != null && task.endsAt != null
            ? math.max(_minDurationMinutes, task.duration.inMinutes)
            : 60);
    final rawMinutes = event == null
        ? y / _hourHeight * 60
        : event.startMinutes +
              (pointer.dy - drag.startPosition.dy) / _hourHeight * 60;
    final minutes = _clampInt(
      _snapToGrid(rawMinutes.round()),
      _startHour * 60,
      math.max(_startHour * 60, _endHour * 60 - duration),
    );
    return (day: day, minutes: minutes, dayIndex: index, duration: duration);
  }

  void _previewDrop(DragTargetDetails<TaskDrag> details) {
    if (!_canAcceptDrag(details.data)) return;
    final target = _targetFor(details);
    if (identical(_dropTask, details.data) && _dropTarget == target) return;
    _timedDragFeedbackVisible.value =
        !identical(details.data.sourceTimeline, this) || target == null;
    setState(() {
      _dropTask = details.data;
      _dropTarget = target;
      _hoveredPanelDay = target != null && target.minutes == null
          ? target.day
          : null;
    });
  }

  bool _canAcceptDrag(TaskDrag drag) =>
      !_isSelecting &&
      !_showDraftForm &&
      (widget.onEventToDay != null ||
          widget.onDayTaskMoved != null ||
          widget.onExternalDrop != null ||
          _localEvent(drag) != null);

  void _acceptDrop(DragTargetDetails<TaskDrag> details) {
    final target = _targetFor(details);
    _clearDrop(details.data);
    if (target == null) return;
    final drag = details.data;
    final task = drag.task;
    final day = target.day;
    final minutes = target.minutes;
    if (minutes == null) {
      if (_canMoveDayTask(task)) {
        widget.onDayTaskMoved?.call(
          task,
          (drag.sourceDay ?? task.startsAt)!,
          day,
        );
      } else {
        widget.onEventToDay?.call(task, day);
      }
      return;
    }

    final event = _localEvent(drag);
    if (event != null) {
      final newDate =
          widget.weekStart != null && !DateUtils.isSameDay(event.date, day)
          ? day
          : null;
      if (newDate != null || minutes != event.startMinutes) {
        unawaited(
          _saveEventPlacement(
            event,
            startMinutes: minutes,
            durationMinutes: target.duration,
            newDate: newDate,
          ),
        );
      }
      return;
    }

    final start = DateTime(
      day.year,
      day.month,
      day.day,
      minutes ~/ 60,
      minutes % 60,
    );
    widget.onExternalDrop?.call(
      task,
      start,
      start.add(Duration(minutes: target.duration)),
    );
  }

  void _clearDrop(TaskDrag? drag) {
    if (_dropTask == null || !identical(_dropTask, drag)) return;
    _timedDragFeedbackVisible.value = true;
    setState(() {
      _dropTask = null;
      _dropTarget = null;
      _hoveredPanelDay = null;
    });
  }

  Widget _buildDropGhost() {
    final target = _dropTarget;
    final minutes = target?.minutes;
    if (target == null || minutes == null) return const SizedBox.shrink();
    final top = (minutes - _startHour * 60) / 60 * _hourHeight;
    final height = math.max(
      30.0,
      math.min(_totalHeight - top, target.duration / 60 * _hourHeight + 4.0),
    );
    final double left;
    final double width;
    if (widget.weekStart != null) {
      final colW = _lastColumnWidth;
      left = target.dayIndex * colW + 3;
      width = math.max(0.0, colW - 6);
    } else {
      left = _leftLabelWidth + 12;
      width = math.max(0.0, _lastDayViewWidth - 4);
    }
    final start = TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);
    final endMinutes = minutes + target.duration;
    final end = TimeOfDay(
      hour: (endMinutes ~/ 60) % 24,
      minute: endMinutes % 60,
    );
    return Positioned(
      key: const ValueKey('timeline.drop-preview'),
      left: left,
      top: top + 2,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: taskDropFill(context, Colors.transparent),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.primary),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Align(
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${start.format(context)} – ${end.format(context)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.mutedInk(0xB3),
                      fontSize: 11,
                    ),
                  ),
                  if (_dropTask != null && height >= 40)
                    Text(
                      _dropTask!.task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.neutralInk,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionGhost() {
    if (!_isSelecting && !_showDraftForm) return const SizedBox.shrink();
    final rect = _selectionGhostRect();
    final start = TimeOfDay(
      hour: (_selStartMinutes ~/ 60) % 24,
      minute: _selStartMinutes % 60,
    );
    final end = TimeOfDay(
      hour: (_selEndMinutes ~/ 60) % 24,
      minute: _selEndMinutes % 60,
    );
    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: context.colors.primaryContainer.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.colors.primaryContainer.withValues(alpha: 0.7),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                '${start.format(context)} – ${end.format(context)}',
                style: TextStyle(
                  color: context.colors.mutedInk(0xB3),
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDraftFormOverlay() {
    if (!_showDraftForm) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([
        _verticalController,
        _horizontalController,
      ]),
      builder: (context, _) {
        final ghost = _selectionGhostRect();
        final vOffset = _verticalController.hasClients
            ? _verticalController.offset
            : 0.0;
        final hOffset = _horizontalController.hasClients
            ? _horizontalController.offset
            : 0.0;
        final topPad = _gridTopPadding;

        final ghostLeft = widget.weekStart == null
            ? ghost.left
            : _leftLabelWidth + ghost.left - hOffset;
        final ghostTop = topPad + ghost.top - vOffset;

        final double left = (ghostLeft + ghost.width + 12)
            .clamp(8.0, math.max(0.0, _lastMaxWidth - _kDraftFormWidth - 8))
            .toDouble();
        final maxTop = _verticalController.hasClients
            ? math.max(
                0.0,
                _verticalController.position.viewportDimension -
                    _kDraftFormHeight -
                    8,
              )
            : 0.0;
        final double top = ghostTop.clamp(8.0, maxTop).toDouble();

        final start = _selectionStartDateTime();
        final end = start.add(
          Duration(minutes: _selEndMinutes - _selStartMinutes),
        );

        return Positioned(
          left: left,
          top: top,
          child: MiniTaskForm(
            width: _kDraftFormWidth,
            start: start,
            end: end,
            projects: widget.taskFormProjects,
            onSubmit: (task) {
              widget.onSubmitNewTask?.call(task);
              _clearDraftForm();
            },
            onCancel: _clearDraftForm,
          ),
        );
      },
    );
  }

  bool get _isInteracting =>
      _movingTimedEvent ||
      _resizingId != null ||
      _pinching ||
      _panZooming ||
      _widthPinching ||
      _widthPanZooming ||
      _zoomAnimationController.isAnimating;

  // Ширина (горизонтальный зум)
  double _dayWidthScale = 1.0;

  // Анимация зума ширины
  double _zoomFromWidthScale = 1.0;
  double _zoomTargetWidthScale = 1.0;

  void _cancelResize() {
    setState(() {
      _resizingId = null;
      _ghostStart = null;
      _ghostDuration = null;
    });
  }

  @override
  void initState() {
    super.initState();
    _indexPanelTasks();
    if (widget.weekStart != null) _hourHeight = _weekHourHeight;
    final initialVerticalOffset = math.max(
      0.0,
      DateTime.now().hour * _hourHeight - 120.0,
    );
    _verticalController = ScrollController(
      initialScrollOffset: initialVerticalOffset,
    );
    _horizontalController = _TimelineScrollController();

    _zoomAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    )..addListener(_handleZoomAnimation);
  }

  void _handleZoomAnimation() {
    final t = Curves.easeOutCubic.transform(_zoomAnimationController.value);

    final height = _zoomFromHeight + (_zoomTargetHeight - _zoomFromHeight) * t;
    _applyHourHeight(height, focalLocalDy: _zoomFocalLocalDy);

    final widthScale =
        _zoomFromWidthScale + (_zoomTargetWidthScale - _zoomFromWidthScale) * t;
    _applyDayWidthScale(widthScale);
  }

  void _applyDayWidthScale(double value) {
    final clamped = value
        .clamp(_minDayWidthScale, _maxDayWidthScale)
        .toDouble();
    if (clamped == _dayWidthScale) return;
    setState(() => _dayWidthScale = clamped);
    // LayoutBuilder пересчитает columnWidth и _syncHorizontalOffset
    // автоматически скорректирует горизонтальный скролл.
  }

  @override
  void didUpdateWidget(covariant TimelineBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pendingEventPlacements.isNotEmpty &&
        oldWidget.events != widget.events) {
      final eventsById = {
        for (final event in widget.events) event.task.id: event,
      };
      _pendingEventPlacements.removeWhere((id, placement) {
        final saved = eventsById[id];
        final (source, _) = placement;
        return saved == null ||
            !DateUtils.isSameDay(saved.date, source.date) ||
            saved.startMinutes != source.startMinutes ||
            saved.durationMinutes != source.durationMinutes;
      });
    }
    if (oldWidget.watchUnscheduled != widget.watchUnscheduled) {
      _unscheduled = _unscheduled == null
          ? null
          : widget.watchUnscheduled?.call();
    }
    if (oldWidget.dateOnlyTasks != widget.dateOnlyTasks ||
        oldWidget.weekStart != widget.weekStart ||
        oldWidget.anchorDate != widget.anchorDate) {
      _indexPanelTasks();
    }
    if (oldWidget.weekStart == widget.weekStart) {
      _pendingHeaderWeekChange = false;
    } else {
      _showDraftForm = false;
      _isSelecting = false;
    }
  }

  @override
  void dispose() {
    _durationScroll.dispose();
    _timedDragFeedbackVisible.dispose();
    _panZoomSafetyTimer?.cancel();
    _widthPanZoomSafetyTimer?.cancel();
    _zoomAnimationController.dispose();
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  /// Ключевой метод для исправления бага с "криво"
  /// При изменении размера экрана или смене недели мы математически вычисляем,
  /// какой день был в фокусе, и пересчитываем новый offset.
  void _syncHorizontalOffset({
    required DateTime oldVisibleStart,
    required DateTime newVisibleStart,
    required double oldColumnWidth,
    required double newColumnWidth,
    required double viewportWidth,
  }) {
    if (!_horizontalController.hasClients) return;
    final position = _horizontalController.position;
    if (!position.hasPixels) return;

    double currentOffset = position.pixels;
    double dayIndex = currentOffset / oldColumnWidth;

    // Rebasing the date buffer must preserve even a partial-day wheel offset.
    // Align to days only when changing the column size.
    if (!_isInteracting && (oldColumnWidth - newColumnWidth).abs() > .1) {
      dayIndex = dayIndex.roundToDouble();
    }

    final focusedDate = _addDays(oldVisibleStart, dayIndex.floor());
    final fractionalOffset = dayIndex - dayIndex.floor();

    final newDayIndex = _daysBetween(newVisibleStart, focusedDate);
    final newOffset = (newDayIndex + fractionalOffset) * newColumnWidth;

    final maxExtent = math.max(
      0.0,
      _weekTotalDays * newColumnWidth - viewportWidth,
    );
    final clampedOffset = newOffset.clamp(0.0, maxExtent);

    if ((currentOffset - clampedOffset).abs() > 0.5) {
      position.correctPixels(clampedOffset);
    }
  }

  // --- Layout Calculation ---

  Map<String, _EventLayoutInfo> _computeLayout(List<TaskEvent> events) {
    if (events.isEmpty) return const {};

    // Group overlaps using the positions currently displayed in the grid,
    // including moves the storage stream has not confirmed yet.
    final sorted = List<TaskEvent>.from(events)
      ..sort((a, b) {
        final byStart = a.startMinutes.compareTo(b.startMinutes);
        if (byStart != 0) return byStart;
        final byEnd = a.endMinutes.compareTo(b.endMinutes);
        return byEnd != 0 ? byEnd : a.task.id.compareTo(b.task.id);
      });

    final layout = <String, _EventLayoutInfo>{};
    final clusters = <List<TaskEvent>>[];
    var currentCluster = <TaskEvent>[];
    int? clusterEnd;

    for (final event in sorted) {
      if (currentCluster.isEmpty || event.startMinutes < clusterEnd!) {
        currentCluster.add(event);
        clusterEnd = clusterEnd == null
            ? event.endMinutes
            : math.max(clusterEnd, event.endMinutes);
      } else {
        clusters.add(currentCluster);
        currentCluster = [event];
        clusterEnd = event.endMinutes;
      }
    }
    if (currentCluster.isNotEmpty) clusters.add(currentCluster);

    for (final cluster in clusters) {
      final columns = <List<TaskEvent>>[];
      for (final event in cluster) {
        final colIndex = columns.indexWhere(
          (col) => col.last.endMinutes <= event.startMinutes,
        );
        if (colIndex == -1) {
          columns.add([event]);
        } else {
          columns[colIndex].add(event);
        }
      }
      final totalCols = columns.length;
      for (var i = 0; i < totalCols; i++) {
        for (final event in columns[i]) {
          layout[event.task.id] = _EventLayoutInfo(
            i / totalCols,
            1 / totalCols,
          );
        }
      }
    }
    return layout;
  }

  Map<String, _EventLayoutInfo> _computeWeekLayout(
    List<TaskEvent> events,
    DateTime weekStart,
  ) {
    if (events.isEmpty) return const {};
    final visibleStart = _visibleStart(weekStart);
    final visibleEnd = _visibleEnd(weekStart);
    final byDay = <int, List<TaskEvent>>{};

    for (final event in events) {
      if (event.date == null) continue;
      final day = _dateOnly(event.date!);
      if (day.isBefore(visibleStart) || day.isAfter(visibleEnd)) continue;
      byDay.putIfAbsent(_daysBetween(visibleStart, day), () => []).add(event);
    }

    final layout = <String, _EventLayoutInfo>{};
    for (final dayEvents in byDay.values) {
      layout.addAll(_computeLayout(dayEvents));
    }
    return layout;
  }

  // --- Zoom & Pinch Handlers ---

  void _zoomIn() => _animateZoom(_hourHeight * 1.2, _dayWidthScale);
  void _zoomOut() => _animateZoom(_hourHeight / 1.2, _dayWidthScale);
  void _zoomWidthIn() => _animateZoom(_hourHeight, _dayWidthScale * 1.2);
  void _zoomWidthOut() => _animateZoom(_hourHeight, _dayWidthScale / 1.2);

  void _animateZoom(double targetHeight, double targetWidthScale) {
    final clampedHeight = targetHeight
        .clamp(_minHourHeight, _maxHourHeight)
        .toDouble();
    final clampedWidth = targetWidthScale
        .clamp(_minDayWidthScale, _maxDayWidthScale)
        .toDouble();

    if (clampedHeight == _hourHeight && clampedWidth == _dayWidthScale) return;

    _zoomFromHeight = _hourHeight;
    _zoomTargetHeight = clampedHeight;
    _zoomFromWidthScale = _dayWidthScale;
    _zoomTargetWidthScale = clampedWidth;
    _zoomFocalLocalDy = _currentViewportCenterLocalDy();

    _zoomAnimationController.forward(from: 0.0);
  }

  void _applyHourHeight(double value, {double? focalLocalDy}) {
    final clamped = value.clamp(_minHourHeight, _maxHourHeight).toDouble();
    if (clamped == _hourHeight) return;

    final oldHeight = _hourHeight;
    final topInset = widget.weekStart == null ? widget.topPadding : 0.0;
    double? targetPixels;

    if (_verticalController.hasClients) {
      final pos = _verticalController.position;
      if (pos.hasPixels && pos.hasViewportDimension) {
        final focal = focalLocalDy ?? pos.viewportDimension / 2;
        final focalContent = pos.pixels + focal;
        final focalGrid = math.max(0.0, focalContent - topInset);
        final focalMinutes = focalGrid / oldHeight * 60.0;
        targetPixels = focalMinutes / 60.0 * clamped + topInset - focal;
      }
    }

    setState(() => _hourHeight = clamped);

    if (targetPixels != null) {
      final pos = _verticalController.position;
      final viewport = pos.hasViewportDimension ? pos.viewportDimension : 0.0;
      final contentHeight = (_endHour - _startHour) * clamped + 24.0 + topInset;
      final maxExtent = math.max(0.0, contentHeight - viewport);
      pos.correctPixels(targetPixels.clamp(0.0, maxExtent).toDouble());
    }
  }

  double? _currentViewportCenterLocalDy() {
    if (!_verticalController.hasClients) return null;
    final pos = _verticalController.position;
    if (!pos.hasViewportDimension) return null;
    return pos.viewportDimension / 2;
  }

  double? _verticalFocalLocalDy(double globalDy) {
    final context = _verticalScrollKey.currentContext;
    if (context == null) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return null;
    return renderObject.globalToLocal(Offset(0, globalDy)).dy;
  }

  // ─── Width-only pinch (шапка дней) ───

  void _handleWidthPinchPointerDown(PointerDownEvent event) {
    _widthPinchPointers[event.pointer] = event.position;
    if (_widthPinchPointers.length == 2) {
      _zoomAnimationController.stop();
      final positions = _widthPinchPointers.values.toList();
      _widthPinchStartDistance = (positions[0] - positions[1]).distance;
      _widthPinchStartScale = _dayWidthScale;
      setState(() => _widthPinching = true);
    }
  }

  void _handleWidthPinchPointerMove(PointerMoveEvent event) {
    if (!_widthPinchPointers.containsKey(event.pointer)) return;
    _widthPinchPointers[event.pointer] = event.position;
    if (_widthPinchPointers.length < 2 || _widthPinchStartDistance <= 0) return;

    final positions = _widthPinchPointers.values.toList();
    final scale =
        (positions[0] - positions[1]).distance / _widthPinchStartDistance;
    _applyDayWidthScale(_widthPinchStartScale * scale);
  }

  void _handleWidthPinchPointerUp(PointerUpEvent event) {
    _widthPinchPointers.remove(event.pointer);
    if (_widthPinchPointers.length < 2 && _widthPinching) {
      setState(() => _widthPinching = false);
    }
  }

  void _handleWidthPinchPointerCancel(PointerCancelEvent event) {
    _widthPinchPointers.remove(event.pointer);
    if (_widthPinchPointers.length < 2 && _widthPinching) {
      setState(() => _widthPinching = false);
    }
    if (_widthPanZooming) setState(() => _widthPanZooming = false);
  }

  // ─── Width-only pan-zoom (шапка дней) ───

  void _armWidthPanZoomSafetyReset() {
    _widthPanZoomSafetyTimer?.cancel();
    _widthPanZoomSafetyTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _widthPanZooming) setState(() => _widthPanZooming = false);
    });
  }

  void _handleWidthPanZoomStart(PointerPanZoomStartEvent event) {
    _zoomAnimationController.stop();
    _widthPanZoomStartScale = _dayWidthScale;
    _armWidthPanZoomSafetyReset();
  }

  void _handleWidthPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (event.scale <= 0) return;
    final shouldZoom = (event.scale - 1.0).abs() > 0.005 || _widthPanZooming;
    if (!shouldZoom) return;

    if (!_widthPanZooming) {
      setState(() {
        _widthPanZooming = true;
        _widthPanZoomStartScale = _dayWidthScale / event.scale;
      });
    }
    _armWidthPanZoomSafetyReset();
    _applyDayWidthScale(_widthPanZoomStartScale * event.scale);
  }

  void _handleWidthPanZoomEnd(PointerPanZoomEndEvent event) {
    _widthPanZoomSafetyTimer?.cancel();
    if (_widthPanZooming) setState(() => _widthPanZooming = false);
  }

  // ─── Width-only pointer signal (шапка дней) ───

  void _handleWidthPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final hasCtrl =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);

    if (!hasCtrl || event.scrollDelta.dy == 0) return;

    _zoomAnimationController.stop();
    final factor = math.exp(-event.scrollDelta.dy / 240.0);
    _applyDayWidthScale(_dayWidthScale * factor);
  }

  void _handlePinchPointerDown(PointerDownEvent event) {
    _pinchPointers[event.pointer] = event.position;
    if (_pinchPointers.length == 2) {
      _zoomAnimationController.stop();
      final positions = _pinchPointers.values.toList();
      _pinchStartDistance = (positions[0] - positions[1]).distance;
      _pinchStartHeight = _hourHeight;
      setState(() => _pinching = true);
    }
  }

  void _handlePinchPointerMove(PointerMoveEvent event) {
    if (!_pinchPointers.containsKey(event.pointer)) return;
    _pinchPointers[event.pointer] = event.position;
    if (_pinchPointers.length < 2 || _pinchStartDistance <= 0) return;
    if (_movingTimedEvent || _resizingId != null) return;

    final positions = _pinchPointers.values.toList();
    final scale = (positions[0] - positions[1]).distance / _pinchStartDistance;
    final focalLocalDy = _verticalFocalLocalDy(
      (positions[0].dy + positions[1].dy) / 2.0,
    );

    // Только высота
    _applyHourHeight(_pinchStartHeight * scale, focalLocalDy: focalLocalDy);
  }

  void _handlePinchPointerUp(PointerUpEvent event) {
    _pinchPointers.remove(event.pointer);
    if (_pinchPointers.length < 2 && _pinching)
      setState(() => _pinching = false);
  }

  void _handlePinchPointerCancel(PointerCancelEvent event) {
    _pinchPointers.remove(event.pointer);
    if (_pinchPointers.length < 2 && _pinching)
      setState(() => _pinching = false);
    if (_panZooming) setState(() => _panZooming = false);
  }

  void _armPanZoomSafetyReset() {
    _panZoomSafetyTimer?.cancel();
    _panZoomSafetyTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _panZooming) setState(() => _panZooming = false);
    });
  }

  void _handlePanZoomStart(PointerPanZoomStartEvent event) {
    _zoomAnimationController.stop();
    _panZoomStartHeight = _hourHeight;
    _armPanZoomSafetyReset();
  }

  void _handlePanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (event.scale <= 0) return;
    final shouldZoom = (event.scale - 1.0).abs() > 0.005 || _panZooming;
    if (!shouldZoom) return;

    if (!_panZooming) {
      setState(() {
        _panZooming = true;
        _panZoomStartHeight = _hourHeight / event.scale;
      });
    }
    _armPanZoomSafetyReset();

    final focalLocalDy = _verticalFocalLocalDy(event.position.dy);
    // Только высота
    _applyHourHeight(
      _panZoomStartHeight * event.scale,
      focalLocalDy: focalLocalDy,
    );
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) {
    _panZoomSafetyTimer?.cancel();
    if (_panZooming) setState(() => _panZooming = false);
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final hasCtrl =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);

    if (!hasCtrl || event.scrollDelta.dy == 0) return;

    _zoomAnimationController.stop();
    final factor = math.exp(-event.scrollDelta.dy / 240.0);
    final focalLocalDy = _verticalFocalLocalDy(event.position.dy);

    // Только высота
    _applyHourHeight(_hourHeight * factor, focalLocalDy: focalLocalDy);
  } // --- Drag & Resize Handlers ---

  void _onResizeStart(TaskEvent event, DragStartDetails details) {
    if (_pendingEventPlacements.containsKey(event.task.id)) return;
    if (_pinching || _panZooming || _widthPinching || _widthPanZooming) return;
    if (_pinchPointers.length > 1 || _widthPinchPointers.length > 1) return;

    HapticFeedback.lightImpact();
    setState(() {
      _resizingId = event.task.id;
      _resizeStartDy = details.globalPosition.dy;
      _resizeStartDuration = event.durationMinutes;
      _ghostStart = event.startMinutes;
      _ghostDuration = event.durationMinutes;
    });
  }

  void _onResizeUpdate(TaskEvent event, DragUpdateDetails details) {
    if (_resizingId != event.task.id) return;
    if (_pinching ||
        _panZooming ||
        _widthPinching ||
        _widthPanZooming ||
        _pinchPointers.length > 1 ||
        _widthPinchPointers.length > 1) {
      _cancelResize();
      return;
    }

    final dyDelta = details.globalPosition.dy - _resizeStartDy;
    final minutesDelta = (dyDelta / _hourHeight * 60.0).round();
    final maxDuration = _endHour * 60 - event.startMinutes;
    final upperBound = math.max(
      _minDurationMinutes,
      math.min(maxDuration, _totalMinutes),
    );
    final newDuration = _clampInt(
      _snapToGrid(_resizeStartDuration + minutesDelta),
      _minDurationMinutes,
      upperBound,
    );
    setState(() => _ghostDuration = newDuration);
  }

  void _onResizeEnd(TaskEvent event, DragEndDetails details) {
    if (_resizingId != event.task.id) return;
    final duration = _ghostDuration;
    if (duration != null && duration != _resizeStartDuration) {
      unawaited(
        _saveEventPlacement(
          event.copyWith(durationMinutes: _resizeStartDuration),
          durationMinutes: duration,
        ),
      );
    }
    setState(() {
      _resizingId = null;
      _ghostStart = null;
      _ghostDuration = null;
    });
  }

  bool _handleHorizontalScrollNotification(ScrollNotification notification) {
    if (notification is ScrollEndNotification &&
        !_isInteracting &&
        !_syncingHeaderScroll) {
      _maybeNotifyWeekChange(notification.metrics.pixels);
    }
    return false;
  }

  void _maybeNotifyWeekChange(double offset) {
    final weekStart = widget.weekStart;
    final onWeekChange = widget.onWeekChange;
    if (weekStart == null || onWeekChange == null || _lastColumnWidth <= 0)
      return;

    final viewportWidth = math.max(0.0, _lastMaxWidth - _leftLabelWidth);
    final centerDayIndex = _clampInt(
      ((offset + viewportWidth / 2) / _lastColumnWidth).floor(),
      0,
      _weekTotalDays - 1,
    );
    final currentStart = _weekBufferDays;
    final currentEnd = _weekBufferDays + 6;

    if (centerDayIndex >= currentStart && centerDayIndex <= currentEnd) return;

    final targetDate = centerDayIndex < currentStart
        ? _addDays(weekStart, -7)
        : _addDays(weekStart, 7);
    onWeekChange(targetDate);
  }

  ScrollPhysics _verticalPhysics() => _isInteracting
      ? const NeverScrollableScrollPhysics()
      : const ClampingScrollPhysics();
  ScrollPhysics _horizontalPhysics(double columnWidth, double viewportWidth) {
    if (_isInteracting || columnWidth <= 0)
      return const NeverScrollableScrollPhysics();
    return _FlexibleSnapScrollPhysics(
      columnWidth: columnWidth,
      viewportWidth: viewportWidth,
      parent: const ClampingScrollPhysics(),
    );
  }

  // --- Build Methods ---

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _panelMaxHeight = math.max(
          80.0,
          math.min(360.0, constraints.maxHeight - widget.topPadding - 180),
        );
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 1200.0;
        final isWeekMode = widget.weekStart != null;

        final displayEvents = [
          for (final event in widget.events)
            event.task.id == _resizingId
                ? event.copyWith(
                    startMinutes: _ghostStart ?? event.startMinutes,
                    durationMinutes: _ghostDuration ?? event.durationMinutes,
                  )
                : _applyPendingPlacement(event),
        ];
        return DragTarget<TaskDrag>(
          onWillAcceptWithDetails: (details) => _canAcceptDrag(details.data),
          onMove: _previewDrop,
          onLeave: _clearDrop,
          onAcceptWithDetails: _acceptDrop,
          builder: (context, candidates, _) => isWeekMode
              ? _buildWeekView(displayEvents, maxWidth)
              : _buildDayView(displayEvents, maxWidth),
        );
      },
    );
  }

  Widget _buildWeekView(List<TaskEvent> events, double maxWidth) {
    final weekStart = widget.weekStart!;
    final viewportWidth = math.max(0.0, maxWidth - _leftLabelWidth);
    final baseColumnWidth = viewportWidth / 7.0;
    final columnWidth = math.max(
      _minDayWidth,
      baseColumnWidth * _dayWidthScale,
    );
    if (!_horizontalController.hasClients) {
      _horizontalController.layoutInitialOffset = _weekBufferDays * columnWidth;
    }

    // Синхронизация offset при ресайзе или смене недели
    if (_horizontalController.hasClients &&
        _lastColumnWidth > 0 &&
        columnWidth > 0) {
      final oldWeekStart = _lastWeekStart ?? weekStart;
      final oldVisibleStart = _visibleStart(oldWeekStart);
      final newVisibleStart = _visibleStart(weekStart);
      final bool weekChanged = oldWeekStart != weekStart;
      final bool sizeChanged = (_lastColumnWidth - columnWidth).abs() > 0.1;

      if (weekChanged || sizeChanged) {
        if (weekChanged && _pendingHeaderWeekChange) {
          _pendingHeaderWeekChange = false;
          final maxExtent = math.max(
            0.0,
            _weekTotalDays * columnWidth - viewportWidth,
          );
          final target = (_weekBufferDays * columnWidth)
              .clamp(0.0, maxExtent)
              .toDouble();
          final pos = _horizontalController.position;
          if ((pos.pixels - target).abs() > 0.5) {
            pos.correctPixels(target);
          }
        } else {
          _syncHorizontalOffset(
            oldVisibleStart: oldVisibleStart,
            newVisibleStart: newVisibleStart,
            oldColumnWidth: _lastColumnWidth,
            newColumnWidth: columnWidth,
            viewportWidth: viewportWidth,
          );
        }
      }
    }

    _lastColumnWidth = columnWidth;
    _lastWeekStart = weekStart;
    _lastMaxWidth = maxWidth;
    final layouts = _computeWeekLayout(events, weekStart);
    final bounds = <String, Rect?>{
      for (final event in events)
        event.task.id: _eventRect(
          event,
          layout: layouts[event.task.id] ?? const _EventLayoutInfo(0, 1),
        ),
    };
    final links = <(Rect, Rect)>[
      for (final event in events)
        if (bounds[event.task.parentTaskId] case final parent?)
          if (bounds[event.task.id] case final child?)
            if (child.left >= parent.right || child.right <= parent.left)
              (parent, child),
    ];

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            key: ValueKey('timeline.week-background'),
            color: context.colors.surfaceDim,
          ),
        ),
        // ─── Таймлайн: зум ВЫСОТЫ ───
        FixedVerticalFadeMask(
          topFade: _gridTopPadding + _dateOnlyHeight,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePinchPointerDown,
            onPointerMove: _handlePinchPointerMove,
            onPointerUp: _handlePinchPointerUp,
            onPointerCancel: _handlePinchPointerCancel,
            onPointerPanZoomStart: _handlePanZoomStart,
            onPointerPanZoomUpdate: _handlePanZoomUpdate,
            onPointerPanZoomEnd: _handlePanZoomEnd,
            onPointerSignal: _handlePointerSignal,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: _gridTopPadding),
              key: _verticalScrollKey,
              controller: _verticalController,
              physics: _verticalPhysics(),
              child: SizedBox(
                height: _totalHeight + 24,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: _leftLabelWidth,
                      height: _totalHeight + 24,
                      child: Stack(children: _buildWeekHourLabels()),
                    ),
                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _handleHorizontalScrollNotification,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          controller: _horizontalController,
                          physics: _horizontalPhysics(
                            columnWidth,
                            viewportWidth,
                          ),
                          child: SizedBox(
                            width: _weekTotalDays * columnWidth,
                            height: _totalHeight + 24,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onLongPressStart: _onSelectionLongPressStart,
                              onLongPressMoveUpdate: _onSelectionLongPressMove,
                              onLongPressEnd: _onSelectionLongPressEnd,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  ..._buildWeekColumnBackground(
                                    columnWidth,
                                    weekStart,
                                  ),
                                  ..._buildWeekHourGridlines(),
                                  if (links.isNotEmpty)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: CustomPaint(
                                          painter: _WeekTaskLinksPainter(
                                            context.colors,
                                            links,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ...events.map((event) {
                                    final layout =
                                        layouts[event.task.id] ??
                                        const _EventLayoutInfo(0, 1);
                                    return _buildDraggableEvent(
                                      event,
                                      layout,
                                      viewportWidth,
                                      weekColumnWidth: columnWidth,
                                    );
                                  }),
                                  _buildWeekNowLine(weekStart, columnWidth),
                                  _buildSelectionGhost(),
                                  _buildDropGhost(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // ─── Шапка дней: зум ШИРИНЫ ───
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _handleWidthPinchPointerDown,
          onPointerMove: _handleWidthPinchPointerMove,
          onPointerUp: _handleWidthPinchPointerUp,
          onPointerCancel: _handleWidthPinchPointerCancel,
          onPointerPanZoomStart: _handleWidthPanZoomStart,
          onPointerPanZoomUpdate: _handleWidthPanZoomUpdate,
          onPointerPanZoomEnd: _handleWidthPanZoomEnd,
          onPointerSignal: _handleWidthPointerSignal,
          child: _WeekGridHeader(
            weekStart: weekStart,
            showNavigation: widget.showWeekNavigation,
            anchorDate: widget.anchorDate ?? weekStart,
            topPadding: widget.topPadding,
            columnWidth: columnWidth,
            horizontalController: _horizontalController,
            onWeekChange: _handleHeaderWeekChange,
            onDaySelected: _handleHeaderDaySelected,
            onZoomIn: _zoomIn,
            onZoomOut: _zoomOut,
            onWidthZoomIn: _zoomWidthIn,
            onWidthZoomOut: _zoomWidthOut,
            scrollPhysics: _horizontalPhysics(columnWidth, viewportWidth),
            onHorizontalScroll: (offset) {
              if (!_horizontalController.hasClients) return;
              _syncingHeaderScroll = true;
              try {
                _horizontalController.follow(
                  offset.clamp(
                    0.0,
                    _horizontalController.position.maxScrollExtent,
                  ),
                );
              } finally {
                _syncingHeaderScroll = false;
              }
            },
            onHorizontalScrollEnd: _maybeNotifyWeekChange,
            footer: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRanges(columnWidth: columnWidth),
                if (_durationGap > 0) SizedBox(height: _durationGap),
                if (_dateOnlyHeight > 0)
                  _buildDateOnlyRow(columnWidth: columnWidth),
              ],
            ),
            onToggleUnscheduled: widget.watchUnscheduled == null
                ? null
                : _toggleUnscheduled,
            isUnscheduledVisible: _unscheduled != null,
            dateOnlyPanelToggle: _canToggleDateOnlyPanel
                ? _dateOnlyPanelButton()
                : null,
          ),
        ),
        if (_unscheduled case final stream?)
          _buildUnscheduledPanel(stream, maxWidth),
        _buildDraftFormOverlay(),
      ],
    );
  }

  Widget _buildDayView(List<TaskEvent> events, double maxWidth) {
    final availableWidth = math.max(0.0, maxWidth - _leftLabelWidth - 24.0);
    _lastDayViewWidth = availableWidth;
    _lastMaxWidth = maxWidth;
    final layouts = _computeLayout(events);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _handlePinchPointerDown,
          onPointerMove: _handlePinchPointerMove,
          onPointerUp: _handlePinchPointerUp,
          onPointerCancel: _handlePinchPointerCancel,
          onPointerPanZoomStart: _handlePanZoomStart,
          onPointerPanZoomUpdate: _handlePanZoomUpdate,
          onPointerPanZoomEnd: _handlePanZoomEnd,
          onPointerSignal: _handlePointerSignal,
          child: SingleChildScrollView(
            key: _verticalScrollKey,
            controller: _verticalController,
            physics: _verticalPhysics(),
            padding: EdgeInsets.only(top: _gridTopPadding),
            child: SizedBox(
              width: maxWidth,
              height: _totalHeight + 24,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPressStart: _onSelectionLongPressStart,
                onLongPressMoveUpdate: _onSelectionLongPressMove,
                onLongPressEnd: _onSelectionLongPressEnd,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ..._buildHourRows(),
                    ...events.map((event) {
                      final layout =
                          layouts[event.task.id] ??
                          const _EventLayoutInfo(0, 1);
                      return _buildDraggableEvent(
                        event,
                        layout,
                        availableWidth,
                      );
                    }),
                    _buildNowLine(),
                    _buildSelectionGhost(),
                    _buildDropGhost(),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: widget.topPadding,
          left: 0,
          right: 0,
          child: _buildRanges(),
        ),
        if (_dateOnlyHeight > 0)
          Positioned(
            top: widget.topPadding + _rangeHeight + _durationGap,
            left: 0,
            right: 0,
            child: _buildDateOnlyRow(),
          ),
        if (_canToggleDateOnlyPanel && widget.dateOnlyTasks.isNotEmpty)
          Positioned(
            top: widget.topPadding + 3,
            right: 8,
            child: _dateOnlyPanelButton(),
          ),
        _buildDraftFormOverlay(),
      ],
    );
  }
  // --- UI Builders ---

  List<Widget> _buildHourRows() {
    return List.generate(_endHour - _startHour + 1, (index) {
      final hour = _startHour + index;
      return Positioned(
        top: index * _hourHeight,
        left: 0,
        right: 0,
        child: Row(
          children: [
            SizedBox(
              width: _leftLabelWidth,
              child: Text(
                '${hour.toString().padLeft(2, '0')}:00',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: context.colors.mutedInk(0x62),
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ColoredBox(
                color: context.colors.isDark
                    ? const Color(0xFF2A2A2A)
                    : context.colors.borderGlass,
                child: SizedBox(height: 1),
              ),
            ),
          ],
        ),
      );
    });
  }

  List<Widget> _buildWeekHourLabels() {
    return List.generate(_endHour - _startHour + 1, (index) {
      final hour = _startHour + index;
      return Positioned(
        top: math.max(0, index * _hourHeight - 8),
        left: 0,
        right: 10,
        child: Text(
          '${hour.toString().padLeft(2, '0')}:00',
          textAlign: TextAlign.right,
          style: TextStyle(color: context.colors.mutedInk(0xB3), fontSize: 11),
        ),
      );
    });
  }

  List<Widget> _buildWeekHourGridlines() {
    return List.generate(_endHour - _startHour + 1, (index) {
      return Positioned(
        top: index * _hourHeight,
        left: 0,
        right: 0,
        child: ColoredBox(
          color: _weekGridLine(context),
          child: SizedBox(height: 1),
        ),
      );
    });
  }

  List<Widget> _buildWeekColumnBackground(
    double columnWidth,
    DateTime weekStart,
  ) {
    final visibleStart = _visibleStart(weekStart);
    final today = DateTime.now();
    final todayIndex = _daysBetween(visibleStart, today);

    return [
      if (todayIndex >= 0 && todayIndex < _weekTotalDays)
        Positioned(
          left: todayIndex * columnWidth,
          top: 0,
          bottom: 0,
          width: columnWidth,
          child: ColoredBox(color: context.colors.neutralInk.withAlpha(0x0B)),
        ),
      for (var i = 0; i < _weekTotalDays; i++)
        Positioned(
          left: i * columnWidth,
          top: 0,
          bottom: 0,
          width: 1,
          child: ColoredBox(color: _weekGridLine(context)),
        ),
    ];
  }

  Widget _buildNowLine({bool includeGutterOffset = true}) {
    final now = DateTime.now();
    final y = (now.hour * 60 + now.minute - _startHour * 60) / 60 * _hourHeight;
    return Positioned(
      top: y,
      left: 0,
      right: 0,
      child: Row(
        children: [
          SizedBox(width: includeGutterOffset ? _leftLabelWidth + 4 : 0),
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: SizedBox(width: 10, height: 10),
          ),
          Expanded(
            child: CustomPaint(
              size: const Size(double.infinity, 1.5),
              painter: _DashedLinePainter(
                color: context.colors.primaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekNowLine(DateTime weekStart, double columnWidth) {
    final visibleStart = _visibleStart(weekStart);
    final now = DateTime.now();
    final todayIndex = _daysBetween(visibleStart, now);
    if (todayIndex < 0 || todayIndex >= _weekTotalDays)
      return const SizedBox.shrink();

    final y = (now.hour * 60 + now.minute - _startHour * 60) / 60 * _hourHeight;
    return Positioned(
      top: y - 4,
      left: (todayIndex - now.weekday + 1) * columnWidth,
      width: 7 * columnWidth,
      child: IgnorePointer(
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: SizedBox(width: 8, height: 8),
            ),
            Expanded(
              child: ColoredBox(
                color: context.colors.primaryContainer,
                child: SizedBox(height: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDraggableEvent(
    TaskEvent event,
    _EventLayoutInfo layout,
    double availableWidth, {
    double? weekColumnWidth,
  }) {
    final isResizing = _resizingId == event.task.id;
    final displayStart = isResizing
        ? (_ghostStart ?? event.startMinutes)
        : event.startMinutes;
    final displayDuration = isResizing
        ? (_ghostDuration ?? event.durationMinutes)
        : event.durationMinutes;
    final top = (displayStart - _startHour * 60) / 60 * _hourHeight;
    final visualHeight = _eventHeight(displayDuration);

    double eventLeft;
    double eventWidth;

    if (widget.weekStart != null &&
        weekColumnWidth != null &&
        weekColumnWidth > 0) {
      final rect = _eventRect(event, layout: layout);
      if (rect == null) return const SizedBox.shrink();
      eventWidth = rect.width;
      eventLeft = rect.left;
    } else {
      eventWidth = math.max(0.0, availableWidth * layout.widthFactor - 4);
      eventLeft = _leftLabelWidth + 12 + availableWidth * layout.leftFactor + 2;
    }

    return Positioned(
      key: ValueKey(event.task.id),
      top: top + 2,
      left: eventLeft,
      width: eventWidth,
      height: visualHeight,
      child: TaskDraggable(
        task: event.task,
        sourceTimeline: this,
        feedbackVisible: _timedDragFeedbackVisible,
        enabled:
            _resizingId == null &&
            !_pendingEventPlacements.containsKey(event.task.id) &&
            !_pinching &&
            !_panZooming &&
            !_widthPinching &&
            !_widthPanZooming,
        child: _EventTile(
          event: event,
          compact: weekColumnWidth != null,
          height: visualHeight,
          isResizing: isResizing,
          onResizeStart: (d) => _onResizeStart(event, d),
          onResizeUpdate: (d) => _onResizeUpdate(event, d),
          onResizeEnd: (d) => _onResizeEnd(event, d),
          onToggleTask: () => widget.onToggleTask(event.task),
          ghostStart: isResizing ? _ghostStart : null,
          ghostDuration: isResizing ? _ghostDuration : null,
        ),
      ),
    );
  }
}

// --- Вспомогательные классы и виджеты ---

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.height,
    required this.isResizing,
    required this.onResizeStart,
    required this.onResizeUpdate,
    required this.onResizeEnd,
    required this.onToggleTask,
    this.ghostStart,
    this.ghostDuration,
    this.compact = false,
  });

  final TaskEvent event;
  final double height;
  final bool isResizing;
  final ValueChanged<DragStartDetails> onResizeStart;
  final ValueChanged<DragUpdateDetails> onResizeUpdate;
  final ValueChanged<DragEndDetails> onResizeEnd;
  final VoidCallback onToggleTask;
  final int? ghostStart;
  final int? ghostDuration;
  final bool compact;

  Widget _compactTile(BuildContext context, TimeOfDay start, TimeOfDay end) {
    final accent = event.accentColor;
    final strength = event.isCompleted ? .35 : .85;
    final radius = BorderRadius.circular(10);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: accent.withValues(alpha: strength)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              accent.withValues(alpha: .28),
              _weekGridSurface(context),
            ),
            Color.alphaBlend(
              accent.withValues(alpha: .12),
              _weekGridSurface(context),
            ),
          ],
        ),
        boxShadow: [
          BoxShadow(color: accent.withValues(alpha: .16), blurRadius: 10),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              SizedBox(
                width: 4,
                height: double.infinity,
                child: ColoredBox(color: accent.withValues(alpha: strength)),
              ),
              if (constraints.maxWidth >= 65)
                IconButton(
                  tooltip: event.isCompleted
                      ? context.l10n.reopenTask
                      : context.l10n.markDone,
                  constraints: const BoxConstraints.tightFor(
                    width: 27,
                    height: 28,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: math.min(15, height - 2),
                  color: context.colors.readableAccent(accent),
                  onPressed: onToggleTask,
                  icon: Icon(
                    event.isCompleted ? Icons.check_circle : Icons.task_alt,
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: LayoutBuilder(
                    builder: (context, textBounds) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: textBounds.maxWidth,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.1,
                                fontWeight: FontWeight.w600,
                                color: context.colors.onSurface,
                                decoration: event.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            if (height >= 24)
                              Text(
                                '${start.format(context)} – ${end.format(context)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.1,
                                  color: context.colors.mutedInk(0xB3),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TimeOfDay _minutesToTime(int minutes) =>
      TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);

  @override
  Widget build(BuildContext context) {
    final accent = event.accentColor;
    final isInteracting = isResizing;
    final start = ghostStart == null
        ? event.startTime
        : _minutesToTime(ghostStart!);
    final TimeOfDay end;

    if (ghostStart != null && ghostDuration != null) {
      end = _minutesToTime(ghostStart! + ghostDuration!);
    } else if (ghostDuration != null) {
      end = _minutesToTime(event.startMinutes + ghostDuration!);
    } else {
      end = event.endTime;
    }

    final borderRadius = BorderRadius.circular(14);

    return Stack(
      children: [
        if (compact)
          Positioned.fill(child: _compactTile(context, start, end))
        else
          ClipRRect(
            borderRadius: borderRadius,
            child: Container(
              color: context.colors.surfaceContainerLow,

              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.fromLTRB(20, 2, 10, 2),
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomCenter,
                    colors: [
                      if (event.isCompleted)
                        context.colors.neutralInk.withOpacity(0.05)
                      else
                        accent.withOpacity(0.22),
                      context.colors.neutralInk.withOpacity(0.06),
                      Colors.black.withOpacity(0.01),
                    ],
                  ),
                  border: Border.all(
                    color: isInteracting
                        ? accent.withOpacity(0.95)
                        : context.colors.neutralInk.withOpacity(
                            event.isCompleted ? 0.08 : 0.14,
                          ),
                    width: isInteracting ? 1.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(
                        isInteracting ? 0.35 : 0.18,
                      ),
                      blurRadius: isInteracting ? 22 : 10,
                      offset: const Offset(0, 8),
                    ),
                    if (isInteracting)
                      BoxShadow(
                        color: accent.withOpacity(0.25),
                        blurRadius: 18,
                      ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final showTitle = height > 34 && constraints.maxWidth > 40;
                    final showTime = height > 54 && constraints.maxWidth > 70;
                    final showDragHandle =
                        height > 36 && constraints.maxWidth > 88;

                    return Row(
                      children: [
                        CheckDot(
                          isCompleted: event.isCompleted,
                          onCheckChanged: onToggleTask,
                          isSelected: false,
                          isOverdue: false,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (showTitle)
                                Text(
                                  event.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    decoration: event.isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                    decorationColor: accent.withOpacity(0.8),
                                    decorationThickness: 1.6,
                                    color: event.isCompleted
                                        ? (context.colors.isDark
                                              ? context.colors.neutralInk
                                                    .withOpacity(0.65)
                                              : context.colors.onSurfaceVariant)
                                        : context.colors.neutralInk,
                                    fontWeight: event.isCompleted
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              if (showTime) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '${start.format(context)} - ${end.format(context)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.colors.isDark
                                        ? context.colors.neutralInk.withOpacity(
                                            isInteracting ? 0.8 : 0.55,
                                          )
                                        : context.colors.onSurfaceVariant,
                                    fontSize: 11.5,
                                    fontWeight: isInteracting
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (showDragHandle)
                          Icon(
                            Icons.drag_indicator,
                            color: context.colors.neutralInk.withAlpha(0x3D),
                            size: 16,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: compact ? math.min(10, height / 3) : _resizeHandleHeight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragStart: onResizeStart,
            onVerticalDragUpdate: onResizeUpdate,
            onVerticalDragEnd: onResizeEnd,
            child: Container(
              color: Colors.transparent,
              alignment: Alignment.center,
              child: Container(
                width: compact ? 20 : 34,
                height: compact ? (height >= 42 ? 2 : 0) : 4,
                decoration: BoxDecoration(
                  color: context.colors.neutralInk.withOpacity(
                    isInteracting ? 0.55 : 0.16,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        if (!compact)
          Positioned(
            top: 8,
            bottom: 8,
            left: 6,
            child: IgnorePointer(
              child: Container(
                width: 5,
                decoration: BoxDecoration(
                  color: event.isCompleted ? accent.withOpacity(0.45) : accent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(color: accent.withOpacity(0.35), blurRadius: 6),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _WeekGridHeader extends StatefulWidget {
  const _WeekGridHeader({
    required this.weekStart,
    required this.anchorDate,
    required this.topPadding,
    required this.columnWidth,
    required this.horizontalController,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onWidthZoomIn,
    required this.onWidthZoomOut,
    required this.scrollPhysics,
    required this.onHorizontalScroll,
    required this.onHorizontalScrollEnd,
    required this.onDaySelected,
    this.footer,
    this.showNavigation = true,
    this.onWeekChange,
    this.onToggleUnscheduled,
    this.isUnscheduledVisible = false,
    this.dateOnlyPanelToggle,
  });

  final DateTime weekStart;
  final DateTime anchorDate;
  final double topPadding;
  final double columnWidth;
  final ScrollController horizontalController;
  final ValueChanged<DateTime>? onWeekChange;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onWidthZoomIn;
  final VoidCallback onWidthZoomOut;
  final bool showNavigation;
  final Widget? footer;
  final VoidCallback? onToggleUnscheduled;
  final bool isUnscheduledVisible;
  final Widget? dateOnlyPanelToggle;
  final ScrollPhysics scrollPhysics;
  final ValueChanged<double> onHorizontalScroll;
  final ValueChanged<double> onHorizontalScrollEnd;

  @override
  State<_WeekGridHeader> createState() => _WeekGridHeaderState();
}

class _WeekGridHeaderState extends State<_WeekGridHeader> {
  late final _TimelineScrollController _daysScroll;
  bool _syncingDays = false;

  void _syncFromGrid() {
    if (!_daysScroll.hasClients || !widget.horizontalController.hasClients) {
      return;
    }
    final offset = widget.horizontalController.offset.clamp(
      0.0,
      _daysScroll.position.maxScrollExtent,
    );
    if ((_daysScroll.offset - offset).abs() < .1) return;
    _syncingDays = true;
    try {
      _daysScroll.follow(offset);
    } finally {
      _syncingDays = false;
    }
  }

  void _syncToGrid() {
    _updateWeekHighlight();
    if (!_syncingDays && _daysScroll.hasClients) {
      widget.onHorizontalScroll(_daysScroll.offset);
    }
  }

  // Notify only at week boundaries, not on every pixel of horizontal scrolling.
  void _updateWeekHighlight() {
    if (!_daysScroll.hasClients ||
        !_daysScroll.position.hasContentDimensions ||
        widget.columnWidth <= 0) {
      return;
    }
    final index =
        ((_daysScroll.offset + _daysScroll.position.viewportDimension / 2) /
                widget.columnWidth)
            .floor()
            .clamp(0, _weekTotalDays - 1);
    final day = _addDays(_visibleStart(widget.weekStart), index);
    final week = _addDays(day, 1 - day.weekday);
    _highlightedWeek.value = week;
  }

  // Highlight changes immediately; the selected data period can update later.
  late final ValueNotifier<DateTime> _highlightedWeek;

  static int _absDay(DateTime date) => _daysBetween(DateTime(2000), date);

  double get _currentCenterAbs => _absDay(_highlightedWeek.value) + 3.0;

  // Membership in the highlighted seven-day window.
  double _weekMembership(double dayAbs) {
    final overlap =
        math.min(dayAbs + 0.5, _currentCenterAbs + 3.5) -
        math.max(dayAbs - 0.5, _currentCenterAbs - 3.5);
    return overlap.clamp(0.0, 1.0).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _highlightedWeek = ValueNotifier(widget.weekStart);
    _daysScroll = _TimelineScrollController(
      initialScrollOffset: widget.horizontalController.hasClients
          ? widget.horizontalController.offset
          : _weekBufferDays * widget.columnWidth,
    )..addListener(_syncToGrid);
    widget.horizontalController.addListener(_syncFromGrid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncFromGrid();
    });
  }

  @override
  void didUpdateWidget(covariant _WeekGridHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.horizontalController != widget.horizontalController) {
      oldWidget.horizontalController.removeListener(_syncFromGrid);
      widget.horizontalController.addListener(_syncFromGrid);
    }
    if ((oldWidget.weekStart != widget.weekStart ||
            oldWidget.columnWidth != widget.columnWidth) &&
        _daysScroll.hasClients &&
        widget.horizontalController.hasClients) {
      // The grid has already rebased its offset during this build. Apply the
      // same correction before laying out the new header dates, without
      // notifying scroll listeners or starting another snap simulation.
      _daysScroll.position.correctPixels(widget.horizontalController.offset);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncFromGrid();
    });
    if (oldWidget.weekStart != widget.weekStart) {
      _highlightedWeek.value = widget.weekStart;
    }
  }

  @override
  void dispose() {
    widget.horizontalController.removeListener(_syncFromGrid);
    _daysScroll.dispose();
    _highlightedWeek.dispose();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: widget.anchorDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2140),
    );
    if (date != null) widget.onDaySelected(date);
  }

  Widget _glassIconButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return Tooltip(
      message: tooltip,
      child: _GlassBox(
        borderRadius: 999,
        child: Material(
          color: Colors.transparent,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            icon: Icon(icon, color: context.colors.mutedInk(0xB3), size: 20),
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _highlightedWeek,
      builder: (context, _) => _buildHeader(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = context.l10n;
    final formatDate = context.dateFormat('Md');
    final displayedWeek = _highlightedWeek.value;
    final today = _dateOnly(DateTime.now());
    final weekEnd = _addDays(displayedWeek, 6);
    final visibleStart = _addDays(widget.weekStart, -_weekBufferDays);
    final hasNav = widget.onWeekChange != null;
    final isCurrentWeek =
        _isSameDay(today, displayedWeek) ||
        _isSameDay(today, weekEnd) ||
        (today.isAfter(displayedWeek) && today.isBefore(weekEnd));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.topPadding),
        if (hasNav && widget.showNavigation)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Center(
                    // A shader mask around the scroll view isolates the
                    // selector from the moving grid behind the toolbar.
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(
                        context,
                      ).copyWith(overscroll: false, scrollbars: false),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _glassIconButton(
                              Icons.chevron_left,
                              l10n.previousWeek,
                              () => widget.onWeekChange!(
                                _addDays(displayedWeek, -7),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _GlassBox(
                              key: const ValueKey('timeline.week-selector'),
                              borderRadius: 999,
                              blur: 20,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _pickDate(context),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 200,
                                          ),
                                          transitionBuilder:
                                              (child, animation) {
                                                return FadeTransition(
                                                  opacity: animation,
                                                  child: SizeTransition(
                                                    sizeFactor: animation,
                                                    child: child,
                                                  ),
                                                );
                                              },
                                          child: isCurrentWeek
                                              ? Text(
                                                  l10n.thisWeek.toUpperCase(),
                                                  key: const ValueKey(
                                                    'this_week_text',
                                                  ),
                                                  style: context
                                                      .typography
                                                      .codeLabel,
                                                )
                                              : const SizedBox.shrink(
                                                  key: ValueKey('empty_space'),
                                                ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${formatDate.format(displayedWeek)} – ${formatDate.format(weekEnd)}',
                                          style: TextStyle(
                                            color: context.colors.neutralInk,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _glassIconButton(
                              Icons.chevron_right,
                              l10n.nextWeek,
                              () => widget.onWeekChange!(
                                _addDays(displayedWeek, 7),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _glassIconButton(
                              Icons.remove,
                              l10n.zoomOut,
                              widget.onZoomOut,
                            ),
                            _glassIconButton(
                              Icons.add,
                              l10n.zoomIn,
                              widget.onZoomIn,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.onToggleUnscheduled != null)
                  _glassIconButton(
                    widget.isUnscheduledVisible
                        ? Icons.visibility_off_outlined
                        : Icons.inbox_outlined,
                    widget.isUnscheduledVisible
                        ? l10n.hideUnscheduledPanel
                        : l10n.showUnscheduledTasks,
                    widget.onToggleUnscheduled!,
                  ),
                if (widget.dateOnlyPanelToggle case final toggle?) ...[
                  const SizedBox(width: 6),
                  toggle,
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: _leftLabelWidth, bottom: 10),
          child: SizedBox(
            height: math.max(64, MediaQuery.textScalerOf(context).scale(64)),
            child: _buildWeekDayStrip(context, visibleStart, today, hasNav),
          ),
        ),
        if (widget.footer != null) widget.footer!,
      ],
    );
  }

  static final _dayPillBlur = ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10);

  double get _dayPillExtent =>
      math.max(30, MediaQuery.textScalerOf(context).scale(19) * 1.3);

  Widget _buildWeekDayStrip(
    BuildContext context,
    DateTime visibleStart,
    DateTime today,
    bool hasNav,
  ) {
    // Keep the pills in the same compositing scene as the grid underneath.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(overscroll: false, scrollbars: false),
      child: ClipRect(
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (!_syncingDays &&
                notification.depth == 0 &&
                notification is ScrollEndNotification) {
              widget.onHorizontalScrollEnd(_daysScroll.offset);
            }
            return false;
          },
          child: SingleChildScrollView(
            key: const ValueKey('timeline.header-scroll'),
            scrollDirection: Axis.horizontal,
            controller: _daysScroll,
            physics: widget.scrollPhysics,
            child: BackdropGroup(
              child: ValueListenableBuilder<bool>(
                valueListenable: SettingsService.hasBlur,
                builder: (context, blurEnabled, _) => AnimatedBuilder(
                  animation: _highlightedWeek,
                  builder: (context, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < _weekTotalDays; index++)
                        _buildDayPill(
                          _addDays(visibleStart, index),
                          today,
                          hasNav: hasNav,
                          blurEnabled: blurEnabled,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayPill(
    DateTime date,
    DateTime today, {
    required bool hasNav,
    required bool blurEnabled,
  }) {
    final isToday = _isSameDay(date, today);
    final isAnchor = _isSameDay(date, widget.anchorDate);
    final membership = _weekMembership(_absDay(date).toDouble());
    final radius = BorderRadius.circular(14);
    return SizedBox(
      key: ValueKey(('timeline.day', _dateOnly(date))),
      width: widget.columnWidth,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter.grouped(
            enabled: blurEnabled,
            filter: _dayPillBlur,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: radius,
                onTap: hasNav ? () => widget.onDaySelected(date) : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: isToday
                        ? context.colors.primaryContainer.withValues(
                            alpha: .11 + .04 * membership,
                          )
                        : context.colors.neutralInk.withValues(
                            alpha: .025 + .035 * membership,
                          ),
                    borderRadius: radius,
                    border: Border.all(
                      color: isToday
                          ? context.colors.primaryContainer
                          : isAnchor
                          ? context.colors.neutralInk.withValues(alpha: .6)
                          : context.colors.borderGlass,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          context.dateFormat('E').format(date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isToday
                                ? context.colors.primaryContainer
                                : context.colors.neutralInk.withValues(
                                    alpha: .88,
                                  ),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        width: _dayPillExtent,
                        height: _dayPillExtent,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isToday
                              ? LinearGradient(
                                  colors: [
                                    context.colors.accentFill,
                                    context.colors.accentFill.withValues(
                                      alpha: .85,
                                    ),
                                  ],
                                )
                              : null,
                          boxShadow: isToday
                              ? [
                                  BoxShadow(
                                    color: context.colors.accentFill.withValues(
                                      alpha: .35,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '${date.day}',
                          style: TextStyle(
                            color: isToday && !context.colors.isDark
                                ? context.colors.onAccentFill
                                : context.colors.neutralInk,
                            fontWeight: FontWeight.w500,
                            fontSize: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassBox extends StatelessWidget {
  const _GlassBox({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.blur = 16,
  });
  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry padding = EdgeInsets.zero;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                context.colors.neutralInk.withOpacity(0.10),
                context.colors.neutralInk.withOpacity(0.04),
              ],
            ),
            border: Border.all(
              color: context.colors.neutralInk.withOpacity(0.14),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _TimelineScrollController extends ScrollController {
  _TimelineScrollController({super.initialScrollOffset});

  double? layoutInitialOffset;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _TimelineScrollPosition(
    physics: physics,
    context: context,
    initialPixels: layoutInitialOffset ?? initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
  );

  void follow(double offset) {
    if (!hasClients || !position.hasContentDimensions) return;
    (position as _TimelineScrollPosition).follow(
      offset
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble(),
    );
  }
}

class _TimelineScrollPosition extends ScrollPositionWithSingleContext {
  _TimelineScrollPosition({
    required super.physics,
    required super.context,
    required super.initialPixels,
    required super.keepScrollOffset,
    super.oldPosition,
  });
  bool _pointerScrolling = false;

  void follow(double offset) {
    if ((pixels - offset).abs() < .1) return;
    // Update the follower without starting another ballistic snap simulation.
    goIdle();
    forcePixels(offset);
  }

  @override
  void pointerScroll(double delta) {
    _pointerScrolling = true;
    try {
      super.pointerScroll(delta);
    } finally {
      _pointerScrolling = false;
    }
  }
}

class _FlexibleSnapScrollPhysics extends ScrollPhysics {
  const _FlexibleSnapScrollPhysics({
    required this.columnWidth,
    required this.viewportWidth,
    ScrollPhysics? parent,
  }) : super(parent: parent);

  final double columnWidth;
  final double viewportWidth;

  @override
  _FlexibleSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _FlexibleSnapScrollPhysics(
      columnWidth: columnWidth,
      viewportWidth: viewportWidth,
      parent: buildParent(ancestor),
    );
  }

  /// Вычисляет "умный" шаг снаппинга на основе того,
  /// сколько дней помещается в видимую область.
  double get _snapStep {
    if (columnWidth <= 0 || viewportWidth <= 0) return columnWidth;

    final daysInView = viewportWidth / columnWidth;

    // Адаптивный шаг:
    // - Если помещается много дней — снапим по целым дням
    // - Если помещается около 1 дня — снапим по половине
    // - Если экран очень узкий — снапим по трети дня
    if (daysInView >= 1.5) {
      return columnWidth;
    } else if (daysInView >= 0.75) {
      return columnWidth / 2;
    } else {
      return columnWidth / 3;
    }
  }

  double _getTargetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    final step = _snapStep;
    if (step <= 0) return position.pixels;

    double page = position.pixels / step;

    // Учитываем скорость броска для более естественного снаппинга.
    // Если пользователь бросил скролл с большой скоростью,
    // продолжаем движение в том же направлении до следующей границы.
    final velocityThreshold = tolerance.velocity * 2.5;

    if (velocity.abs() > velocityThreshold) {
      // Большая скорость — снапим в направлении движения
      final natural = super.createBallisticSimulation(position, velocity);
      page = ((natural?.x(double.infinity) ?? position.pixels) / step)
          .roundToDouble();
    } else {
      // Маленькая скорость — снапим к ближайшей границе
      page = page.roundToDouble();
    }

    return page * step;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position is _TimelineScrollPosition && position._pointerScrolling)
      return null;
    // Если вышли за границы — используем стандартную физику для отскока
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }

    final step = _snapStep;
    if (step <= 0) {
      return super.createBallisticSimulation(position, velocity);
    }

    const tolerance = Tolerance.defaultTolerance;
    final minTarget = (position.minScrollExtent / step).ceil() * step;
    final maxTarget = (position.maxScrollExtent / step).floor() * step;
    final target = _getTargetPixels(
      position,
      tolerance,
      velocity,
    ).clamp(minTarget, math.max(minTarget, maxTarget)).toDouble();

    // Если текущая позиция уже достаточно близка к цели — ничего не делаем
    if ((target - position.pixels).abs() < tolerance.distance) {
      return null;
    }

    // Иначе запускаем плавную анимацию к целевой позиции
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => true;
}

class _WeekTaskLinksPainter extends CustomPainter {
  final AppPalette colors;

  const _WeekTaskLinksPainter(this.colors, this.links);

  final List<(Rect, Rect)> links;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = colors.primary.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    final dot = Paint()..color = colors.primary;
    for (final (parent, child) in links) {
      final forward = parent.center.dx < child.center.dx;
      final start = forward ? parent.centerRight : parent.centerLeft;
      final end = forward ? child.centerLeft : child.centerRight;
      final middle = (start.dx + end.dx) / 2;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(middle, start.dy, middle, end.dy, end.dx, end.dy);
      canvas.drawPath(path, line);
      canvas.drawCircle(end, 3, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _WeekTaskLinksPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.links != links;
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});
  final Color color;
  static const _dashWidth = 6.0;
  static const _dashGap = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withAlpha(150)
      ..strokeWidth = size.height
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    var startX = 0.0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, size.height / 2),
        Offset((startX + _dashWidth).clamp(0.0, size.width), size.height / 2),
        paint,
      );
      startX += _dashWidth + _dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      color != oldDelegate.color;
}

class _EventLayoutInfo {
  const _EventLayoutInfo(this.leftFactor, this.widthFactor);
  final double leftFactor;
  final double widthFactor;
}

// --- Helpers ---

int _snapToGrid(int minutes) => (minutes / _snapMinutes).round() * _snapMinutes;
int _clampInt(int value, int min, int max) => value.clamp(min, max);
DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime _addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);
int _daysBetween(DateTime a, DateTime b) =>
    _dateOnly(b).difference(_dateOnly(a)).inDays;
DateTime _visibleStart(DateTime weekStart) =>
    _addDays(_dateOnly(weekStart), -_weekBufferDays);
DateTime _visibleEnd(DateTime weekStart) =>
    _addDays(_visibleStart(weekStart), _weekTotalDays - 1);
bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
