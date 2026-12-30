import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulseScreenViewModel;
import 'package:tasks_api/tasks_api.dart';

import 'package:life_os/core/ui/pulse_style.dart';

List<Task> pulseTasksForDay(List<Task> tasks, DateTime day) =>
    tasks
        .where(
          (task) => DateUtils.isSameDay(task.startsAt ?? task.dueDate, day),
        )
        .toList()
      ..sort(
        (a, b) =>
            (a.startsAt ?? a.dueDate!).compareTo(b.startsAt ?? b.dueDate!),
      );

class PulseTodayCard extends StatelessWidget {
  const PulseTodayCard({
    super.key,
    required this.model,
    required this.date,
    this.onOpen,
    this.onToggle,
    this.onCreate,
  });

  final PulseScreenViewModel model;
  final DateTime date;
  final ValueChanged<Task>? onOpen;
  final ValueChanged<Task>? onToggle;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Task>>(
    stream: model.tasksStream,
    initialData: model.tasks,
    builder: (context, snapshot) {
      final tasks = pulseTasksForDay(snapshot.data ?? const [], date);
      final today = DateUtils.isSameDay(date, DateTime.now());
      final header = today
          ? context.l10n.today
          : context.dateFormat('MMMd').format(date);
      return Column(
        children: [
          PulsePanelHeader(
            icon: Icons.event_available_outlined,
            title: header,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: PulseStyle.surfaceFor(
                    context.colors,
                    raised: true,
                    radius: 16,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Text(
                      '${tasks.where((task) => task.isCompleted).length}/${tasks.length}',
                    ),
                  ),
                ),
                if (onCreate != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.addTask,
                    icon: const Icon(Icons.add, size: 20),
                    onPressed: onCreate,
                  ),
              ],
            ),
          ),
          Expanded(
            child: tasks.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.noTasksToday,
                      style: TextStyle(color: context.colors.onSurfaceVariant),
                    ),
                  )
                : StreamBuilder(
                    stream: model.projectsStream,
                    initialData: model.projects,
                    builder: (context, projectsSnapshot) {
                      final projects = {
                        for (final p in projectsSnapshot.data ?? model.projects)
                          p.id: p,
                      };
                      return ListView.builder(
                        primary: false,
                        padding: const EdgeInsets.fromLTRB(8, 0, 10, 10),
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index];
                          final project = projects[task.projectId];
                          return InkWell(
                            onTap: onOpen == null ? null : () => onOpen!(task),
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              children: [
                                Checkbox(
                                  key: ValueKey(('pulse.today.task', task.id)),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  activeColor: context.colors.primaryContainer,
                                  value: task.isCompleted,
                                  onChanged: onToggle == null
                                      ? null
                                      : (_) => onToggle!(task),
                                ),
                                Expanded(
                                  child: Text(
                                    task.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      decoration: task.isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: task.isCompleted
                                          ? context.colors.onSurfaceVariant
                                          : context.colors.onSurface,
                                    ),
                                  ),
                                ),
                                if (project != null)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 96,
                                    ),
                                    child: _ProjectBadge(
                                      project.name,
                                      project.color,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}

class _ProjectBadge extends StatelessWidget {
  const _ProjectBadge(this.label, this.hex);
  final String label;
  final String hex;

  @override
  Widget build(BuildContext context) {
    final rgb = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    final accent = rgb == null
        ? context.colors.primary
        : Color(0xFF000000 | rgb);
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: Color.lerp(accent, context.colors.onSurface, .35),
        ),
      ),
    );
  }
}

class PulseNowCard extends StatelessWidget {
  const PulseNowCard({
    super.key,
    required this.model,
    required this.selectTask,
    this.onOpen,
  });
  final PulseScreenViewModel model;
  final Task? Function(List<Task>) selectTask;
  final ValueChanged<Task>? onOpen;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Task>>(
    stream: model.tasksStream,
    initialData: model.tasks,
    builder: (context, snapshot) {
      final task = selectTask(snapshot.data ?? const []);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PulsePanelHeader(
            icon: Icons.track_changes_rounded,
            title: context.l10n.pulseFocusNow,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: PulseStyle.surfaceFor(
                    context.colors,
                    raised: true,
                    radius: 13,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: task == null || onOpen == null
                        ? null
                        : () => onOpen!(task),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: 36,
                          child: PulseWave(),
                        ),
                        Center(
                          child: SingleChildScrollView(
                            primary: false,
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 19,
                                  backgroundColor: context
                                      .colors
                                      .primaryContainer
                                      .withValues(alpha: .27),
                                  foregroundColor: context.colors.onSurface,
                                  child: Icon(
                                    task == null
                                        ? Icons.adjust
                                        : Icons.play_arrow_rounded,
                                    size: 23,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  task?.title ?? context.l10n.pulseFocusEmpty,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                if (task != null)
                                  _FocusDetails(model: model, task: task),
                              ],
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
        ],
      );
    },
  );
}

class _FocusDetails extends StatelessWidget {
  const _FocusDetails({required this.model, required this.task});
  final PulseScreenViewModel model;
  final Task task;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: model.projectsStream,
    initialData: model.projects,
    builder: (context, snapshot) {
      final project = snapshot.data
          ?.where((project) => project.id == task.projectId)
          .firstOrNull;
      final start = task.startsAt;
      final end = task.endsAt;
      final minutes = start == null || end == null
          ? 0
          : end.difference(start).inMinutes;
      return Text(
        [
          if (project != null) project.name,
          if (minutes > 0) context.l10n.pulseMinutes(minutes),
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12),
      );
    },
  );
}

