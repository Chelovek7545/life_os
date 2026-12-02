import 'dart:async';

import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:tasks_plugin/tasks_logic.dart';
import 'package:test/test.dart';

import '../support/memory_tasks.dart';

void main() {
  late MemoryTasks tasks;
  late MemoryProjectQueries projects;
  late TasksViewModel model;

  setUp(() {
    tasks = MemoryTasks();
    projects = MemoryProjectQueries();
    model = TasksViewModel(
      tasks,
      GetTasksWithProjectsUseCase(tasks, projects),
      projects,
    );
  });
  tearDown(() => model.dispose());

  test(
    'refresh rereads all task views and preserves filters and editor',
    () async {
      final project = Project.create(name: 'Original project');
      projects.items[project.id] = project;
      final day = DateTime(2026, 12, 2);
      final task = Task.blank().copyWith(
        title: 'Already loaded',
        startsAt: Wrapped(day),
        projectId: Wrapped(project.id),
        tags: [const Tag(id: 7, name: 'Selected tag', colorHex: 0)],
      );
      tasks.items[task.id] = task;
      final filter = TaskFilterConfig(
        anchorDate: day,
        projectIds: [project.id],
        tagIds: [7],
        showCompleted: false,
      );
      model.updateFilter((_) => filter);
      model.initialize();
      await model.state.firstWhere((state) => state is TasksLoaded);
      List<TaskWithProject>? calendar;
      List<Task>? hierarchy;
      List<Project>? projectList;
      final subscriptions = <StreamSubscription<dynamic>>[
        model.watchCalendarTasks().listen((value) => calendar = value),
        model.watchAllTasks().listen((value) => hierarchy = value),
        model.watchProjects().listen((value) => projectList = value),
      ];
      for (final subscription in subscriptions) {
        addTearDown(subscription.cancel);
      }
      await Future<void>.delayed(Duration.zero);
      model.toggleTaskSelection(task);
      model.openTaskInEditor(task);
      final draft = model.draftTask;
      final flags = model.currentUiFlags;

      final missing = task.copyWith(id: 'missing', title: 'Not loaded yet');
      final filteredOut = task.copyWith(id: 'filtered-out', tags: const []);
      tasks.items[missing.id] = missing;
      tasks.items[filteredOut.id] = filteredOut;
      projects.items[project.id] = project.copyWith(name: 'Updated project');
      expect(calendar!.map((item) => item.task.id), [task.id]);

      model.refresh();
      final state =
          await model.state.firstWhere(
                (state) => state is TasksLoaded && state.tasks.length == 2,
              )
              as TasksLoaded;
      await Future<void>.delayed(Duration.zero);

      expect(state.tasks.map((item) => item.task.id), [task.id, missing.id]);
      expect(state.tasks.first.project!.name, 'Updated project');
      expect(calendar!.map((item) => item.task.id), [task.id, missing.id]);
      expect(hierarchy!.map((item) => item.id), [
        task.id,
        missing.id,
        filteredOut.id,
      ]);
      expect(projectList!.single.name, 'Updated project');
      expect(model.currentFilterValue, filter);
      expect(model.selectedTasks.map((task) => task.id), [task.id]);
      expect(identical(model.draftTask, draft), isTrue);
      expect(model.activeTaskWithProject!.task.id, task.id);
      expect(model.currentUiFlags, flags);
      expect(tasks.listeners, hasLength(3));
      expect(projects.listeners, hasLength(3));
    },
  );

  test(
    'refresh recovers from a read failure without duplicate listeners',
    () async {
      model.initialize();
      await model.state.firstWhere((state) => state is TasksEmpty);
      tasks.failWatch = true;
      model.refresh();
      await model.state.firstWhere((state) => state is TasksError);

      tasks.failWatch = false;
      final task = Task.blank().copyWith(
        title: 'Recovered task',
        startsAt: Wrapped(model.currentFilterValue.anchorDate),
      );
      tasks.items[task.id] = task;
      for (var i = 0; i < 3; i++) {
        final previousWatches = tasks.watches;
        model.refresh();
        await Future<void>.delayed(Duration.zero);
        final state = await model.state.first as TasksLoaded;
        expect(state.tasks.single.task.id, task.id);
        expect(tasks.watches, previousWatches + 1);
        expect(tasks.listeners, hasLength(1));
        expect(projects.listeners, hasLength(1));
      }
      await model.dispose();
      model.refresh();
      expect(tasks.listeners, isEmpty);
      expect(projects.listeners, isEmpty);
    },
  );

  test('refresh is local to the model that requested it', () async {
    final other = TasksViewModel(
      tasks,
      GetTasksWithProjectsUseCase(tasks, projects),
      projects,
    )..initialize();
    addTearDown(other.dispose);
    model.initialize();
    await other.state.firstWhere((state) => state is TasksEmpty);
    await model.state.firstWhere((state) => state is TasksEmpty);
    final task = Task.blank();
    tasks.items[task.id] = task;

    model.refresh();
    final state =
        await model.state.firstWhere((state) => state is TasksLoaded)
            as TasksLoaded;
    expect(state.unscheduledTasks.single.task.id, task.id);
    expect(await other.state.first, isA<TasksEmpty>());
  });
}
