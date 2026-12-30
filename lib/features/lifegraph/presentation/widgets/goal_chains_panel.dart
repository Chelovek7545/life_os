import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/core/ui/pulse_style.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:rxdart/rxdart.dart';

import 'canvases_panel.dart';
import 'goal_progress.dart';

class GoalChainsPanel extends StatefulWidget {
  const GoalChainsPanel({super.key, required this.model});

  final PulseScreenViewModel model;

  @override
  State<GoalChainsPanel> createState() => _GoalChainsPanelState();
}

class _GoalChainsPanelState extends State<GoalChainsPanel> {
  late Stream<_ChainData> _updates = _watch(widget.model);
  String? _sharedGoalId;

  Future<void> _rename(CanvasGoalChain chain, String title) async {
    var draft = title;
    final next = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.renameGoalChain),
        content: TextFormField(
          initialValue: title,
          onChanged: (value) => draft = value,
          autofocus: true,
          onFieldSubmitted: (value) => Navigator.pop(context, value),
          decoration: InputDecoration(hintText: context.l10n.goalChainName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(context.l10n.automaticGoalChainName),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    if (next == null || !mounted) return;
    try {
      await widget.model.renameGoalChain(chain, next);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.goalChainRenameError)),
        );
      }
    }
  }

  Stream<_ChainData> _watch(PulseScreenViewModel model) => Rx.combineLatest2(
    Rx.combineLatest2(
      model.canvasesStream,
      model.goalsStream,
      _ChainCatalog.new,
    ),
    Rx.combineLatest2(model.projectsStream, model.tasksStream, goalProgress),
    _ChainData.new,
  );

  @override
  void didUpdateWidget(covariant GoalChainsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.model != oldWidget.model) {
      _updates = _watch(widget.model);
      _sharedGoalId = null;
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<_ChainData>(
    stream: _updates,
    builder: (context, snapshot) {
      final model = widget.model;
      final data =
          snapshot.data ??
          _ChainData(
            _ChainCatalog(model.canvases, model.goals),
            goalProgress(model.projects, model.tasks),
          );
      final selected = data.isShared(_sharedGoalId) ? _sharedGoalId : null;
      final l10n = context.l10n;
      final chains = data.chains.where(
        (chain) => selected == null || chain.goalIds.contains(selected),
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            if (selected != null)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.sharedGoal, style: const TextStyle(fontSize: 12)),
                  InputChip(
                    avatar: Icon(
                      Icons.link,
                      size: 16,
                      color: parseHexColor(data.goals[selected]!.color),
                    ),
                    label: Text(data.goals[selected]!.name),
                    onDeleted: () => setState(() => _sharedGoalId = null),
                  ),
                  Text(
                    l10n.goalChainCanvasCount(data.canvasIds[selected]!.length),
                    style: TextStyle(
                      color: context.colors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            if (snapshot.hasError)
              TextButton(
                onPressed: model.retryCanvasCatalog,
                child: Text(l10n.goalChainsReload),
              )
            else if (data.chains.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  l10n.noGoalChains,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.onSurfaceVariant),
                ),
              ),
            for (final chain in chains)
              _ChainCard(
                key: ValueKey((chain.canvas.id, chain.goalIds.join('/'))),
                chain: chain,
                data: data,
                selected: selected,
                onFilter: (id) =>
                    setState(() => _sharedGoalId = selected == id ? null : id),
                onOpen: (id) =>
                    openCanvasBoard(context, model, chain.canvas, focusId: id),
                onRename: (title) => _rename(chain, title),
              ),
          ],
        ),
      );
    },
  );
}

class _ChainCatalog {
  _ChainCatalog(List<CanvasSummary> canvases, List<Goal> goals)
    : goals = {for (final goal in goals) goal.id: goal},
      chains = CanvasGoalChain.collect(
        canvases,
        goals.map((goal) => goal.id).toSet(),
      ) {
    for (final chain in chains) {
      for (final goal in chain.goalIds) {
        (canvasIds[goal] ??= {}).add(chain.canvas.id);
      }
    }
  }

  final Map<String, Goal> goals;
  final List<CanvasGoalChain> chains;
  final canvasIds = <String, Set<String>>{};
}

class _ChainData {
  const _ChainData(this.catalog, this.progress);

  final _ChainCatalog catalog;
  final Map<String, GoalProgress> progress;
  Map<String, Goal> get goals => catalog.goals;
  List<CanvasGoalChain> get chains => catalog.chains;
  Map<String, Set<String>> get canvasIds => catalog.canvasIds;

