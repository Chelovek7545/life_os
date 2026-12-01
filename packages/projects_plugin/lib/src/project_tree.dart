import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';

class ProjectProgress {
  const ProjectProgress(this.completed, this.total, this.subprojects);

  final int completed;
  final int total;
  final int subprojects;
  double get fraction => total == 0 ? 0 : completed / total;
  bool get isCompleted => total > 0 && completed == total;
}

/// A derived forest shared by the gallery and the selected project views.
/// Broken parent references become roots; cycles are cut only in this view.
class ProjectTree {
  ProjectTree(Iterable<Project> projectValues, Iterable<Task> taskValues) {
    projects = Map.unmodifiable({for (final p in projectValues) p.id: p});
    tasks = Map.unmodifiable({for (final t in taskValues) t.id: t});
    _parents = _forestParents({
      for (final p in projects.values) p.id: p.parentProejectId,
    });
    _taskParents = _forestParents({
      for (final t in tasks.values) t.id: t.parentTaskId,
    });
    final children = <String?, List<String>>{};
    for (final p in projects.values) {
      (children[_parents[p.id]] ??= []).add(p.id);
    }
    _children = _freeze(children);
    final taskChildren = <String?, List<String>>{};
    for (final t in tasks.values) {
      (taskChildren[_taskParents[t.id]] ??= []).add(t.id);
    }
    _taskChildren = _freeze(taskChildren);

    // Graph subtasks inherit their project through the parent task. They often
    // have no projectId of their own and must still contribute exactly once.
    final owners = <String, String?>{};
    final byProject = <String?, List<String>>{};
    final pendingTasks = [...?_taskChildren[null]];
    while (pendingTasks.isNotEmpty) {
      final id = pendingTasks.removeLast();
      final parentId = _taskParents[id];
      final owner = parentId == null ? tasks[id]!.projectId : owners[parentId];
      owners[id] = owner;
      pendingTasks.addAll(_taskChildren[id] ?? const []);
    }
    for (final task in tasks.values) {
      (byProject[owners[task.id]] ??= []).add(task.id);
    }
    _tasksByProject = _freeze(byProject);
    _taskOwners = Map.unmodifiable(owners);

    final order = <String>[];
    final pendingProjects = [...roots];
    while (pendingProjects.isNotEmpty) {
      final id = pendingProjects.removeLast();
      order.add(id);
      pendingProjects.addAll(childIds(id));
    }
    final progress = <String, ProjectProgress>{};
    for (final id in order.reversed) {
      final ownTasks = _tasksByProject[id] ?? const [];
      var completed = ownTasks.where((id) => tasks[id]!.isCompleted).length;
      var total = ownTasks.length;
      var subprojects = 0;
      for (final childId in childIds(id)) {
        final child = progress[childId]!;
        completed += child.completed;
        total += child.total;
        subprojects += child.subprojects + 1;
      }
      progress[id] = ProjectProgress(completed, total, subprojects);
    }
    _progress = Map.unmodifiable(progress);
  }

  late final Map<String, Project> projects;
  late final Map<String, Task> tasks;
  late final Map<String, String?> _parents;
  late final Map<String, String?> _taskParents;
  late final Map<String?, List<String>> _children;
  late final Map<String?, List<String>> _taskChildren;
  late final Map<String?, List<String>> _tasksByProject;
  late final Map<String, String?> _taskOwners;
  late final Map<String, ProjectProgress> _progress;

  List<String> get roots => _children[null] ?? const [];
  String? parentId(String id) => _parents[id];
  Project? projectForTask(String id) => projects[_taskOwners[id]];
  List<String> childIds(String id) => _children[id] ?? const [];
  List<String> taskChildIds(String id) => _taskChildren[id] ?? const [];
  ProjectProgress progress(String id) => _progress[id]!;

  Iterable<Task> ownTasks(String id) =>
      (_tasksByProject[id] ?? const <String>[]).map((id) => tasks[id]!);

  Iterable<Task> rootTasks(String id) =>
      ownTasks(id).where((task) => _taskParents[task.id] == null);

  Iterable<Project> branchProjects(String id) sync* {
    final pending = [id];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      yield projects[current]!;
      pending.addAll(childIds(current).reversed);
    }
  }

  Iterable<Task> branchTasks(String id) =>
      branchProjects(id).expand((project) => ownTasks(project.id));

  static Map<String?, List<String>> _freeze(
    Map<String?, List<String>> values,
  ) => Map.unmodifiable(
    values.map((key, value) => MapEntry(key, List<String>.unmodifiable(value))),
  );

  static Map<String, String?> _forestParents(Map<String, String?> candidates) {
    final parents = {
      for (final entry in candidates.entries)
        entry.key: candidates.containsKey(entry.value) ? entry.value : null,
    };
    final visited = <String>{};
    for (final id in parents.keys) {
      final path = <String>{};
      String? current = id;
      while (current != null && !visited.contains(current)) {
        if (!path.add(current)) {
          parents[current] = null;
          break;
        }
        current = parents[current];
      }
      visited.addAll(path);
    }
    return Map.unmodifiable(parents);
  }
}
