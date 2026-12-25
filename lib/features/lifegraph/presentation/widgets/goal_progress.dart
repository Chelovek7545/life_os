import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart' show ProjectTree;
import 'package:tasks_api/tasks_api.dart';

typedef GoalProgress = ({int completed, int total});

Map<String, GoalProgress> goalProgress(
  List<Project> projects,
  List<Task> tasks,
) {
  final tree = ProjectTree(projects, tasks);
  final progress = <String, GoalProgress>{};
  for (final root in tree.roots) {
    final goalId = tree.projects[root]!.goalId;
    if (goalId == null) continue;
    final branch = tree.progress(root);
    final previous = progress[goalId] ?? (completed: 0, total: 0);
    progress[goalId] = (
      completed: previous.completed + branch.completed,
      total: previous.total + branch.total,
    );
  }
  return progress;
}
