import 'dart:async';

import 'package:plugin_ui/plugin_ui.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulsePanelSlots, PulseScreenViewModel;
import 'package:graph_api/graph_api.dart';
import 'package:life_os/features/tasks/presentation/task_status_visuals.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_button_styles.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/layout/split_view.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:goals_api/goals_api.dart' show Goal;
import 'widgets/annual_focus_panel.dart';
import 'widgets/canvases_panel.dart';
import 'widgets/confirm_graph_deletion.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/create_sphere_dialog.dart';
import 'package:spheres_api/spheres_api.dart' show Sphere;
import 'package:tasks_api/tasks_api.dart' show Task, TaskStatus;

/// Задача идёт прямо сейчас: не выполнена и её окно `startsAt..endsAt`
/// содержит текущий момент.
bool _isTaskActiveNow(Task t) {
  final now = DateTime.now();
  return t.status != TaskStatus.done &&
      t.startsAt != null &&
      t.endsAt != null &&
      !t.startsAt!.isAfter(now) &&
      !t.endsAt!.isBefore(now);
}

/// Активная задача «сейчас»: приоритет у in-progress, затем по времени начала.
Task? _activeTaskOf(List<Task> tasks) {
  final candidates = tasks.where(_isTaskActiveNow).toList()
    ..sort((a, b) {
      final aProgress = a.status == TaskStatus.inProgress ? 0 : 1;
      final bProgress = b.status == TaskStatus.inProgress ? 0 : 1;
      if (aProgress != bProgress) return aProgress.compareTo(bProgress);
      return a.startsAt!.compareTo(b.startsAt!);
    });
  return candidates.isEmpty ? null : candidates.first;
}

/// Панели Pulse и список сфер.
class PulseScreen extends StatefulWidget {
  final PulseScreenViewModel viewModel;
  final PluginUiRegistry registry;
  final ValueChanged<Task>? onOpenTask;
  final ValueChanged<Task>? onCompleteTask;

  const PulseScreen({
    super.key,
    required this.viewModel,
    required this.registry,
    this.onOpenTask,
    this.onCompleteTask,
  });

  @override
  State<PulseScreen> createState() => _PulseScreenState();
}

