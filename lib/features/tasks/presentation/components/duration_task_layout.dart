import 'package:tasks_api/tasks_api.dart';

typedef DurationTaskPlacement = ({
  Task task,
  int startDay,
  int endDay,
  int row,
});

class DurationTaskLayout {
  const DurationTaskLayout(this.placements, this.rowCount);

  final List<DurationTaskPlacement> placements;
  final int rowCount;
}

/// Packs inclusive calendar ranges into the first available non-overlapping row.
DurationTaskLayout layoutDurationTasks({
  required Iterable<Task> tasks,
  required DateTime firstDay,
  required int dayCount,
  (DateTime, DateTime) Function(Task)? rangeFor,
}) {
  if (dayCount <= 0) return const DurationTaskLayout([], 0);
  int dayIndex(DateTime date) => DateTime.utc(date.year, date.month, date.day)
      .difference(DateTime.utc(firstDay.year, firstDay.month, firstDay.day))
      .inDays;

  final ranges = <({Task task, int startDay, int endDay})>[];
  for (final task in tasks) {
    final start = task.startsAt, end = task.endsAt;
    if (start == null || end == null || end.isBefore(start)) continue;
    if (dayIndex(start) >= dayCount || dayIndex(end) < 0) continue;
    // Keep an active drag in the tree even when moved beyond the visible dates.
    final range = rangeFor?.call(task) ?? (start, end);
    ranges.add((
      task: task,
      startDay: dayIndex(range.$1).clamp(0, dayCount - 1),
      endDay: dayIndex(range.$2).clamp(0, dayCount - 1),
    ));
  }
  ranges.sort((a, b) {
    final start = a.startDay.compareTo(b.startDay);
    if (start != 0) return start;
    final end = a.endDay.compareTo(b.endDay);
    return end != 0 ? end : a.task.id.compareTo(b.task.id);
  });

  final rowEnds = <int>[];
  final placements = <DurationTaskPlacement>[];
  for (final range in ranges) {
    var row = rowEnds.indexWhere((end) => end < range.startDay);
    if (row == -1) {
      row = rowEnds.length;
      rowEnds.add(range.endDay);
    } else {
      rowEnds[row] = range.endDay;
    }
    placements.add((
      task: range.task,
      startDay: range.startDay,
      endDay: range.endDay,
      row: row,
    ));
  }
  return DurationTaskLayout(placements, rowEnds.length);
}
