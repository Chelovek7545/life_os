import 'package:tasks_api/tasks_api.dart';

Task moveTaskScheduleToDay(Task task, DateTime sourceDay, DateTime targetDay) {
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
