import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:test/test.dart';

Project project(String id, [String? parent]) => Project.create(
  name: id,
).copyWith(id: id, parentProejectId: Wrapped(parent));

Task task(String id, {String? projectId, String? parent, bool done = false}) =>
    Task.blank().copyWith(
      id: id,
      projectId: Wrapped(projectId),
      parentTaskId: Wrapped(parent),
      status: done ? TaskStatus.done : TaskStatus.open,
    );

void main() {
  test(
    'weights nested project progress by tasks and includes inherited subtasks once',
    () {
      final tree = ProjectTree(
        [
          project('root'),
          project('design', 'root'),
          project('code', 'root'),
          project('deep', 'code'),
        ],
        [
          task('own', projectId: 'root', done: true),
          task('design-task', projectId: 'design', done: true),
          task('subtask', parent: 'design-task'),
          task('deep-task', projectId: 'deep', done: true),
          task('code-task', projectId: 'code'),
          task('outside'),
        ],
      );
      expect(tree.progress('root').completed, 3);
      expect(tree.progress('root').total, 5);
      expect(tree.progress('root').fraction, .6);
      expect(tree.progress('root').subprojects, 3);
      expect(tree.progress('design').fraction, .5);
      expect(tree.branchTasks('root').map((t) => t.id).toSet(), {
        'own',
        'design-task',
        'subtask',
        'deep-task',
        'code-task',
      });
      expect(tree.rootTasks('design').single.id, 'design-task');
      expect(tree.projectForTask('subtask')!.id, 'design');
      expect(tree.taskChildIds('design-task'), ['subtask']);
    },
  );

  test(
    'empty projects are active and archived descendants still contribute',
    () {
      final tree = ProjectTree(
        [
          project('root'),
          project('archived', 'root').copyWith(isArchived: true),
        ],
        [task('done', projectId: 'archived', done: true)],
      );
      expect(tree.progress('root').isCompleted, isTrue);
      expect(
        ProjectTree([project('empty')], []).progress('empty').isCompleted,
        isFalse,
      );
    },
  );

  test(
    'orphans, self references and cycles remain reachable without duplication',
    () {
      final tree = ProjectTree(
        [
          project('a', 'b'),
          project('b', 'a'),
          project('orphan', 'missing'),
          project('self', 'self'),
        ],
        [
          task('one', projectId: 'a'),
          task('two', parent: 'two', projectId: 'orphan'),
        ],
      );
      final reachable = tree.roots
          .expand(tree.branchProjects)
          .map((p) => p.id)
          .toList();
      expect(reachable.toSet(), {'a', 'b', 'orphan', 'self'});
      expect(reachable.length, 4);
      expect(
        tree.roots.map((id) => tree.progress(id).total).reduce((a, b) => a + b),
        2,
      );
    },
  );

  test(
    'deep branches do not use recursive traversal and summaries remain consistent',
    () {
      final tree = ProjectTree(
        [
          for (var i = 0; i < 5000; i++)
            project('$i', i == 0 ? null : '${i - 1}'),
        ],
        [task('last', projectId: '4999', done: true)],
      );
      expect(tree.progress('0').fraction, 1);
      expect(tree.progress('0').subprojects, 4999);
      expect(tree.branchProjects('0').length, 5000);
    },
  );
}
