import 'package:tasks_api/tasks_api.dart';

Task moveTaskScheduleToDay(Task task, DateTime sourceDay, DateTime targetDay) {
  if (task.selectedDates.isNotEmpty) {
    final dates =
        task.selectedDates
            .map(
              (date) =>
                  DateTime(date.year, date.month, date.day) ==
                      DateTime(sourceDay.year, sourceDay.month, sourceDay.day)
                  ? DateTime(targetDay.year, targetDay.month, targetDay.day)
                  : date,
            )
            .toSet()
            .toList()
          ..sort();
    return task.copyWith(selectedDates: dates);
  }
  final start = task.startsAt;
  if (start == null) return task;
  final days = DateTime.utc(targetDay.year, targetDay.month, targetDay.day)
      .difference(DateTime.utc(sourceDay.year, sourceDay.month, sourceDay.day))
      .inDays;
  DateTime shift(DateTime date) => date.isUtc
      ? DateTime.utc(
          date.year,
          date.month,
          date.day + days,
          date.hour,
          date.minute,
          date.second,
          date.millisecond,
          date.microsecond,
        )
      : DateTime(
          date.year,
          date.month,
          date.day + days,
          date.hour,
          date.minute,
          date.second,
          date.millisecond,
          date.microsecond,
        );
  return task.copyWith(
    startsAt: Wrapped(shift(start)),
    endsAt: Wrapped(task.endsAt == null ? null : shift(task.endsAt!)),
  );
}
