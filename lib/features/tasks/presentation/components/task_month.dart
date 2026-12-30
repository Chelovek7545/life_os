import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/month_calendar.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'task_schedule.dart';

class TaskMonth extends StatelessWidget {
  const TaskMonth({
    super.key,
    required this.anchor,
    required this.items,
    required this.onOpen,
    required this.onDaySelected,
  });

  final DateTime anchor;
  final List<TaskWithProject> items;
  final ValueChanged<TaskWithProject> onOpen;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(anchor.year, anchor.month);
    final until = DateTime(anchor.year, anchor.month + 1);
    final byDay = <DateTime, List<TaskWithProject>>{};
    for (final item in items) {
      final start = item.task.startsAt;
      if (item.task.selectedDates.isNotEmpty) {
        for (final date in item.task.selectedDates) {
          final day = DateUtils.dateOnly(date);
          if (!day.isBefore(first) && day.isBefore(until))
            (byDay[day] ??= []).add(item);
        }
        continue;
      }
      if (start == null) continue;
      final end = item.task.endsAt;
      final last = end != null && end.isAfter(start) ? end : start;
      for (
        var day = start.isBefore(first) ? first : DateUtils.dateOnly(start);
        day.isBefore(until) && !day.isAfter(last);
        day = DateUtils.addDaysToDate(day, 1)
      ) {
        (byDay[day] ??= []).add(item);
      }
    }
    const order = [
      TaskSchedule.fixed,
      TaskSchedule.duration,
      TaskSchedule.multi,
      TaskSchedule.once,
    ];
    for (final tasks in byDay.values) {
      tasks.sort((a, b) {
        final type = order
            .indexOf(TaskSchedule.of(a.task))
            .compareTo(order.indexOf(TaskSchedule.of(b.task)));
        if (type != 0) return type;
        final time = (a.task.startsAt ?? a.task.selectedDates.first).compareTo(
          b.task.startsAt ?? b.task.selectedDates.first,
        );
        return time != 0 ? time : a.task.title.compareTo(b.task.title);
      });
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 740;
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        return Container(
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerLowest,
            border: Border.all(color: context.colors.borderGlass),
            borderRadius: BorderRadius.circular(22),
          ),
          padding: EdgeInsets.all(compact ? 6 : 14),
          child: MonthCalendar(
            month: anchor,
            selectedDate: anchor,
            onDaySelected: onDaySelected,
            cellHeight: compact ? 72 : 72 + 82 * scale,
            dayTrailing: compact
                ? null
                : (day) {
                    final tasks = byDay[day];
                    return tasks == null
                        ? null
                        : Text(
                            '${tasks.length}',
                            style: TextStyle(
                              color: context.colors.mutedInk(0x99),
                              fontSize: 11,
                            ),
                          );
                  },
            dayContent: (day) {
              final tasks = byDay[day];
              if (tasks == null) return null;
              if (compact) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final item in tasks.take(3))
                            Padding(
                              padding: const EdgeInsets.all(1.5),
                              child: Icon(
                                Icons.circle,
                                size: 5,
                                color: TaskSchedule.of(
                                  item.task,
                                ).colorFor(context),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        '${tasks.length}',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.colors.mutedInk(0xB3),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in tasks.take(3))
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: _chip(context, day, item),
                      ),
                    ),
                  if (tasks.length > 3)
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.l10n.taskMoreOnDay(tasks.length - 3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (tasks.length < 4) Spacer(flex: 4 - tasks.length),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _chip(BuildContext context, DateTime day, TaskWithProject item) {
    final task = item.task;
    final color = TaskSchedule.of(task).colorFor(context);
    final token = scheduleToken(context, task, short: true);
    return Tooltip(
      message: task.title,
      child: Material(
        color: color.withValues(alpha: .09),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color.withValues(alpha: .22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(('month.task', day, task.id)),
          onTap: () => onOpen(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                if (token == null)
                  Icon(
                    task.selectedDates.isNotEmpty
                        ? TaskSchedule.multi.icon
                        : Icons.circle,
                    size: task.selectedDates.isNotEmpty ? 12 : 6,
                    color: color,
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 46),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        token,
                        style: TextStyle(
                          fontSize: 10,
                          color: Color.lerp(
                            color,
                            context.colors.neutralInk,
                            .28,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: task.isCompleted
                          ? context.colors.mutedInk(0x8A)
                          : context.colors.onSurface,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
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
}