class _PulseScreenState extends State<PulseScreen> {
  int _currentYear = DateTime.now().year;
  int? _previewYear;
  Timer? _yearCheck;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _checkFocusYear);
    _checkFocusYear();
  }

  void _checkFocusYear() {
    final now = DateTime.now();
    if (now.year != _currentYear) {
      setState(() {
        _currentYear = now.year;
        _previewYear = null;
      });
    }
    _yearCheck?.cancel();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _yearCheck = Timer(midnight.difference(now), _checkFocusYear);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _yearCheck?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.registry, builder: _buildScreen);

  Widget _buildScreen(BuildContext context, Widget? child) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final hasToolbar =
        isLandscape ||
        widget.registry.panelsFor(PulsePanelSlots.toolbar).isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.surfaceDim,
      appBar: hasToolbar
          ? AppBar(
              centerTitle: true,
              title: Text('PULSE', style: AppTypography.headlineLgMobile),
              forceMaterialTransparency: true,
              backgroundColor: Colors.transparent,
              elevation: 0,
              actions: [
                PluginPanelSlot(
                  registry: widget.registry,
                  slot: PulsePanelSlots.toolbar,
                  layout: (_, panels) =>
                      Row(mainAxisSize: MainAxisSize.min, children: panels),
                ),
              ],
            )
          : null,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isSplit = constraints.maxWidth >= 906;
          final annualFocus = AnnualFocusPanel(
            viewModel: widget.viewModel,
            currentYear: _currentYear,
            year: _previewYear ?? _currentYear,
            horizontal: isSplit,
            onYearChanged: (year) => setState(() => _previewYear = year),
          );

          final spheresPanel = SingleChildScrollView(
            child: SpheresPanel(
              viewModel: widget.viewModel,
              onCreate: () => _showCreateSphereDialog(context),
              onOpenSphere: (sphere) => showRelatedCanvases(
                context,
                widget.viewModel,
                sourceId: sphere.id,
                title: sphere.name,
              ),
            ),
          );

          final Widget body;
          if (isSplit) {
            final centerColumn = PluginPanelSlot(
              registry: widget.registry,
              slot: PulsePanelSlots.center,
              expand: true,
              layout: (context, panels) => Column(
                children: [
                  Expanded(
                    child: StatsPanel(
                      viewModel: widget.viewModel,
                      onOpenTask: widget.onOpenTask,
                      onCompleteTask: widget.onCompleteTask,
                    ),
                  ),
                  for (final panel in panels)
                    Expanded(key: panel.key, child: panel),
                ],
              ),
            );
            final splitView = SplitView(
              key: ValueKey(isLandscape),
              minSizes: const [282, 300, 300],
              axis: Axis.horizontal,
              dividerThickness: 2,
              dividerBuilder: (context, dividerIndex, axis) {
                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.borderGlass,
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              },
              initialWeights: const [.25, .5, .25],
              children: [
                CanvasesPanel(model: widget.viewModel),
                centerColumn,
                spheresPanel,
              ],
            );
            body = Column(
              children: [
                annualFocus,
                Expanded(child: splitView),
              ],
            );
          } else {
            body = PluginPanelSlot(
              registry: widget.registry,
              slot: PulsePanelSlots.center,
              layout: (context, panels) => ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  annualFocus,
                  StatsPanel(
                    viewModel: widget.viewModel,
                    expand: false,
                    onOpenTask: widget.onOpenTask,
                    onCompleteTask: widget.onCompleteTask,
                  ),
                  for (final panel in panels) ...[
                    const SizedBox(height: 12),
                    panel,
                  ],
                  const SizedBox(height: 12),
                  CanvasesPanel(model: widget.viewModel, embedded: true),
                  const SizedBox(height: 12),
                  SpheresPanel(
                    viewModel: widget.viewModel,
                    expand: false,
                    onCreate: () => _showCreateSphereDialog(context),
                    onOpenSphere: (sphere) => showRelatedCanvases(
                      context,
                      widget.viewModel,
                      sourceId: sphere.id,
                      title: sphere.name,
                    ),
                  ),
                ],
              ),
            );
          }
          return Stack(
            children: [
              body,
              Positioned.fill(
                child: PluginPanelSlot(
                  registry: widget.registry,
                  slot: PulsePanelSlots.overlay,
                  layout: (context, panels) => Stack(children: panels),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateSphereDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => CreateSphereDialog(viewModel: widget.viewModel),
    );
  }
}

/// Строка списка целей: цвет-индикатор, название, имя сферы.
class _GoalTile extends StatelessWidget {
  final Goal goal;
  final String sphereName;

  const _GoalTile({required this.goal, required this.sphereName});

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(goal.color);

    return GlassPanel(
      borderColor: color.withAlpha(20),
      hasBlur: false,
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),

      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goal.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sphereName.isEmpty ? context.l10n.noSphere : sphereName,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11.5,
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

/// Панель списка сфер с кнопкой создания.
class SpheresPanel extends StatelessWidget {
  final PulseScreenViewModel viewModel;
  final VoidCallback onCreate;
  final ValueChanged<Sphere> onOpenSphere;
  final bool expand;

  const SpheresPanel({
    super.key,
    required this.viewModel,
    required this.onCreate,
    required this.onOpenSphere,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final list = StreamBuilder<List<Sphere>>(
      stream: viewModel.spheresStream,
      initialData: viewModel.spheres,
      builder: (context, snapshot) {
        final spheres = snapshot.data ?? const <Sphere>[];
        if (spheres.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: _EmptyState(onCreate: onCreate),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < spheres.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _SphereTile(
                  key: ValueKey(spheres[i].id),
                  sphere: spheres[i],
                  viewModel: viewModel,
                  onTap: () => onOpenSphere(spheres[i]),
                ),
              ],
            ],
          ),
        );
      },
    );

    final goalsSection = _GoalsSection(viewModel: viewModel, expand: expand);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const Spacer(),
            Text(context.l10n.spheres, style: AppTypography.headlineLg),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              style: AppButtonStyles.menuButtonStyle(),
              icon: const Icon(Icons.add, color: Colors.white),
              tooltip: context.l10n.newSphere,
              onPressed: onCreate,
            ),
            const SizedBox(width: AppMargins.md),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final flexible = expand && constraints.maxHeight.isFinite;
            return flexible
                ? Expanded(child: SingleChildScrollView(child: list))
                : SingleChildScrollView(child: list);
          },
        ),
        goalsSection,
      ],
    );
  }
}

