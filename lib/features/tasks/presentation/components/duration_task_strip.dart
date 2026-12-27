import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/l10n.dart';

/// Continuous date ranges, with independently draggable start and end handles.
class DurationTaskStrip extends StatefulWidget {
  const DurationTaskStrip({
    super.key,
    required this.tasks,
    required this.firstDay,
    required this.dayCount,
    required this.columnWidth,
    required this.onChanged,
    required this.onOpen,
  });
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
  double _delta = 0;
  bool _saving = false;
  int _distance(DateTime a, DateTime b) => DateTime.utc(
    a.year,
    a.month,
    a.day,
  ).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
  Future<void> _save(Task task) async {
    final range = _drafts[task.id];
    if (range == null) return;
    setState(() => _saving = true);
    try {
      await widget.onChanged(task, range.$1, range.$2);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskSaveError)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _drafts.remove(task.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = DateUtils.dateOnly(widget.firstDay);
    final last = DateUtils.addDaysToDate(first, widget.dayCount - 1);
    final visible = widget.tasks
        .where(
          (t) =>
              t.startsAt != null &&
              t.endsAt != null &&
              !DateUtils.dateOnly(t.startsAt!).isAfter(last) &&
              !t.endsAt!.isBefore(first),
        )
        .toList();
    Widget handle(Task task, bool start) => MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        key: ValueKey(('duration.resize', task.id, start)),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _saving
            ? null
            : (_) {
                _delta = 0;
              },
        onHorizontalDragUpdate: _saving
            ? null
            : (event) {
                _delta += event.delta.dx;
                final days = (_delta / widget.columnWidth).round();
                final original = start ? task.startsAt! : task.endsAt!;
                final date = DateUtils.addDaysToDate(original, days);
                final moved = original.copyWith(
                  year: date.year,
                  month: date.month,
                  day: date.day,
                );
                final current =
                    _drafts[task.id] ?? (task.startsAt!, task.endsAt!);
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
        onHorizontalDragCancel: () => setState(() => _drafts.remove(task.id)),
        onHorizontalDragEnd: _saving ? null : (_) => _save(task),
        child: const SizedBox(
          width: 18,
          child: Center(
            child: Icon(Icons.drag_handle, size: 14, color: AppColors.primary),
          ),
        ),
      ),
    );
    return SizedBox(
      key: const ValueKey('tasks.duration-strip'),
      width: widget.columnWidth * widget.dayCount,
      height: math.max(44.0, visible.length * 36.0 + 8),
      child: Stack(
        children: [
          for (var i = 1; i < widget.dayCount; i++)
            Positioned(
              left: i * widget.columnWidth,
              top: 0,
              bottom: 0,
              child: Container(width: 1, color: Colors.white10),
            ),
          if (visible.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  context.l10n.taskNoDuration,
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ),
            ),
          for (final (row, task) in visible.indexed)
            Builder(
              builder: (context) {
                final range =
                    _drafts[task.id] ?? (task.startsAt!, task.endsAt!);
                final start = _distance(
                  range.$1,
                  first,
                ).clamp(0, widget.dayCount - 1);
                final end = _distance(
                  range.$2,
                  first,
                ).clamp(0, widget.dayCount - 1);
                return Positioned(
                  left: start * widget.columnWidth + 3,
                  top: 4 + row * 36,
                  width: math.max(
                    36,
                    (end - start + 1) * widget.columnWidth - 6,
                  ),
                  height: 30,
                  child: Material(
                    color: const Color(0xFF24382F),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: const BorderSide(color: Color(0xFF8BCAB7)),
                    ),
                    child: Row(
                      children: [
                        handle(task, true),
                        Expanded(
                          child: InkWell(
                            onTap: () => widget.onOpen(task),
                            child: Text(
                              task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.onSurface,
                              ),
                            ),
                          ),
                        ),
                        handle(task, false),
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
