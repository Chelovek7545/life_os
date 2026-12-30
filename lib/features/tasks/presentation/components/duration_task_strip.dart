import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/l10n/l10n.dart';
import 'duration_task_layout.dart';

/// Continuous date ranges with edge resizing and immediate drag movement.
class DurationTaskStrip extends StatefulWidget {
  const DurationTaskStrip({
    super.key,
    required this.tasks,
    required this.firstDay,
    required this.dayCount,
    required this.columnWidth,
    required this.onChanged,
    required this.onOpen,
    this.onCreate,
    this.viewportWidth,
    this.viewportOffset = 0,
    this.showDayLabels = false,
  });
  final Future<void> Function(Task)? onCreate;
  final double? viewportWidth;
  final double viewportOffset;
  final bool showDayLabels;
  final List<Task> tasks;
  final DateTime firstDay;
  final int dayCount;
  final double columnWidth;
  final Future<void> Function(Task, DateTime, DateTime) onChanged;
  final ValueChanged<Task> onOpen;
  @override
  State<DurationTaskStrip> createState() => _DurationTaskStripState();
}

class _DurationTaskStripState extends State<DurationTaskStrip> {
  final Map<String, (DateTime, DateTime)> _drafts = {};
  // Keep the accepted geometry until the task stream confirms it, rather than
  // exposing the old snapshot between command completion and publication.
  final Map<String, (DateTime, DateTime)> _savedRanges = {};

  (DateTime, DateTime) _rangeFor(Task task) =>
      _drafts[task.id] ??
      _savedRanges[task.id] ??
      (task.startsAt!, task.endsAt!);
  int? _creationAnchor, _creationEnd;
  bool _naming = false;
  bool _creatingSaving = false;
  Task? _creationTask;
  final _name = TextEditingController();

  @override
  void didUpdateWidget(covariant DurationTaskStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tasks = {for (final task in widget.tasks) task.id: task};
    _savedRanges.removeWhere((id, range) {
      final task = tasks[id];
      return task == null ||
          (task.startsAt == range.$1 && task.endsAt == range.$2);
    });
    if (oldWidget.firstDay != widget.firstDay ||
        oldWidget.dayCount != widget.dayCount) {
      _creationAnchor = null;
      _creationEnd = null;
      _creationTask = null;
      _naming = false;
      _name.clear();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  int _dayAt(double x) =>
      (x / widget.columnWidth).floor().clamp(0, widget.dayCount - 1);
  int get _creationFrom => math.min(_creationAnchor!, _creationEnd!);
  int get _creationUntil => math.max(_creationAnchor!, _creationEnd!);

  void _cancelCreation() {
    if (_creatingSaving) return;
    setState(() {
      _creationAnchor = null;
      _creationEnd = null;
      _creationTask = null;
      _naming = false;
      _name.clear();
    });
  }

  void _finishCreation() {
    if (_creationAnchor == null ||
        _creationEnd == null ||
        _creationFrom == _creationUntil) {
      _cancelCreation();
      return;
    }
    DateTime date(int index) {
      final day = DateUtils.addDaysToDate(widget.firstDay, index);
      return DateTime(day.year, day.month, day.day, 0, 0, 0, 1);
    }

    setState(() {
      _creationTask = Task.blank().copyWith(
        startsAt: Wrapped(date(_creationFrom)),
        endsAt: Wrapped(date(_creationUntil)),
      );
      _naming = true;
    });
  }

  Future<void> _submitCreation() async {
    final title = _name.text.trim();
    final task = _creationTask;
    final create = widget.onCreate;
    if (_creatingSaving || title.isEmpty || task == null || create == null) {
      return;
    }
    setState(() => _creatingSaving = true);
    try {
      await create(task.copyWith(title: title));
      if (!mounted) return;
      setState(() => _creatingSaving = false);
      _cancelCreation();
    } catch (_) {
      if (!mounted) return;
      setState(() => _creatingSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.taskSaveError)));
    }
  }

