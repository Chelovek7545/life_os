import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:tasks_api/tasks_api.dart';

/// Keeps data and expansion shared by a card and its drag feedback.
class TaskWorkLogsBuilder extends StatefulWidget {
  const TaskWorkLogsBuilder({
    super.key,
    required this.taskId,
    required this.repository,
    required this.builder,
    this.compact = false,
  });
  final String taskId;
  final WorkLogsApi? repository;
  final Widget Function(Widget? footer) builder;
  final bool compact;
  @override
  State<TaskWorkLogsBuilder> createState() => _TaskWorkLogsBuilderState();
}

class _TaskWorkLogsBuilderState extends State<TaskWorkLogsBuilder> {
  late Stream<List<WorkLog>>? _logs = widget.repository?.watchWorkLogsForTask(
    widget.taskId,
  );
  bool _expanded = false;
  int _shown = 5;
  @override
  void didUpdateWidget(TaskWorkLogsBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId ||
        oldWidget.repository != widget.repository) {
      _logs = widget.repository?.watchWorkLogsForTask(widget.taskId);
      _expanded = false;
      _shown = 5;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_logs == null) return widget.builder(null);
    return StreamBuilder<List<WorkLog>>(
      key: ValueKey((widget.repository, widget.taskId)),
      stream: _logs,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return widget.builder(
            Text(
              context.l10n.workLogsLoadFailed,
              style: const TextStyle(fontSize: 11),
            ),
          );
        }
        final logs = [...?snapshot.data]
          ..sort(
            (a, b) => (b.startedAt ?? b.date).compareTo(a.startedAt ?? a.date),
          );
        return widget.builder(
          logs.isEmpty
              ? null
              : _WorkLogPanel(
                  logs: logs,
                  dense: widget.compact,
                  expanded: _expanded,
                  shown: _shown,
                  onToggle: () => setState(() => _expanded = !_expanded),
                  onMore: () => setState(() => _shown += 5),
                ),
        );
      },
    );
  }
}

String workLogDurationLabel(BuildContext context, Duration duration) {
  final l10n = context.l10n;
  final minutes = duration.inMinutes;
  if (minutes < 1) return l10n.workLogUnderMinute;
  final parts = [
    if (minutes >= 60) l10n.graphDurationHours(minutes ~/ 60),
    if (minutes % 60 != 0) l10n.graphDurationMinutes(minutes % 60),
  ];
  return parts.join(' ');
}

Duration workLogTimeOnDay(WorkLog log, DateTime day) {
  if (log.duration == null) return Duration.zero;
  final from = DateTime(day.year, day.month, day.day);
  final until = DateTime(day.year, day.month, day.day + 1);
  final start = log.startedAt!.isAfter(from) ? log.startedAt! : from;
  final end = log.endedAt!.isBefore(until) ? log.endedAt! : until;
  return end.isAfter(start) ? end.difference(start) : Duration.zero;
}

class _WorkLogPanel extends StatelessWidget {
  const _WorkLogPanel({
    required this.logs,
    required this.dense,
    required this.expanded,
    required this.shown,
    required this.onToggle,
    required this.onMore,
  });
  final List<WorkLog> logs;
  final bool dense;
  final bool expanded;
  final int shown;
  final VoidCallback onToggle;
  final VoidCallback onMore;

  String _clock(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(date.toLocal()),
        alwaysUse24HourFormat:
            context.l10n.localeName == 'ru' ||
            MediaQuery.alwaysUse24HourFormatOf(context),
      );
  String _day(BuildContext context, DateTime value, DateTime now) {
    final day = DateUtils.dateOnly(value.toLocal());
    if (day == DateUtils.dateOnly(now)) return context.l10n.today;
    if (day == DateTime(now.year, now.month, now.day - 1)) {
      return context.l10n.yesterday;
    }
    return MaterialLocalizations.of(context).formatCompactDate(day);
  }

