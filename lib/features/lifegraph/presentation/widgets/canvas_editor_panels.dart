import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_api/graph_api.dart';

import 'canvas_visuals.dart';

Map<String, String> _taskStatuses(BuildContext context) => {
  'open': context.l10n.graphTaskOpen,
  'notStarted': context.l10n.graphTaskNotStarted,
  'inProgress': context.l10n.taskStatusInProgress,
  'done': context.l10n.graphTaskDone,
};

String canvasTaskKind(String kind) => kind == 'subTask' ? 'task' : kind;

class CanvasFilters {
  const CanvasFilters({
    this.kinds = const {},
    this.statuses = const {},
    this.projects = const {},
    this.tags = const {},
  });

  final Set<String> kinds;
  final Set<String> statuses;
  final Set<String> projects;
  final Set<String> tags;

  bool get active =>
      kinds.isNotEmpty ||
      statuses.isNotEmpty ||
      projects.isNotEmpty ||
      tags.isNotEmpty;
  bool includesKind(String kind) =>
      kinds.isEmpty || kinds.contains(canvasTaskKind(kind));

  bool includesCard(GraphNodeData node, String? project) {
    if (!includesKind(node.kind)) return false;
    if (node.kind == 'project')
      return projects.isEmpty || projects.contains(node.id);
    if (canvasTaskKind(node.kind) != 'task') return true;
    final taskTags = node.attributes['tagNames'];
    return (statuses.isEmpty ||
            statuses.contains(node.attributes['taskStatus'])) &&
        (projects.isEmpty || projects.contains(project)) &&
        (tags.isEmpty || (taskTags is Iterable && taskTags.any(tags.contains)));
  }
}

class CanvasDisplayOptions {
  const CanvasDisplayOptions({
    this.nodeScale = 1,
    this.grid = true,
    this.straight = false,
    this.animations = true,
    this.labels = true,
    this.details = true,
    this.projectProgress = true,
    this.goalProgress = false,
    this.centerEditedTask = true,
  });
  final double nodeScale;
  final bool grid, straight, animations, labels, details;
  final bool projectProgress, goalProgress;
  final bool centerEditedTask;
}

typedef CanvasSearchResult = ({
  String id,
  String kind,
  String title,
  String details,
});

Future<CanvasSearchResult?> showCanvasSearch(
  BuildContext context,
  List<CanvasSearchResult> cards, {
  bool notesOnly = false,
}) => showDialog<CanvasSearchResult>(
  context: context,
  builder: (context) => _CanvasSearch(cards: cards, notesOnly: notesOnly),
);

class _CanvasSearch extends StatefulWidget {
  const _CanvasSearch({required this.cards, required this.notesOnly});
  final List<CanvasSearchResult> cards;
  final bool notesOnly;

  @override
  State<_CanvasSearch> createState() => _CanvasSearchState();
}

class _CanvasSearchState extends State<_CanvasSearch> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.cards
        .where(
          (card) =>
              (!widget.notesOnly || card.kind == 'note') &&
              '${card.title}\n${card.details}'.toLowerCase().contains(_query),
        )
        .toList();
    return AlertDialog(
      title: Text(
        widget.notesOnly ? context.l10n.canvasNotes : context.l10n.searchCanvas,
      ),
      content: SizedBox(
        width: 430,
        height: 320,
        child: Column(
          children: [
            TextField(
              autofocus: !widget.notesOnly,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: widget.notesOnly
                    ? context.l10n.searchNotes
                    : context.l10n.titleOrText,
              ),
              onChanged: (text) =>
                  setState(() => _query = text.trim().toLowerCase()),
              onSubmitted: (_) {
                if (matches.isNotEmpty) Navigator.pop(context, matches.first);
              },
            ),
            const SizedBox(height: 8),
            Expanded(
              child: matches.isEmpty
                  ? Center(child: Text(context.l10n.nothingFound))
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final card = matches[index];
                        return ListTile(
                          leading: Icon(
                            canvasKindIcon(card.kind),
                            color: canvasKindColor(card.kind),
                          ),
                          title: Text(
                            card.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(canvasKindLabel(context, card.kind)),
                          onTap: () => Navigator.pop(context, card),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.close),
        ),
      ],
    );
  }
}

