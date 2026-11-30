import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/tasks/presentation/components/task_form_content.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets('switches app language from settings and retains an open draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('ru', 'RU')];
    addTearDown(dispatcher.clearLocalesTestValue);
    final app = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await SettingsService.init();
      return app;
    }))!;
    try {
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('tasks');
      await pumpStorage(tester);
      expect(find.text('ЗАДАЧИ'), findsOneWidget);
      expect(find.text('БИБЛИОТЕКА'), findsOneWidget);

      await tester.tap(find.byTooltip('Настройки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Язык приложения'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('App language'), findsOneWidget);
      expect(SettingsService.locale.value, const Locale('en'));

      await tester.pageBack();
      await pumpStorage(tester);
      expect(app.navigation.selectedId, 'tasks');
      expect(find.text('TASKS'), findsOneWidget);
      expect(find.text('LIBRARY'), findsOneWidget);

      app.tasksViewModel.showForm();
      await pumpStorage(tester);
      final form = find.byType(TaskFormContent);
      final field = find
          .descendant(of: form, matching: find.byType(TextField))
          .first;
      final originalForm = tester.state<TaskFormContentState>(form);
      await tester.enterText(field, 'Черновик draft');
      expect(
        tester.widget<TextField>(field).decoration!.labelText,
        'Task title',
      );

      await SettingsService.setLocale(null);
      await pumpStorage(tester);
      expect(app.navigation.selectedId, 'tasks');
      expect(find.text('ЗАДАЧИ'), findsOneWidget);
      expect(tester.state<TaskFormContentState>(form), same(originalForm));
      expect(
        tester.widget<TextField>(field).decoration!.labelText,
        'Название задачи',
      );
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Черновик draft',
      );

      final chooseDate = find.descendant(
        of: form,
        matching: find.text('Выбрать'),
      );
      await tester.ensureVisible(chooseDate);
      await tester.tap(chooseDate);
      await tester.pumpAndSettle();
      final picker = find.byType(DatePickerDialog);
      expect(picker, findsOneWidget);
      final material = MaterialLocalizations.of(tester.element(picker));
      expect(material.cancelButtonLabel.toLowerCase(), 'отмена');
      await tester.tap(find.text(material.cancelButtonLabel));
      await tester.pumpAndSettle();

      final taskId = app.tasksViewModel.draftTask.id;
      await tester.tap(find.byKey(const ValueKey('task-editor.save')));
      await pumpStorage(tester);
      expect(form, findsNothing);
      final saved = await tester.runAsync(
        () => app.tasksRepository.getById(taskId),
      );
      expect(saved?.title, 'Черновик draft');
      expect(tester.takeException(), isNull);
    } finally {
      await disposeTestApp(tester, app);
    }
  });

  testWidgets(
    'Telegram settings errors and the start notice use the app language',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false, enableTelegram: true),
      ))!;
      try {
        await SettingsService.init();
        await SettingsService.setLocale(const Locale('en'));
        await tester.pumpWidget(MyApp(diContainer: app));
        await pumpStorage(tester);
        await tester.tap(find.byTooltip('Start Telegram bot').first);
        await tester.pumpAndSettle();
        expect(
          find.text('Add allowed Telegram user IDs in Settings.'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        app.navigation.open('tasks');
        await pumpStorage(tester);
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        final users = find.text('Allowed Telegram user IDs');
        await tester.ensureVisible(users);
        await tester.tap(users);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        final field = find.descendant(
          of: dialog,
          matching: find.byType(TextField),
        );
        final save = find.descendant(of: dialog, matching: find.text('Save'));
        await tester.enterText(field, 'abc');
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          find.text('Enter numeric user IDs separated by commas.'),
          findsOneWidget,
        );

        await SettingsService.setLocale(const Locale('ru'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: dialog,
            matching: find.text('Разрешённые Telegram User ID'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('Введите числовые User ID через запятую.'),
          findsOneWidget,
        );
        expect(tester.widget<TextField>(field).controller!.text, 'abc');
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('Отмена')),
        );
        await tester.pumpAndSettle();
        expect(SettingsService.tgAllowedUsers.value, isEmpty);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );
}
