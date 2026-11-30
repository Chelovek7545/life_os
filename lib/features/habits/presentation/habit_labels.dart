import 'package:flutter/material.dart';
import 'package:habits_api/habits_api.dart';
import 'package:life_os/l10n/l10n.dart';

String habitTypeLabel(BuildContext context, HabitTypeKind kind) {
  final l10n = context.l10n;
  return switch (kind) {
    HabitTypeKind.morning => l10n.habitMorning,
    HabitTypeKind.lunch => l10n.habitAfternoon,
    HabitTypeKind.evening => l10n.habitEvening,
    HabitTypeKind.time => l10n.habitExactTime,
    HabitTypeKind.anytime => l10n.habitAnytime,
  };
}

String habitScheduleLabel(BuildContext context, HabitSchedule schedule) {
  final l10n = context.l10n;
  final days = schedule.daysOfWeek.toSet();
  final String daysLabel;
  if (days.length == DateTime.daysPerWeek) {
    daysLabel = l10n.habitEveryDay;
  } else if (days.length == 5 && days.containsAll({1, 2, 3, 4, 5})) {
    daysLabel = l10n.habitWeekdays;
  } else if (days.length == 2 && days.containsAll({6, 7})) {
    daysLabel = l10n.habitWeekends;
  } else {
    final weekdays = context.dateFormat('E').dateSymbols.SHORTWEEKDAYS;
    final sorted = days.toList()..sort();
    daysLabel = sorted
        .map((day) => weekdays[day % DateTime.daysPerWeek])
        .join(' · ');
  }
  final duration = schedule.durationWeeks;
  final durationLabel = duration == null
      ? l10n.habitUnlimited
      : l10n.habitWeeks(duration);
  return '$daysLabel · $durationLabel';
}