Future<CanvasFilters?> showCanvasFilters(
  BuildContext context, {
  required CanvasFilters initial,
  required Set<String> availableKinds,
  required Map<String, String> availableProjects,
  required Set<String> availableTags,
}) {
  final kinds = {...initial.kinds};
  final statuses = {...initial.statuses};
  final projects = {...initial.projects};
  final tags = {...initial.tags};
  return showDialog<CanvasFilters>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) {
        Widget group(
          String title,
          Map<String, String> options,
          Set<String> selection,
        ) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 7,
                runSpacing: 3,
                children: [
                  for (final option in options.entries)
                    FilterChip(
                      label: Text(option.value),
                      selected: selection.contains(option.key),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          selection.add(option.key);
                        } else {
                          selection.remove(option.key);
                        }
                      }),
                    ),
                ],
              ),
            ],
          ),
        );
        return AlertDialog(
          title: Text(context.l10n.canvasFilters),
          scrollable: true,
          content: SizedBox(
            width: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                group(context.l10n.cardTypes, {
                  for (final kind in {...availableKinds, ...kinds})
                    kind: canvasKindLabel(context, kind),
                }, kinds),
                if (availableKinds.contains('task') || statuses.isNotEmpty)
                  group(
                    context.l10n.taskStatuses,
                    _taskStatuses(context),
                    statuses,
                  ),
                if (availableProjects.isNotEmpty)
                  group(context.l10n.projects, availableProjects, projects),
                if (availableTags.isNotEmpty)
                  group(context.l10n.taskTags, {
                    for (final tag in availableTags) tag: tag,
                  }, tags),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, const CanvasFilters()),
              child: Text(context.l10n.reset),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                CanvasFilters(
                  kinds: kinds,
                  statuses: statuses,
                  projects: projects,
                  tags: tags,
                ),
              ),
              child: Text(context.l10n.apply),
            ),
          ],
        );
      },
    ),
  );
}

Future<CanvasDisplayOptions?> showCanvasDisplayOptions(
  BuildContext context,
  CanvasDisplayOptions initial, {
  required bool canResetSizes,
  required Future<void> Function() resetSizes,
}) {
  var grid = initial.grid;
  var straight = initial.straight;
  var animations = initial.animations;
  var labels = initial.labels;
  var details = initial.details;
  var projectProgress = initial.projectProgress;
  var goalProgress = initial.goalProgress;
  var centerEditedTask = initial.centerEditedTask;
  var nodeScale = initial.nodeScale;
  return showDialog<CanvasDisplayOptions>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) {
        Widget toggle(String title, bool value, ValueChanged<bool> change) =>
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(title),
              value: value,
              onChanged: (value) => setState(() => change(value)),
            );
        return AlertDialog(
          title: Text(context.l10n.displaySettings),
          scrollable: true,
          content: SizedBox(
            width: 390,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.nodeSizePercent((nodeScale * 100).round())),
                Slider(
                  min: .8,
                  max: 1.4,
                  divisions: 6,
                  value: nodeScale,
                  onChanged: (value) => setState(() => nodeScale = value),
                ),
                toggle(
                  context.l10n.straightConnections,
                  straight,
                  (value) => straight = value,
                ),
                toggle(context.l10n.grid, grid, (value) => grid = value),
                toggle(
                  context.l10n.animations,
                  animations,
                  (value) => animations = value,
                ),
                toggle(
                  context.l10n.cardLabels,
                  labels,
                  (value) => labels = value,
                ),
                toggle(
                  context.l10n.cardDetails,
                  details,
                  (value) => details = value,
                ),
                toggle(
                  context.l10n.projectTaskProgress,
                  projectProgress,
                  (value) => projectProgress = value,
                ),
                toggle(
                  context.l10n.goalTaskProgress,
                  goalProgress,
                  (value) => goalProgress = value,
                ),
                toggle(
                  context.l10n.centerTaskWhenEditing,
                  centerEditedTask,
                  (value) => centerEditedTask = value,
                ),
                if (canResetSizes)
                  TextButton(
                    onPressed: () async {
                      await resetSizes();
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: Text(context.l10n.resetSavedSizes),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, const CanvasDisplayOptions()),
              child: Text(context.l10n.reset),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                CanvasDisplayOptions(
                  nodeScale: nodeScale,
                  grid: grid,
                  straight: straight,
                  animations: animations,
                  labels: labels,
                  details: details,
                  projectProgress: projectProgress,
                  goalProgress: goalProgress,
                  centerEditedTask: centerEditedTask,
                ),
              ),
              child: Text(context.l10n.apply),
            ),
          ],
        );
      },
    ),
  );
}