/// Блок целей внутри панели сфер: заголовок + список целей (display-only).
class _GoalsSection extends StatelessWidget {
  final PulseScreenViewModel viewModel;
  final bool expand;

  const _GoalsSection({required this.viewModel, this.expand = true});

  @override
  Widget build(BuildContext context) {
    final list = StreamBuilder<List<Sphere>>(
      stream: viewModel.spheresStream,
      initialData: viewModel.spheres,
      builder: (context, sphereSnapshot) {
        final spheres = sphereSnapshot.data ?? const <Sphere>[];
        final sphereNameOf = <String, String>{
          for (final s in spheres) s.id: s.name,
        };
        return StreamBuilder<List<Goal>>(
          stream: viewModel.goalsStream,
          initialData: viewModel.goals,
          builder: (context, goalSnapshot) {
            final goals = goalSnapshot.data ?? const <Goal>[];
            if (goals.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    context.l10n.noGoals,
                    style: TextStyle(color: Colors.white38),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < goals.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _GoalTile(
                      goal: goals[i],
                      sphereName: sphereNameOf[goals[i].sphereId] ?? '',
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const Spacer(),
            Text(context.l10n.goals, style: AppTypography.headlineLg),
            const Spacer(),
            const SizedBox(width: AppMargins.md),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final flexible = expand && constraints.maxHeight.isFinite;
            return flexible
                ? Expanded(child: SingleChildScrollView(child: list))
                : SingleChildScrollView(child: list);
          },
        ),
      ],
    );
  }
}

/// Центральная панель Pulse: активная задача «сейчас» + статистика
/// выполненных задач за последние 7 дней.
class StatsPanel extends StatelessWidget {
  final PulseScreenViewModel viewModel;
  final bool expand;
  final ValueChanged<Task>? onOpenTask;
  final ValueChanged<Task>? onCompleteTask;

  const StatsPanel({
    super.key,
    required this.viewModel,
    this.expand = true,
    this.onOpenTask,
    this.onCompleteTask,
  });

  @override
  Widget build(BuildContext context) {
    final content = StreamBuilder<List<Task>>(
      stream: viewModel.tasksStream,
      initialData: viewModel.tasks,
      builder: (context, snapshot) {
        final tasks = snapshot.data ?? const <Task>[];
        final activeTask = _activeTaskOf(tasks);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (activeTask != null) ...[
                Text(
                  context.l10n.statsNow,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11.5,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                _ActiveTaskCard(
                  task: activeTask,
                  onTap: onOpenTask,
                  onComplete: onCompleteTask,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                context.l10n.today,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 11.5,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              _TodayTimeline(
                tasks: tasks,
                onTap: onOpenTask,
                onComplete: onCompleteTask,
              ),
              const SizedBox(height: 16),
              _WeekBars(tasks: tasks),
            ],
          ),
        );
      },
    );

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const Spacer(),
            Text(context.l10n.statistics, style: AppTypography.headlineLg),
            const Spacer(),
            const SizedBox(width: AppMargins.md),
          ],
        ),
        const SizedBox(height: 6),
        if (expand)
          Expanded(child: SingleChildScrollView(child: content))
        else
          Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: GlassPanel(
              hasBlur: false,
              padding: EdgeInsets.all(AppSpacing.md),
              child: content,
            ),
          ),
      ],
    );
  }
}

/// Карточка активной задачи (окно времени `startsAt..endsAt` содержит сейчас).
class _ActiveTaskCard extends StatelessWidget {
  final Task task;
  final ValueChanged<Task>? onTap;
  final ValueChanged<Task>? onComplete;

  const _ActiveTaskCard({required this.task, this.onTap, this.onComplete});

