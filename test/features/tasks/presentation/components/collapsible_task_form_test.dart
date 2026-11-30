import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rxdart/rxdart.dart';

import 'package:projects_api/projects_api.dart' show Project;
import 'package:tasks_api/tasks_api.dart' show Task;
import 'package:life_os/features/tasks/presentation/components/collapsible_task_form.dart';

import '../../../../test_helpers.dart';

void main() {
  group('CollapsibleTaskForm', () {
    late Task task;
    late BehaviorSubject<List<Project>> projectsStream;
    late List<Project> projects;
    bool submitted = false;

    setUp(() {
      task = createMockTask(title: 'Test Task');
      projects = [createMockProject(id: 'proj-1', name: 'Project A')];
      projectsStream = BehaviorSubject<List<Project>>.seeded(projects);
      submitted = false;
    });

    tearDown(() {
      projectsStream.close();
    });

    Widget createForm({bool isEditMode = false}) {
      return createTestWidget(
        child: CollapsibleTaskForm(
          task: task,
          height: 500,
          onSubmit: (t) {
            submitted = true;
          },
          onCancel: () {},
          onDelete: (_) {},
          projects: projectsStream.stream,
          isEditMode: isEditMode,
          onFormVisibilityChanged: (_) {},
          onChanged: (_) {},
        ),
      );
    }

    testWidgets('renders form with header and controls', (tester) async {
      await tester.pumpWidget(createForm());
      await tester.pump();

      expect(find.byType(CollapsibleTaskForm), findsOneWidget);
      expect(find.text('Новая задача'), findsOneWidget);
    });

    testWidgets('shows the editing title in edit mode', (tester) async {
      await tester.pumpWidget(createForm(isEditMode: true));
      await tester.pump();

      expect(find.text('Редактирование задачи'), findsOneWidget);
    });

    testWidgets('shows cancel button', (tester) async {
      await tester.pumpWidget(createForm());
      await tester.pump();

      expect(find.byIcon(Icons.close), findsOneWidget);
    });

    testWidgets('shows save button', (tester) async {
      await tester.pumpWidget(createForm());
      await tester.pump();

      expect(find.text('Сохранить'), findsOneWidget);
    });

    testWidgets('save button submits task', (tester) async {
      await tester.pumpWidget(createForm());
      await tester.pump();

      await tester.tap(find.text('Сохранить'));
      await tester.pump();

      expect(submitted, isTrue);
    });
  });
}
