import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/core/ui/task_drag.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/ui/task_work_logs.dart';
import 'package:life_os/core/utils/color_format.dart';
import '../task_status_visuals.dart';

class TaskKanbanBoard extends StatelessWidget {
  const TaskKanbanBoard({
    super.key,
    required this.items,
    required this.topPadding,
    required this.onOpen,
    required this.onToggle,
    required this.onMove,
    this.workLogs,
    this.stretchOverscroll = true,
  });
  final List<TaskWithProject> items;
  final double topPadding;
  final ValueChanged<TaskWithProject> onOpen;
  final ValueChanged<Task> onToggle;
  final void Function(Task task, TaskStatus status) onMove;
  final WorkLogsApi? workLogs;
  final bool stretchOverscroll;

  static const _columns = [
    TaskStatus.open,
    TaskStatus.notStarted,
    TaskStatus.inProgress,
    TaskStatus.done,
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: topPadding + AppSpacing.md, bottom: 8),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(260.0, (constraints.maxWidth - 36) / 4);
        return SingleChildScrollView(
          key: const ValueKey('tasks.kanban'),
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final status in _columns) ...[
                if (status != _columns.first) const SizedBox(width: 12),
                SizedBox(
                  width: width,
                  child: DragTarget<TaskDrag>(
                    key: ValueKey(('kanban.column', status)),
                    onWillAcceptWithDetails: (details) =>
                        details.data.task.status != status,
                    onAcceptWithDetails: (details) =>
                        onMove(details.data.task, status),
                    builder: (context, candidates, _) {
                      final tasks = items
                          .where((item) => item.task.status == status)
                          .toList();
                      final columnColor = candidates.isEmpty
                          ? context.colors.surfaceContainerLow
                          : taskDropFill(
                              context,
                              context.colors.surfaceContainerLow,
                            );
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: columnColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: candidates.isEmpty
                                ? context.colors.borderGlass
                                : context.colors.primary,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: _KanbanColumnViewport(
                            status: status,
                            color: columnColor,
                            stretchOverscroll: stretchOverscroll,
                            header: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  key: ValueKey(('kanban.header', status)),
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Icon(
                                        status.icon,
                                        color: status.color,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          status.localizedTitle(context),
                                        ),
                                      ),
                                      Text('${tasks.length}'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ),
                            tasks: SliverPadding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              sliver: SliverList.builder(
                                itemCount: tasks.length,
                                itemBuilder: (context, index) {
                                  final item = tasks[index];
                                  Widget card([Widget? footer]) => TaskCard(
                                    compact: width < 320,
                                    footer: footer,
                                    isSelected: false,
                                    task: item.task,
                                    projectTitle: item.project?.name,
                                    leftBorderColor: item.project == null
                                        ? null
                                        : parseHexColor(item.project!.color),
                                    onTap: () => onOpen(item),
                                    onCheckChanged: () => onToggle(item.task),
                                  );
                                  Widget highlightedCard([Widget? footer]) =>
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.lg,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: context.colors.primary
                                                  .withValues(alpha: .18),
                                              blurRadius: 14,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: DecoratedBox(
                                          position:
                                              DecorationPosition.foreground,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.lg,
                                            ),
                                            border: Border.all(
                                              color: context.colors.primary
                                                  .withValues(alpha: .85),
                                              width: 1.2,
                                            ),
                                          ),
                                          child: card(footer),
                                        ),
                                      );
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: TaskWorkLogsBuilder(
                                      taskId: item.task.id,
                                      repository: workLogs,
                                      builder: (footer) => TaskDraggable(
                                        key: ValueKey((
                                          'kanban.task',
                                          item.task.id,
                                        )),
                                        task: item.task,
                                        feedback: Material(
                                          key: ValueKey((
                                            'kanban.feedback',
                                            item.task.id,
                                          )),
                                          color: Colors.transparent,
                                          child: SizedBox(
                                            width: width - 16,
                                            child: highlightedCard(footer),
                                          ),
                                        ),
                                        child: card(footer),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _KanbanColumnViewport extends StatefulWidget {
  const _KanbanColumnViewport({
    required this.status,
    required this.color,
    required this.header,
    required this.tasks,
    required this.stretchOverscroll,
  });
  final TaskStatus status;
  final Color color;
  final Widget header;
  final Widget tasks;
  final bool stretchOverscroll;
  @override
  State<_KanbanColumnViewport> createState() => _KanbanColumnViewportState();
}

class _KanbanColumnViewportState extends State<_KanbanColumnViewport> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = _KanbanColumnLayout();
    return CustomMultiChildLayout(
      delegate: layout,
      children: [
        LayoutId(
          id: _KanbanColumnPart.tasks,
          child: ScrollConfiguration(
            behavior: AppScrollBehavior(
              fadeColor: widget.color,
              fadeStart: false,
              stretchOverscroll: widget.stretchOverscroll,
            ),
            child: CustomScrollView(
              key: ValueKey(('kanban.list', widget.status)),
              controller: _scroll,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverLayoutBuilder(
                  builder: (_, _) => SliverPadding(
                    padding: EdgeInsets.only(top: layout.headerHeight),
                    sliver: widget.tasks,
                  ),
                ),
              ],
            ),
          ),
        ),
        LayoutId(
          id: _KanbanColumnPart.header,
          child: _KanbanHeaderFade(
            key: ValueKey(('kanban.header-fade', widget.status)),
            controller: _scroll,
            color: widget.color,
            child: widget.header,
          ),
        ),
      ],
    );
  }
}

enum _KanbanColumnPart { tasks, header }

class _KanbanColumnLayout extends MultiChildLayoutDelegate {
  double headerHeight = 0;
  @override
  void performLayout(Size size) {
    // Measure the fixed header before laying out the task viewport's top inset.
    headerHeight = layoutChild(
      _KanbanColumnPart.header,
      BoxConstraints.tightFor(width: size.width),
    ).height;
    layoutChild(_KanbanColumnPart.tasks, BoxConstraints.tight(size));
    positionChild(_KanbanColumnPart.tasks, Offset.zero);
    positionChild(_KanbanColumnPart.header, Offset.zero);
  }

  @override
  bool shouldRelayout(_KanbanColumnLayout oldDelegate) => true;
}

class _KanbanHeaderFade extends StatelessWidget {
  const _KanbanHeaderFade({
    super.key,
    required this.controller,
    required this.color,
    required this.child,
  });

  final ScrollController controller;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: controller,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      color,
                      color.withValues(alpha: .98),
                      color.withValues(alpha: .9),
                      color.withValues(alpha: .72),
                      color.withValues(alpha: .44),
                      color.withValues(alpha: .2),
                      color.withValues(alpha: .04),
                      color.withValues(alpha: 0),
                    ],
                    stops: const [0, .12, .28, .45, .62, .78, .92, 1],
                  ),
                ),
              ),
              builder: (_, gradient) => Opacity(
                opacity:
                    controller.hasClients &&
                        controller.position.hasContentDimensions
                    ? (controller.position.extentBefore / 32).clamp(0, 1)
                    : 0,
                child: gradient,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
