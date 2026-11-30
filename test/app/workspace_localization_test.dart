import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/workspace/presentation/workspace_project_tasks.dart';
import 'package:life_os/features/workspace/presentation/workspace_screen.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets(
    'switches workspace labels and dates without replacing the pane',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('ru'));
        await tester.pumpWidget(MyApp(diContainer: app));
        app.navigation.open('workspace');
        await pumpStorage(tester);

        final workspace = find.byType(WorkspaceScreen);
        final controller = tester.widget<WorkspaceScreen>(workspace).controller;
        final id = controller.selectedId;
        final start = DateTime(2024, 3, 5);
        final end = DateTime(2024, 3, 7);
        controller.setEditing(true);
        controller.changeEditor(id, 'projectTasks');
        controller.selectProjectTaskDates(id, start, end);
        await pumpStorage(tester);

        final projectPane = find.byType(WorkspaceProjectTasks);
        final paneState = tester.state(projectPane);
        final editor = find.byKey(ValueKey('workspace-editor:$id'));
        final selector = find.byKey(const ValueKey('workspace-area-selector'));
        expect(
          find.descendant(
            of: editor,
            matching: find.text('Задачи по проектам'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: selector,
            matching: find.text('Область 1 · Задачи по проектам'),
          ),
          findsOneWidget,
        );
        expect(find.text('05.03.2024 — 07.03.2024'), findsOneWidget);

        await SettingsService.setLocale(const Locale('en'));
        await pumpStorage(tester);
        expect(app.navigation.selectedId, 'workspace');
        expect(controller.selectedId, id);
        expect(tester.state(projectPane), same(paneState));
        expect(
          tester.widget<WorkspaceProjectTasks>(projectPane).pane.dateFrom,
          start,
        );
        expect(
          tester.widget<WorkspaceProjectTasks>(projectPane).pane.dateTo,
          end,
        );
        expect(
          find.descendant(of: editor, matching: find.text('Tasks by project')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: selector,
            matching: find.text('Pane 1 · Tasks by project'),
          ),
          findsOneWidget,
        );
        expect(find.text('3/5/2024 — 3/7/2024'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );
}
