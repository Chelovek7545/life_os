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

  static CanvasFilters read(Object? data) {
    if (data is! Map) return const CanvasFilters();
    Set<String> selection(String key) {
      final values = data[key];
      return values is List
          ? Set<String>.unmodifiable(
              values.whereType<String>().where((value) => value.isNotEmpty),
            )
          : const {};
    }

    return CanvasFilters(
      kinds: selection('kinds'),
      statuses: selection('statuses'),
      projects: selection('projects'),
      tags: selection('tags'),
    );
  }

  Map<String, Object?> toJson() => {
    'kinds': kinds.toList()..sort(),
    'statuses': statuses.toList()..sort(),
    'projects': projects.toList()..sort(),
    'tags': tags.toList()..sort(),
  };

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
    if (node.kind == 'project') {
      return projects.isEmpty || projects.contains(node.id);
    }
    if (canvasTaskKind(node.kind) != 'task') return true;
    final taskTags = node.attributes['tagNames'];
    return (statuses.isEmpty ||
            statuses.contains(node.attributes['taskStatus'])) &&
        (projects.isEmpty || projects.contains(project)) &&
        (tags.isEmpty || (taskTags is Iterable && taskTags.any(tags.contains)));
  }
}
