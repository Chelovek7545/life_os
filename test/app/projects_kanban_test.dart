import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets(
    'project kanban shares branch filters, persists moves and opens the common editor',
    (tester) async {
      tester.view.physicalSize = const Size(1800, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('ru'));
        final root = Project.create(name: 'Проект с канбаном');
        final child = Project.create(
          name: 'Архивный подпроект',
          parentProjectId: root.id,
        ).copyWith(isArchived: true);
        final outside = Project.create(name: 'Другой проект');
        final day = DateUtils.dateOnly(DateTime.now());
        final rootTask = Task.blank().copyWith(
          title: 'Z задача проекта',
          projectId: Wrapped(root.id),
          startsAt: Wrapped(day.add(const Duration(days: 100))),
          dueDate: Wrapped(day.add(const Duration(days: 5))),
        );
        final childTask = Task.blank().copyWith(
          title: 'A задача подпроекта',
          description: 'Сохранить описание и принадлежность',
          projectId: Wrapped(child.id),
          priority: 2,
        );
        final inherited = Task.blank().copyWith(
          title: 'Унаследованная подзадача',
          parentTaskId: Wrapped(childTask.id),
          status: TaskStatus.notStarted,
          dueDate: Wrapped(day.add(const Duration(days: 1))),
        );
        final done = Task.blank().copyWith(
          title: 'Готовая задача',
          projectId: Wrapped(child.id),
          status: TaskStatus.done,
        );
        await tester.runAsync(() async {
          for (final project in [root, child, outside]) {
            await app.projectsRepository.addProject(project);
          }
          for (final task in [
            rootTask,
            childTask,
            inherited,
            done,
            Task.blank().copyWith(projectId: Wrapped(outside.id)),
            Task.blank(),
          ]) {
            await app.tasksRepository.addTask(task);
          }
        });
        final tasksFilter = app.tasksViewModel.currentFilterValue;
        await tester.pumpWidget(MyApp(diContainer: app));
        app.navigation.open('projects');
        await pumpStorage(tester);
        await tester.tap(find.text(root.name));
        await tester.pumpAndSettle();
        final panel = find.byType(ProjectDetailsPanel);
        final board = find.byType(TaskKanbanBoard);
        final listMode = find.byKey(
          const ValueKey('projects.details.task-view.list'),
        );
        final kanbanMode = find.byKey(
          const ValueKey('projects.details.task-view.kanban'),
        );
        Future<void> tab(int index) async {
          await tester.tap(find.byKey(ValueKey('projects.details.tab.$index')));
          await tester.pumpAndSettle();
        }

        Future<void> filter(String label) async {
          await tester.tap(
            find.byKey(const ValueKey('projects.details.filters')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PopupMenuItem &&
                  widget.child is Text &&
                  (widget.child as Text).data == label,
            ),
          );
          await tester.pumpAndSettle();
        }

        List<String> boardIds() => tester
            .widget<TaskKanbanBoard>(board)
            .items
            .map((item) => item.task.id)
            .toList();
        await tab(1);
        expect(board, findsNothing);
        expect(listMode, findsOneWidget);
        await tester.tap(kanbanMode);
        await tester.pumpAndSettle();
        expect(
          boardIds(),
          unorderedEquals([rootTask.id, childTask.id, inherited.id, done.id]),
        );
        expect(
          tester
              .widget<TaskKanbanBoard>(board)
              .items
              .singleWhere((item) => item.task.id == inherited.id)
              .project
              ?.id,
          child.id,
        );
        await tester.tap(find.byKey(const ValueKey('projects.details.sort')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate(
            (widget) =>
                widget is CheckedPopupMenuItem &&
                widget.child is Text &&
                (widget.child as Text).data == 'По названию',
          ),
        );
        await tester.pumpAndSettle();
        expect(boardIds().take(2), [childTask.id, rootTask.id]);
        await filter('Без дедлайна');
        expect(boardIds(), unorderedEquals([childTask.id, done.id]));
        await tester.tap(listMode);
        await tester.pumpAndSettle();
        expect(board, findsNothing);
        expect(
          find.descendant(of: panel, matching: find.text(rootTask.title)),
          findsNothing,
        );
        await tester.tap(kanbanMode);
        await tester.pumpAndSettle();
        await tab(0);
        expect(kanbanMode, findsNothing);
        await tab(2);
        await tab(1);
        expect(boardIds(), unorderedEquals([childTask.id, done.id]));
        await filter('Сбросить');

        final source = find.byKey(ValueKey(('kanban.task', childTask.id)));
        final target = find.byKey(
          const ValueKey(('kanban.column', TaskStatus.notStarted)),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(source),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveBy(const Offset(40, 0));
        await tester.pump();
        await gesture.moveTo(tester.getCenter(target));
        await tester.pump();
        await gesture.up();
        await pumpStorage(tester);
        final stored = (await tester.runAsync(
          () => app.tasksRepository.getById(childTask.id),
        ))!;
        expect(stored.status, TaskStatus.notStarted);
        expect(stored.projectId, child.id);
        expect(stored.description, childTask.description);
        expect(stored.priority, childTask.priority);
        expect(find.descendant(of: target, matching: source), findsOneWidget);

        await tester.tap(
          find.descendant(of: source, matching: find.text(childTask.title)),
        );
        await pumpStorage(tester);
        expect(app.tasksViewModel.activeTaskWithProject?.task.id, childTask.id);
        expect(app.navigation.selectedId, 'projects');
        await tester.tap(find.byKey(const ValueKey('task-editor.close')));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => app.tasksRepository.setTaskStatus(rootTask.id, TaskStatus.done),
        );
        await pumpStorage(tester);
        expect(
          tester
              .widget<TaskKanbanBoard>(board)
              .items
              .singleWhere((item) => item.task.id == rootTask.id)
              .task
              .status,
          TaskStatus.done,
        );
        expect(
          find.descendant(of: panel, matching: find.text('50%')),
          findsOneWidget,
        );
        await tester.tap(listMode);
        await tester.pumpAndSettle();
        final rootRow = find.byKey(ValueKey('project.task.${rootTask.id}'));
        expect(
          tester
              .widget<Checkbox>(
                find.descendant(of: rootRow, matching: find.byType(Checkbox)),
              )
              .value,
          isTrue,
        );
        expect(app.tasksViewModel.currentFilterValue, same(tasksFilter));
        expect(tester.takeException(), isNull);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );
}
