import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:projects_api/projects_api.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets(
    'Projects creates tasks and subtasks from mouse and touch menus without leaving the tab',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('ru'));
        final root = Project.create(name: 'Проект для создания');
        final child = Project.create(
          name: 'Вложенный проект',
          parentProjectId: root.id,
        );
        await tester.runAsync(() async {
          await app.projectsRepository.addProject(root);
          await app.projectsRepository.addProject(child);
        });
        await tester.pumpWidget(MyApp(diContainer: app));
        app.navigation.open('projects');
        await pumpStorage(tester);
        final originalFilter = app.tasksViewModel.currentFilterValue;
        final editor = find.byKey(const ValueKey('task-editor.surface'));

        // Creating from the gallery opens only a draft; cancelling writes nothing.
        await tester.longPress(find.text(root.name));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Создать задачу'));
        await pumpStorage(tester);
        expect(app.tasksViewModel.draftTask.projectId, root.id);
        expect(app.tasksViewModel.activeTaskWithProject, isNull);
        expect(app.tasksViewModel.draftTask.startsAt, isNull);
        expect(app.navigation.selectedId, 'projects');
        expect(app.tasksViewModel.currentFilterValue, same(originalFilter));
        await tester.tap(find.byKey(const ValueKey('task-editor.close')));
        await pumpStorage(tester);
        expect(
          await tester.runAsync(() => app.tasksRepository.getAllTasks()),
          isEmpty,
        );

        await tester.tap(find.text(root.name));
        await pumpStorage(tester);
        final panel = find.byType(ProjectDetailsPanel);
        expect(panel, findsOneWidget);
        final childRow = find.byKey(ValueKey('details.tree.${child.id}'));
        await tester.tap(
          childRow,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Создать задачу'));
        await pumpStorage(tester);
        expect(app.tasksViewModel.draftTask.projectId, child.id);
        expect(app.tasksViewModel.draftTask.parentTaskId, isNull);
        await tester.enterText(
          find.descendant(of: editor, matching: find.byType(TextField)).first,
          'Задача из проекта',
        );
        await tester.tap(find.byKey(const ValueKey('task-editor.save')));
        await pumpStorage(tester);
        final task = (await tester.runAsync(
          () => app.tasksRepository.getAllTasks(),
        ))!.single;
        expect(task.title, 'Задача из проекта');
        expect(task.projectId, child.id);
        expect(task.startsAt, isNull);
        expect(
          find.descendant(of: panel, matching: find.text(task.title)),
          findsOneWidget,
        );

        // The touch menu works on a task as well as a project, including portrait.
        tester.view.physicalSize = const Size(900, 1200);
        await tester.pumpAndSettle();
        await tester.longPress(
          find.descendant(of: panel, matching: find.text(task.title)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Создать подзадачу'));
        await pumpStorage(tester);
        expect(app.tasksViewModel.draftTask.parentTaskId, task.id);
        expect(app.tasksViewModel.draftTask.projectId, child.id);
        expect(app.tasksViewModel.activeTaskWithProject, isNull);
        await tester.enterText(
          find.descendant(of: editor, matching: find.byType(TextField)).first,
          'Подзадача из иерархии',
        );
        await tester.tap(find.byKey(const ValueKey('task-editor.save')));
        await pumpStorage(tester);
        final tasks = (await tester.runAsync(
          () => app.tasksRepository.getAllTasks(),
        ))!;
        expect(tasks, hasLength(2));
        final subtask = tasks.singleWhere((value) => value.id != task.id);
        expect(subtask.title, 'Подзадача из иерархии');
        expect(subtask.parentTaskId, task.id);
        expect(subtask.projectId, child.id);
        expect(
          tasks.singleWhere((value) => value.id == task.id).isCompleted,
          isFalse,
        );
        expect(
          find.descendant(of: panel, matching: find.text(subtask.title)),
          findsOneWidget,
        );
        expect(app.navigation.selectedId, 'projects');
        expect(app.tasksViewModel.currentFilterValue, same(originalFilter));
        expect(editor, findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );
}