  Widget _entry(
    BuildContext context,
    WorkLog log,
    DateTime now,
    bool wide,
    bool compact,
  ) {
    final today = DateUtils.isSameDay(
      (log.startedAt ?? log.date).toLocal(),
      now,
    );
    final interval = log.startedAt != null && log.endedAt != null
        ? '${_clock(context, log.startedAt!)} – ${_clock(context, log.endedAt!)}'
        : null;
    final date = Text(
      _day(context, log.startedAt ?? log.date, now),
      style: const TextStyle(fontSize: 12),
      maxLines: 1,
    );
    final time = interval == null
        ? const SizedBox.shrink()
        : Text(
            interval,
            style: TextStyle(
              fontSize: 11,
              color: context.colors.onSurfaceVariant,
            ),
            maxLines: 1,
          );
    final title = Container(
      key: ValueKey(('worklog.title', log.id)),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: context.colors.surfaceGlass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.borderGlass),
      ),
      child: Text(
        log.description.isEmpty
            ? context.l10n.workLogNoDescription
            : log.description,
        style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final duration = Text(
      log.duration == null ? '—' : workLogDurationLabel(context, log.duration!),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      maxLines: 1,
    );
    if (dense) {
      return Padding(
        key: ValueKey(('worklog.row', log.id)),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: date),
                if (log.duration != null) Flexible(child: duration),
              ],
            ),
            if (interval != null) time,
            const SizedBox(height: 3),
            title,
          ],
        ),
      );
    }
    return SizedBox(
      key: ValueKey(('worklog.row', log.id)),
      height: wide
          ? 56
          : compact
          ? 66
          : 56,
      child: Row(
        children: [
          SizedBox(
            width: 12,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: Container(width: 1, color: context.colors.borderGlass),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: today
                        ? context.colors.primary
                        : context.colors.onSurfaceVariant.withValues(alpha: .4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            key: ValueKey(('worklog.date', log.id)),
            width: wide ? 84 : 72,
            child: wide
                ? date
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      date,
                      if (interval != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: FittedBox(fit: BoxFit.scaleDown, child: time),
                        ),
                      if (compact && log.duration != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: duration,
                          ),
                        ),
                    ],
                  ),
          ),
          if (wide && log.duration != null) ...[
            const SizedBox(width: 10),
            SizedBox(width: 76, child: duration),
          ],
          if (wide && interval != null) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: time,
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(child: title),
          if (!wide && !compact && log.duration != null) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 65,
              child: FittedBox(fit: BoxFit.scaleDown, child: duration),
            ),
          ],
        ],
      ),
    );
  }

  Widget _compactSummary(BuildContext context, bool timed, Duration total) =>
      Semantics(
        label: timed ? context.l10n.workLogs : null,
        child: Row(
          children: [
            Icon(Icons.access_time, size: 13, color: context.colors.primary),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                timed
                    ? workLogDurationLabel(context, total)
                    : context.l10n.workLogCount(logs.length),
                style: TextStyle(fontSize: 11, color: context.colors.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 17,
              color: context.colors.onSurfaceVariant,
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final total = logs.fold(
      Duration.zero,
      (sum, log) => sum + (log.duration ?? Duration.zero),
    );
    late final today = logs.fold(
      Duration.zero,
      (sum, log) => sum + workLogTimeOnDay(log, now),
    );
    final timed = logs.any((log) => log.duration != null);
    late final activity = [
      for (var i = 6; i >= 0; i--)
        logs
            .fold(
              Duration.zero,
              (sum, log) =>
                  sum +
                  workLogTimeOnDay(
                    log,
                    DateTime(now.year, now.month, now.day - i),
                  ),
            )
            .inSeconds,
    ];
    late final maxSeconds = math.max(1, activity.reduce(math.max));
    Widget bars() => SizedBox(
      height: 23,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final seconds in activity)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Container(
                width: 5,
                height: 4 + 19 * seconds / maxSeconds,
                decoration: BoxDecoration(
                  color: seconds > 0
                      ? context.colors.primaryContainer
                      : context.colors.onSurfaceVariant.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
    Widget badge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: context.colors.primary.withValues(alpha: .17),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.access_time, color: context.colors.primary, size: 17),
          const SizedBox(width: 6),
          Text(context.l10n.workLogs, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
    Widget totalLabel() => Text(
      timed ? workLogDurationLabel(context, total) : context.l10n.workLogNoTime,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
    Widget todayLabel() => Text(
      context.l10n.workLogToday(
        today == Duration.zero
            ? context.l10n.graphDurationMinutes(0)
            : workLogDurationLabel(context, today),
      ),
      style: TextStyle(fontSize: 11, color: context.colors.onSurfaceVariant),
    );
    Widget narrowActivity() => Row(
      children: [
        bars(),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: todayLabel(),
          ),
        ),
      ],
    );
    return Container(
      key: const ValueKey('task.worklogs'),
      margin: dense
          ? const EdgeInsets.only(top: 7)
          : const EdgeInsets.fromLTRB(40, 8, 4, 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 460;
          final tight = constraints.maxWidth < 260;
          final compact = constraints.maxWidth < 360;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: const ValueKey('task.worklogs.toggle'),
                borderRadius: BorderRadius.circular(AppRadius.full),
                onTap: onToggle,
                child: Container(
                  padding: dense
                      ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3)
                      : const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    color: context.colors.neutralInk.withValues(alpha: .05),
                    border: Border.all(color: context.colors.borderGlass),
                  ),
                  child: dense
                      ? _compactSummary(context, timed, total)
                      : Column(
                          children: [
                            Row(
                              children: [
                                if (tight)
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: badge(),
                                    ),
                                  )
                                else
                                  badge(),
                                if (!tight) ...[
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: totalLabel(),
                                    ),
                                  ),
                                ],
                                if (wide && timed) ...[
                                  const SizedBox(width: 12),
                                  bars(),
                                  const SizedBox(width: 16),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: todayLabel(),
                                    ),
                                  ),
                                ],
                                Icon(
                                  expanded
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 21,
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                            if (tight)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: totalLabel(),
                                  ),
                                ),
                              ),
                            if (!wide && timed)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: narrowActivity(),
                              ),
                          ],
                        ),
                ),
              ),
              if (expanded)
                Padding(
                  padding: dense
                      ? const EdgeInsets.fromLTRB(4, 4, 4, 0)
                      : const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (dense && timed) narrowActivity(),
                      for (final log in logs.take(shown))
                        _entry(context, log, now, wide, compact),
                      if (logs.length > shown)
                        TextButton(
                          onPressed: onMore,
                          child: Text(
                            context.l10n.workLogShowMore(logs.length - shown),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