enum _Range { week, month, year }

class PulsePerformanceCard extends StatefulWidget {
  const PulsePerformanceCard({
    super.key,
    required this.model,
    required this.date,
  });
  final PulseScreenViewModel model;
  final DateTime date;

  @override
  State<PulsePerformanceCard> createState() => _PulsePerformanceCardState();
}

class _PulsePerformanceCardState extends State<PulsePerformanceCard> {
  var _range = _Range.week;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final options = [
      for (final (range, label) in [
        (_Range.week, l10n.pulseWeek),
        (_Range.month, l10n.pulseMonth),
        (_Range.year, l10n.pulseYear),
      ])
        ButtonSegment(
          value: range,
          label: Text(
            label,
            style: PulseStyle.controlText.copyWith(fontSize: 12),
          ),
        ),
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 500 &&
            MediaQuery.textScalerOf(context).scale(14) < 20;
        return Column(
          children: [
            PulsePanelHeader(
              icon: Icons.bar_chart_rounded,
              title: l10n.statistics,
              trailing: wide
                  ? SegmentedButton<_Range>(
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: context.colors.surfaceBright,
                        selectedForegroundColor: context.colors.primary,
                        side: BorderSide(
                          color: context.colors.surfaceContainerHigh,
                        ),
                        textStyle: const TextStyle(fontSize: 12),
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: options,
                      showSelectedIcon: false,
                      selected: {_range},
                      onSelectionChanged: (value) =>
                          setState(() => _range = value.single),
                    )
                  : PopupMenuButton<_Range>(
                      tooltip: l10n.statistics,
                      initialValue: _range,
                      onSelected: (range) => setState(() => _range = range),
                      itemBuilder: (_) => [
                        for (final option in options)
                          PopupMenuItem(
                            value: option.value,
                            child: option.label,
                          ),
                      ],
                      icon: const Icon(Icons.more_horiz),
                    ),
            ),
            Expanded(
              child: StreamBuilder<List<Task>>(
                stream: widget.model.tasksStream,
                initialData: widget.model.tasks,
                builder: (context, snapshot) {
                  final data = _dataset(context, snapshot.data ?? const []);
                  return SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: wide
                        ? Row(
                            spacing: 10,
                            children: [
                              Expanded(flex: 4, child: _metrics(context, data)),
                              Expanded(flex: 5, child: _bars(data)),
                            ],
                          )
                        : Column(
                            spacing: 8,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [_metrics(context, data), _bars(data)],
                          ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  _Dataset _dataset(BuildContext context, List<Task> tasks) {
    final date = DateUtils.dateOnly(widget.date);
    final monthly = _range == _Range.year;
    final span = _range == _Range.week ? 7 : 30;
    final start = monthly
        ? DateTime(date.year, date.month - 11)
        : DateTime(date.year, date.month, date.day - span + 1);
    final step = _range == _Range.week ? 1 : 5;
    final days =
        DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
    final counts = List<int>.filled(monthly ? 12 : span ~/ step, 0);
    for (final task in tasks) {
      if (!task.isCompleted) continue;
      final completed = DateUtils.dateOnly(task.updatedAt.toLocal());
      if (completed.isBefore(start) || completed.isAfter(date)) continue;
      final index = monthly
          ? (completed.year - start.year) * 12 + completed.month - start.month
          : DateTime.utc(completed.year, completed.month, completed.day)
                    .difference(
                      DateTime.utc(start.year, start.month, start.day),
                    )
                    .inDays ~/
                step;
      counts[index]++;
    }
    final formatter = context.dateFormat(
      monthly
          ? 'MMM'
          : step == 1
          ? 'E'
          : 'd',
    );
    final labels = [
      for (var index = 0; index < counts.length; index++)
        formatter.format(
          monthly
              ? DateTime(start.year, start.month + index)
              : DateTime(start.year, start.month, start.day + index * step),
        ),
    ];
    return (labels: labels, counts: counts, days: days);
  }

  Widget _metrics(BuildContext context, _Dataset data) {
    final done = data.counts.fold(0, (total, count) => total + count);
    final decimal = NumberFormat(
      '0.0',
      context.l10n.localeName,
    ).format(done / data.days);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: PulseStyle.surfaceFor(context.colors, radius: 12),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: _Metric(label: context.l10n.pulseTasksDone, value: '$done'),
          ),
          Expanded(
            child: _Metric(
              label: context.l10n.pulseAverageRate,
              value: context.l10n.pulsePerDay(decimal),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bars(_Dataset data) {
    final peak = math.max(1, data.counts.reduce(math.max));
    return Container(
      height: 100,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      decoration: PulseStyle.surfaceFor(context.colors, radius: 12),
      child: Row(
        spacing: 4,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (index, count) in data.counts.indexed)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (count > 0)
                    SizedBox(
                      height: 18,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$count',
                          maxLines: 1,
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  Container(
                    height: math.max(2, 39 * count / peak),
                    decoration: BoxDecoration(
                      color: count == 0
                          ? context.colors.surfaceContainerHigh
                          : context.colors.primary,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 16,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        data.labels[index],
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

typedef _Dataset = ({List<String> labels, List<int> counts, int days});

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12),
      ),
      const SizedBox(height: 4),
      FittedBox(
        alignment: AlignmentDirectional.centerStart,
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          maxLines: 1,
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}
