import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';

const taskListMaxWidth = 820.0;

enum TaskSchedule {
  once(Color(0xFFCDBCB4), Icons.check_circle_outline),
  fixed(Color(0xFFFF5C00), Icons.schedule),
  duration(Color(0xFFDCB8FF), Icons.timer_outlined),
  multi(Color(0xFF8BCAB7), Icons.event_available_outlined);

  const TaskSchedule(this.color, this.icon);
  final Color color;
  final IconData icon;
  Color colorFor(BuildContext context) => switch (this) {
    fixed => context.colors.primaryContainer,
    duration => context.colors.secondary,
    _ => context.colors.readableAccent(color),
  };

  String label(BuildContext context) => switch (this) {
    once => context.l10n.taskTypeOnce,
    fixed => context.l10n.taskTypeFixed,
    duration => context.l10n.taskTypeDuration,
    multi => context.l10n.taskTypeMulti,
  };

  static TaskSchedule of(Task task) {
    if (task.selectedDates.isNotEmpty) return multi;
    final start = task.startsAt;
    final end = task.endsAt;
    if (start != null &&
        end != null &&
        end.isAfter(start) &&
        !DateUtils.isSameDay(start, end)) {
      return duration;
    }
    if (start != null && end != null && !start.isDateOnly && !end.isDateOnly) {
      return fixed;
    }
    return once;
  }
}

String? scheduleToken(BuildContext context, Task task, {bool short = false}) {
  final start = task.startsAt;
  final end = task.endsAt;
  final format = context.dateFormat('HH:mm');
  switch (TaskSchedule.of(task)) {
    case TaskSchedule.fixed:
      final times = [
        if (start != null && !start.isDateOnly) format.format(start),
        if (end != null && !end.isDateOnly) format.format(end),
      ];
      return short ? times.first : times.join('–');
    case TaskSchedule.duration:
      return null;
    case TaskSchedule.once:
    case TaskSchedule.multi:
      return null;
  }
}

class TaskScheduleFilters extends StatelessWidget {
  const TaskScheduleFilters({
    super.key,
    required this.items,
    required this.enabled,
    required this.onChanged,
    this.trailing,
  });
  final List<TaskWithProject> items;
  final Set<TaskSchedule> enabled;
  final ValueChanged<TaskSchedule?> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final counts = <TaskSchedule, int>{};
    var done = 0, total = 0, minutes = 0;
    for (final item in items) {
      final task = item.task;
      final kind = TaskSchedule.of(task);
      counts[kind] = (counts[kind] ?? 0) + 1;
      if (!enabled.contains(kind)) continue;
      total++;
      if (task.isCompleted) done++;

      if (kind == TaskSchedule.fixed &&
          task.startsAt?.isDateOnly == false &&
          task.endsAt?.isDateOnly == false &&
          task.duration.inMinutes > 0) {
        minutes += task.duration.inMinutes;
      }
    }
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: taskListMaxWidth),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .8),
                  child: Text(
                    [
                      l10n.taskProgressLabel(done, total),
                      if (minutes > 0 && box.maxWidth > 465)
                        l10n.taskPlanned(l10n.pulseMinutes(minutes)),
                    ].join('   ·   '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    color: context.colors.primaryContainer,
                    backgroundColor: context.colors.neutralInk.withAlpha(0x1F),
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.center,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            primary: false,
            child: Row(
              children: [
                for (final kind in <TaskSchedule?>[
                  null,
                  ...TaskSchedule.values,
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: HeaderGlass(
                      child: Material(
                        shape: StadiumBorder(
                          side: BorderSide(
                            color:
                                (kind == null
                                    ? enabled.length ==
                                          TaskSchedule.values.length
                                    : enabled.contains(kind))
                                ? context.colors.primaryContainer
                                : context.colors.borderGlass,
                          ),
                        ),
                        color:
                            (kind == null
                                ? enabled.length == TaskSchedule.values.length
                                : enabled.contains(kind))
                            ? context.colors.surfaceContainerHigh.withValues(
                                alpha: .76,
                              )
                            : context.colors.surfaceContainer.withValues(
                                alpha: .76,
                              ),
                        child: Semantics(
                          selected: (kind == null
                              ? enabled.length == TaskSchedule.values.length
                              : enabled.contains(kind)),
                          button: true,
                          child: InkWell(
                            key: ValueKey(('tasks.type', kind)),
                            customBorder: const StadiumBorder(),
                            onTap: () => onChanged(kind),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              child: Row(
                                children: [
                                  if (kind != null) ...[
                                    Icon(
                                      Icons.circle,
                                      size: 7,
                                      color: kind.colorFor(context),
                                    ),
                                    const SizedBox(width: 7),
                                  ],
                                  Text(
                                    kind?.label(context) ?? l10n.taskTypeAll,
                                    style: TextStyle(
                                      color:
                                          (kind == null
                                              ? enabled.length ==
                                                    TaskSchedule.values.length
                                              : enabled.contains(kind))
                                          ? context.colors.primary
                                          : context.colors.onSurface,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    '${kind == null ? items.length : counts[kind] ?? 0}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.colors.mutedInk(0x99),
                                      fontFamily: 'JetBrainsMono',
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
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: trailing,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