  bool isShared(String? id) => (canvasIds[id]?.length ?? 0) > 1;
  double fraction(String id) {
    final value = progress[id];
    return value == null || value.total == 0
        ? 0
        : value.completed / value.total;
  }
}

class _ChainCard extends StatelessWidget {
  const _ChainCard({
    super.key,
    required this.chain,
    required this.data,
    required this.selected,
    required this.onFilter,
    required this.onOpen,
    required this.onRename,
  });

  final CanvasGoalChain chain;
  final _ChainData data;
  final String? selected;
  final ValueChanged<String> onFilter;
  final ValueChanged<String?> onOpen;
  final ValueChanged<String> onRename;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ids = chain.goalIds;
    final done = ids.where((id) => data.fraction(id) == 1).length;
    final current = ids.where((id) => data.fraction(id) < 1).firstOrNull;
    final destinations = ids.where(
      (id) => !chain.predecessors.values.any((values) => values.contains(id)),
    );
    final title =
        chain.savedTitle ??
        (destinations.isEmpty
            ? chain.canvas.title
            : destinations.map((id) => data.goals[id]!.name).join(' · '));
    final activeId = selected ?? current;
    final summary = !chain.hasBranches && activeId != null
        ? l10n.goalChainStage(ids.indexOf(activeId) + 1, ids.length)
        : l10n.goalChainCompleted(done, ids.length);
    return DecoratedBox(
      decoration: PulseStyle.surfaceFor(context.colors, radius: 12),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          summary,
          style: TextStyle(color: context.colors.onSurfaceVariant),
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => onOpen(null),
                    icon: const Icon(Icons.dashboard_outlined, size: 16),
                    label: Text(
                      l10n.goalChainSource(chain.canvas.title),
                      textAlign: TextAlign.start,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.renameGoalChain,
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => onRename(title),
              ),
            ],
          ),
          for (final (index, id) in ids.indexed)
            _ChainStep(
              goal: data.goals[id]!,
              fraction: data.fraction(id),
              highlighted: id == activeId,
              shared: data.isShared(id),
              below: !chain.hasBranches && index < ids.length - 1,
              above: !chain.hasBranches && index > 0,
              after: chain.hasBranches
                  ? chain.predecessors[id]!
                        .map((p) => data.goals[p]!.name)
                        .join(', ')
                  : '',
              onOpen: () => onOpen(id),
              onFilter: () => onFilter(id),
            ),
        ],
      ),
    );
  }
}

class _ChainStep extends StatelessWidget {
  const _ChainStep({
    required this.goal,
    required this.fraction,
    required this.highlighted,
    required this.shared,
    required this.above,
    required this.below,
    required this.after,
    required this.onOpen,
    required this.onFilter,
  });

  final Goal goal;
  final double fraction;
  final bool highlighted, shared, above, below;
  final String after;
  final VoidCallback onOpen, onFilter;

  @override
  Widget build(BuildContext context) {
    final done = fraction == 1;
    final color = parseHexColor(goal.color);
    return Material(
      color: highlighted ? color.withValues(alpha: .13) : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: Stack(
        children: [
          if (above || below)
            PositionedDirectional(
              start: 17,
              top: above ? 0 : 20,
              bottom: below ? 0 : null,
              height: below ? null : 20,
              child: Container(
                width: 1.5,
                color: context.colors.surfaceContainerHigh,
              ),
            ),
          InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? color : context.colors.surface,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: done
                        ? Icon(
                            Icons.check,
                            size: 14,
                            color: context.colors.surface,
                          )
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 5,
                      children: [
                        Text(
                          goal.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (after.isNotEmpty)
                          Text(
                            context.l10n.goalChainAfter(after),
                            style: TextStyle(
                              color: context.colors.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        if (highlighted || fraction > 0 && !done)
                          LinearProgressIndicator(
                            value: fraction,
                            color: color,
                            backgroundColor:
                                context.colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(4),
                            minHeight: 4,
                          ),
                      ],
                    ),
                  ),
                  if (shared)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 28,
                        height: 24,
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: context.l10n.showSharedGoalChains,
                      onPressed: onFilter,
                      icon: Icon(Icons.link, size: 19, color: color),
                    ),
                  if (highlighted || fraction > 0)
                    Text(
                      '${(fraction * 100).round()}%',
                      style: TextStyle(
                        color: context.colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
