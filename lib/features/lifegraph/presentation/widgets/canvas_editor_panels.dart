import 'package:graph_api/graph_api.dart';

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

  CanvasFilters copyWith({
    Set<String>? kinds,
    Set<String>? statuses,
    Set<String>? projects,
    Set<String>? tags,
  }) => CanvasFilters(
    kinds: kinds ?? this.kinds,
    statuses: statuses ?? this.statuses,
    projects: projects ?? this.projects,
    tags: tags ?? this.tags,
  );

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
    this.focusZoom = .85,
  });
  final double nodeScale;
  final bool grid, straight, animations, labels, details;
  final bool projectProgress, goalProgress;
  final bool centerEditedTask;
  final double focusZoom;

  CanvasDisplayOptions copyWith({
    double? nodeScale,
    double? focusZoom,
    bool? grid,
    bool? straight,
    bool? animations,
    bool? labels,
    bool? details,
    bool? projectProgress,
    bool? goalProgress,
    bool? centerEditedTask,
  }) => CanvasDisplayOptions(
    nodeScale: nodeScale ?? this.nodeScale,
    focusZoom: focusZoom ?? this.focusZoom,
    grid: grid ?? this.grid,
    straight: straight ?? this.straight,
    animations: animations ?? this.animations,
    labels: labels ?? this.labels,
    details: details ?? this.details,
    projectProgress: projectProgress ?? this.projectProgress,
    goalProgress: goalProgress ?? this.goalProgress,
    centerEditedTask: centerEditedTask ?? this.centerEditedTask,
  );
}