  @override
  Widget build(BuildContext context) {
    final status = task.status;
    final start = TimeOfDay.fromDateTime(task.startsAt!).format(context);
    final end = TimeOfDay.fromDateTime(task.endsAt!).format(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap == null ? null : () => onTap!(task),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: status.color.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (onComplete != null)
                    CheckDot(
                      isCompleted: status == TaskStatus.done,
                      onCheckChanged: () => onComplete!(task),
                      isSelected: false,
                      isOverdue: false,
                    ),
                  SizedBox(width: AppMargins.md),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: status.color,
                      boxShadow: [
                        BoxShadow(
                          color: status.color.withValues(alpha: 0.5),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    '$start – $end',
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: status.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status.localizedTitle(context),
                      style: TextStyle(color: status.color, fontSize: 10.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Вертикальная лента задач на сегодня: время, точка на линии, название.
/// Активная задача выделена цветом, выполненная зачёркнута.
class _TodayTimeline extends StatelessWidget {
  final List<Task> tasks;
  final ValueChanged<Task>? onTap;
  final ValueChanged<Task>? onComplete;

  const _TodayTimeline({required this.tasks, this.onTap, this.onComplete});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayTasks =
        tasks
            .where(
              (t) =>
                  t.startsAt != null &&
                  t.startsAt!.year == today.year &&
                  t.startsAt!.month == today.month &&
                  t.startsAt!.day == today.day &&
                  !t.startsAt!.isDateOnly,
            )
            .toList()
          ..sort((a, b) => a.startsAt!.compareTo(b.startsAt!));

    if (todayTasks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          context.l10n.noTasksToday,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < todayTasks.length; i++) ...[
          _TimelineRow(
            task: todayTasks[i],
            isFirst: i == 0,
            isLast: i == todayTasks.length - 1,
            onTap: onTap,
            onComplete: onComplete,
          ),
          if (i < todayTasks.length - 1) const SizedBox(height: 2),
        ],
      ],
    );
  }
}

/// Строка ленты: время | линия+точка | название | галочка.
class _TimelineRow extends StatelessWidget {
  final Task task;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<Task>? onTap;
  final ValueChanged<Task>? onComplete;

  const _TimelineRow({
    required this.task,
    required this.isFirst,
    required this.isLast,
    this.onTap,
    this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final done = task.status == TaskStatus.done;
    final active = !done && _isTaskActiveNow(task);
    final accent = task.status.color;
    final lineColor = AppColors.borderGlass;
    final dotColor = done
        ? accent
        : active
        ? accent
        : AppColors.surfaceContainerHigh;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                TimeOfDay.fromDateTime(task.startsAt!).format(context),
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: active ? accent : AppColors.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 20,
            child: Column(
              children: [
                if (!isFirst) Container(width: 2, height: 10, color: lineColor),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? null : dotColor,
                    border: done ? Border.all(color: dotColor, width: 2) : null,
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: dotColor.withValues(alpha: 0.5),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: lineColor)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap == null ? null : () => onTap!(task),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          decoration: done
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationThickness: 1.5,
                          decorationColor: AppColors.onSurfaceVariant,
                          color: done
                              ? AppColors.onSurfaceVariant
                              : active
                              ? AppColors.onSurface
                              : AppColors.onSurface,
                          fontSize: 14,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (active) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          context.l10n.statsNow,
                          style: TextStyle(color: accent, fontSize: 10),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (onComplete != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: done ? context.l10n.reopenTask : context.l10n.markDone,
              icon: Icon(
                done ? Icons.check_circle : Icons.check_circle_outline,
                color: done ? task.status.color : AppColors.onSurfaceVariant,
                size: 20,
              ),
              onPressed: () => onComplete!(task),
            ),
        ],
      ),
    );
  }
}

/// Столбчатая диаграмма: сколько задач выполнено за каждый из последних 7 дней.
/// Блок включает заголовок с avg-бейджем, сетку, столбцы и градиент-разделитель.
class _WeekBars extends StatefulWidget {
  final List<Task> tasks;

  const _WeekBars({required this.tasks});

  @override
  State<_WeekBars> createState() => _WeekBarsState();
}

class _WeekBarsState extends State<_WeekBars> {
  static const double _chartHeight = 120;
  static const double _maxBarHeight = 64;

  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = List<DateTime>.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day - (6 - i)),
    );
    final counts = <int>[];
    var total = 0;
    var maxCount = 0;
    for (final day in days) {
      final count = widget.tasks.where((t) {
        if (t.status != TaskStatus.done) return false;
        final date = t.startsAt ?? t.updatedAt;
        return date.year == day.year &&
            date.month == day.month &&
            date.day == day.day;
      }).length;
      counts.add(count);
      total += count;
      if (count > maxCount) maxCount = count;
    }
    if (maxCount == 0) maxCount = 1;
    final avg = total / days.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Заголовок: название + avg-бейдж
        Container(
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.surfaceContainerHigh),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  context.l10n.statsWeeklyCompleted.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.l10n.statsDailyAverage(avg),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Диаграмма: сетка + столбцы
        SizedBox(
          height: _chartHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        height: 1,
                        color: AppColors.onSurfaceVariant.withValues(
                          alpha: 0.2,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 7; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _buildDay(
                            i,
                            days[i],
                            counts[i],
                            maxCount,
                            today,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Градиент-разделитель
        // Container(
        //   height: 2,
        //   decoration: BoxDecoration(
        //     gradient: LinearGradient(
        //       colors: [
        //         Colors.transparent,
        //         AppColors.surfaceContainerHigh,
        //         Colors.transparent,
        //       ],
        //     ),
        //   ),
        // ),
      ],
    );
  }