  Widget _creationSurface() => Positioned.fill(
    child: GestureDetector(
      key: const ValueKey('duration.create-surface'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragDown: widget.onCreate == null || _naming || _saving
          ? null
          : (details) {
              _creationAnchor = _dayAt(details.localPosition.dx);
            },
      onHorizontalDragStart: widget.onCreate == null || _naming || _saving
          ? null
          : (details) {
              setState(() => _creationEnd = _dayAt(details.localPosition.dx));
            },
      onHorizontalDragUpdate: widget.onCreate == null || _naming || _saving
          ? null
          : (details) {
              setState(() => _creationEnd = _dayAt(details.localPosition.dx));
            },
      onHorizontalDragEnd: widget.onCreate == null || _naming || _saving
          ? null
          : (_) => _finishCreation(),
      onHorizontalDragCancel: widget.onCreate == null || _naming
          ? null
          : _cancelCreation,
      child: const ColoredBox(color: Colors.transparent),
    ),
  );

  Widget _creationGhost(double rowTop) {
    final left = _creationFrom * widget.columnWidth + 3;
    final width = math.max(
      1.0,
      (_creationUntil - _creationFrom + 1) * widget.columnWidth - 6,
    );
    final viewportRight =
        widget.viewportOffset +
        (widget.viewportWidth ?? widget.columnWidth * widget.dayCount);
    final editorLeft = math.max(left, widget.viewportOffset);
    final editorWidth = math.max(
      1.0,
      math.min(left + width, viewportRight) - editorLeft,
    );
    return Positioned(
      key: const ValueKey('duration.create-ghost'),
      left: left,
      top: rowTop,
      width: width,
      height: 30,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0x668BCAB7),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFF8BCAB7)),
        ),
        child: _naming
            ? Stack(
                children: [
                  Positioned(
                    left: (editorLeft - left).clamp(0.0, width),
                    top: 0,
                    bottom: 0,
                    width: editorWidth,
                    child: _creationEditor(),
                  ),
                ],
              )
            : IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.l10n.newTask,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _creationEditor() => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): _cancelCreation,
    },
    child: Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, box) {
          Widget action(
            String key,
            String tooltip,
            IconData icon,
            VoidCallback? onPressed,
          ) => SizedBox(
            width: 26,
            height: 28,
            child: IconButton(
              key: ValueKey(key),
              tooltip: tooltip,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 26, height: 28),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onPressed,
              icon: Icon(icon, size: 17),
            ),
          );
          return Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('duration.create-title'),
                  controller: _name,
                  autofocus: true,
                  enabled: !_creatingSaving,
                  textInputAction: TextInputAction.done,
                  textAlignVertical: TextAlignVertical.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.colors.onSurface,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submitCreation(),
                  decoration: InputDecoration(
                    hintText: context.l10n.taskTitle,
                    isDense: true,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              if (_creatingSaving && box.maxWidth >= 40)
                const SizedBox(
                  width: 26,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (!_creatingSaving) ...[
                if (box.maxWidth >= 90)
                  action(
                    'duration.create-save',
                    context.l10n.create,
                    Icons.check,
                    _name.text.trim().isEmpty ? null : _submitCreation,
                  ),
                if (box.maxWidth >= 52)
                  action(
                    'duration.create-cancel',
                    context.l10n.cancel,
                    Icons.close,
                    _cancelCreation,
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );

  String? _movingTaskId;
  (DateTime, DateTime)? _moveSource;
  double? _moveOrigin;
  bool get _canMove =>
      widget.dayCount > 1 && !_saving && !_naming && !_creatingSaving;

  void _updateMove(Task task, double pointerX) {
    final source = _moveSource, origin = _moveOrigin;
    if (_movingTaskId != task.id || source == null || origin == null) return;
    final days = ((pointerX - origin) / widget.columnWidth).round();
    setState(
      () => _drafts[task.id] = (
        _shiftDate(source.$1, days),
        _shiftDate(source.$2, days),
      ),
    );
  }

  DateTime _shiftDate(DateTime source, int days) {
    final date = DateUtils.addDaysToDate(source, days);
    return source.copyWith(year: date.year, month: date.month, day: date.day);
  }

  void _cancelMove(Task task) {
    if (_movingTaskId != task.id) return;
    setState(() {
      _drafts.remove(task.id);
      _movingTaskId = null;
      _moveSource = null;
      _moveOrigin = null;
    });
  }

  void _finishMove(Task task) {
    final source = _moveSource, range = _drafts[task.id];
    setState(() {
      _movingTaskId = null;
      _moveSource = null;
      _moveOrigin = null;
    });
    if (source == null || range == null || source == range) {
      setState(() => _drafts.remove(task.id));
      return;
    }
    _save(task);
  }

  Widget _movableTitle(Task task) => MouseRegion(
    cursor: _movingTaskId == task.id
        ? SystemMouseCursors.grabbing
        : widget.dayCount == 1
        ? SystemMouseCursors.click
        : SystemMouseCursors.grab,
    child: Listener(
      onPointerCancel: (_) => _cancelMove(task),
      child: GestureDetector(
        key: ValueKey(('duration.move', task.id)),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragDown: _canMove
            ? (details) => _moveOrigin = details.globalPosition.dx
            : null,
        onHorizontalDragStart: _canMove
            ? (details) {
                _movingTaskId = task.id;
                _moveSource = _rangeFor(task);
                _updateMove(task, details.globalPosition.dx);
              }
            : null,
        onHorizontalDragUpdate: _canMove
            ? (details) => _updateMove(task, details.globalPosition.dx)
            : null,
        onHorizontalDragEnd: _canMove ? (_) => _finishMove(task) : null,
        onHorizontalDragCancel: () => _cancelMove(task),
        child: InkWell(
          onTap: () => widget.onOpen(task),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              task.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: context.colors.onSurface),
            ),
          ),
        ),
      ),
    ),
  );

  double _delta = 0;
  (DateTime, DateTime)? _resizeSource;
  bool _saving = false;
  Future<void> _save(Task task) async {
    final range = _drafts[task.id];
    if (range == null) return;
    setState(() {
      _saving = true;
      _savedRanges[task.id] = range;
      _drafts.remove(task.id);
    });
    try {
      await widget.onChanged(task, range.$1, range.$2);
    } catch (_) {
      if (mounted) {
        setState(() {
          if (_savedRanges[task.id] == range) _savedRanges.remove(task.id);
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskSaveError)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = DateUtils.dateOnly(widget.firstDay);
    final layout = layoutDurationTasks(
      tasks: widget.tasks,
      firstDay: first,
      dayCount: widget.dayCount,
      rangeFor: _rangeFor,
    );
    Widget handle(Task task, bool start, {required bool hidden}) =>
        AbsorbPointer(
          absorbing: hidden,
          child: MouseRegion(
            cursor: hidden
                ? SystemMouseCursors.basic
                : SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              key: ValueKey(('duration.resize', task.id, start)),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _saving
                  ? null
                  : (_) {
                      _delta = 0;
                      _resizeSource = _rangeFor(task);
                    },
              onHorizontalDragUpdate: _saving
                  ? null
                  : (event) {
                      _delta += event.delta.dx;
                      final days = (_delta / widget.columnWidth).round();
                      final source = _resizeSource;
                      if (source == null) return;
                      final original = start ? source.$1 : source.$2;
                      final date = DateUtils.addDaysToDate(original, days);
                      final moved = original.copyWith(
                        year: date.year,
                        month: date.month,
                        day: date.day,
                      );
                      final current = _rangeFor(task);
                      if (start
                          ? moved.isAfter(current.$2)
                          : moved.isBefore(current.$1)) {
                        return;
                      }
                      setState(
                        () => _drafts[task.id] = start
                            ? (moved, current.$2)
                            : (current.$1, moved),
                      );
                    },
              onHorizontalDragCancel: () =>
                  setState(() => _drafts.remove(task.id)),
              onHorizontalDragEnd: _saving ? null : (_) => _save(task),
              child: SizedBox(
                width: 18,
                child: Opacity(
                  opacity: hidden ? 0 : 1,
                  child: Center(
                    child: Icon(
                      Icons.drag_handle,
                      size: 14,
                      color: context.colors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    final labelHeight = widget.showDayLabels ? 22.0 : 0.0;
    final rowTop = labelHeight + 4 + layout.rowCount * 36.0;
    return SizedBox(
      key: const ValueKey('tasks.duration-strip'),
      width: widget.columnWidth * widget.dayCount,
      height:
          labelHeight +
          math.max(
            44.0,
            layout.rowCount * 36.0 + 8 + (widget.onCreate != null ? 36 : 0),
          ),
      child: Stack(
        children: [
          if (widget.onCreate != null) _creationSurface(),
          if (widget.showDayLabels)
            for (var i = 0; i < widget.dayCount; i++)
              Positioned(
                left: i * widget.columnWidth,
                top: 0,
                width: widget.columnWidth,
                height: 20,
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      context
                          .dateFormat('E d')
                          .format(DateUtils.addDaysToDate(first, i)),
                      style: TextStyle(
                        fontSize: 10,
                        color: context.colors.mutedInk(0x99),
                      ),
                    ),
                  ),
                ),
              ),
          if (_creationAnchor != null && _creationEnd != null)
            _creationGhost(rowTop),
          for (var i = 1; i < widget.dayCount; i++)
            Positioned(
              left: i * widget.columnWidth,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 1,
                  color: context.colors.neutralInk.withAlpha(0x1A),
                ),
              ),
            ),
          if (_creationEnd == null)
            Positioned(
              left: widget.viewportOffset + 12,
              top: widget.onCreate != null ? rowTop : labelHeight + 8,
              child: IgnorePointer(
                child: Text(
                  widget.onCreate != null
                      ? context.l10n.taskDurationDragHint
                      : layout.placements.isEmpty
                      ? context.l10n.taskNoDuration
                      : '',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.colors.mutedInk(0x62),
                  ),
                ),
              ),
            ),
          for (final placement in layout.placements)
            Builder(
              key: ValueKey(('duration.bar', placement.task.id)),
              builder: (context) {
                final task = placement.task;
                final start = placement.startDay, end = placement.endDay;
                final viewportRight =
                    widget.viewportOffset +
                    (widget.viewportWidth ??
                        widget.columnWidth * widget.dayCount);
                return Positioned(
                  left: start * widget.columnWidth + 3,
                  top: labelHeight + 4 + placement.row * 36,
                  width: math.max(
                    36,
                    (end - start + 1) * widget.columnWidth - 6,
                  ),
                  height: 30,
                  child: Material(
                    color: _movingTaskId == task.id
                        ? (context.colors.isDark
                              ? const Color(0xFF38594A)
                              : const Color(0xFFDCECE4))
                        : (context.colors.isDark
                              ? const Color(0xFF24382F)
                              : context.colors.surfaceContainerLow),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: BorderSide(
                        color: context.colors.readableAccent(
                          const Color(0xFF8BCAB7),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        handle(
                          task,
                          true,
                          hidden:
                              start * widget.columnWidth <=
                              widget.viewportOffset + .5,
                        ),
                        Expanded(child: _movableTitle(task)),
                        handle(
                          task,
                          false,
                          hidden:
                              (end + 1) * widget.columnWidth >=
                              viewportRight - .5,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