  Widget _buildDay(
    int index,
    DateTime day,
    int count,
    int maxCount,
    DateTime today,
  ) {
    final isToday =
        day.year == today.year &&
        day.month == today.month &&
        day.day == today.day;
    final hovered = _hoveredIndex == index;
    final showLabel = count > 0 || hovered;

    final barHeight = count == 0
        ? 4.0
        : (_maxBarHeight * count / maxCount).clamp(4.0, _maxBarHeight);

    final Color barColor;
    if (count == 0) {
      barColor = AppColors.surfaceContainerHigh;
    } else if (isToday) {
      barColor = AppColors.primary;
    } else if (hovered) {
      barColor = AppColors.onSurfaceVariant;
    } else {
      barColor = AppColors.onSurfaceVariant.withValues(alpha: 0.9);
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredIndex = index),
      onExit: (_) => setState(() => _hoveredIndex = null),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Счётчик над столбиком
          Text(
            '$count',
            style: TextStyle(
              color: (isToday ? AppColors.primary : AppColors.onSurfaceVariant)
                  .withValues(alpha: showLabel ? 1 : 0),
              fontSize: 10,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          // Столбик
          Container(
            height: barHeight,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(count == 0 ? 4 : 6),
              ),
              boxShadow: isToday && count > 0
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.3),
                        blurRadius: 15,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          // Подпись дня
          Text(
            context.dateFormat('E').format(day).toUpperCase(),
            style: TextStyle(
              color: isToday ? AppColors.primary : AppColors.onSurfaceVariant,
              fontSize: 9.5,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          // Точка-индикатор текущего дня (слот одинаковой высоты для всех дней,
          // чтобы сегодняшняя колонка не была сдвинута вверх).
          const SizedBox(height: 4),
          SizedBox(
            height: 4,
            child: isToday
                ? const Center(
                    child: SizedBox(
                      width: 4,
                      height: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Строка списка сфер: цвет-индикатор, название, счётчик нод и дата создания.
class _SphereTile extends StatelessWidget {
  final Sphere sphere;
  final PulseScreenViewModel viewModel;
  final VoidCallback onTap;

  const _SphereTile({
    super.key,
    required this.sphere,
    required this.viewModel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(sphere.color);
    return Material(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.45),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sphere.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      context.l10n.sphereCreated(
                        MaterialLocalizations.of(
                          context,
                        ).formatCompactDate(sphere.createdAt),
                      ),
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _SphereNodeCount(viewModel: viewModel, sphereId: sphere.id),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: context.l10n.sphereActions,
                icon: const Icon(Icons.more_horiz, size: 20),
                onSelected: (_) => confirmGraphDeletion(
                  context,
                  title: context.l10n.deleteSphereTitle(sphere.name),
                  description: context.l10n.deleteSphereDescription,
                  failureMessage: context.l10n.deleteSphereError,
                  delete: () => viewModel.deleteSphere(sphere),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(context.l10n.deleteSphere),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Счётчик нод сферы (без корня-сферы) через live-стрим графа.
class _SphereNodeCount extends StatelessWidget {
  final PulseScreenViewModel viewModel;
  final String sphereId;

  const _SphereNodeCount({required this.viewModel, required this.sphereId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<GraphNodeData>>(
      stream: viewModel.graphBuilder.watchGraph(sphereId),
      builder: (context, snapshot) {
        final content = (snapshot.data?.length ?? 0) - 1;
        final text = context.l10n.sphereNodeCount(content < 0 ? 0 : content);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyState({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.public_rounded, size: 64, color: Colors.white38),
          const SizedBox(height: 16),
          Text(
            context.l10n.noSpheres,
            style: const TextStyle(color: Colors.white70, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.createFirstSphere,
            style: const TextStyle(color: Colors.white38),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(context.l10n.createSphere),
            onPressed: onCreate,
          ),
        ],
      ),
    );
  }
}
