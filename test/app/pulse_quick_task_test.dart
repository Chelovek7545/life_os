import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/features/tasks/presentation/components/pulse_quick_task.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:projects_api/projects_api.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

final _input = find.byKey(const ValueKey('pulse.quick-task.input'));
final _save = find.byKey(const ValueKey('pulse.quick-task.save'));
Finder _inline(String label) => find.descendant(
  of: find.descendant(of: _input, matching: find.byType(ActionChip)),
  matching: find.text(label),
);

void main() {
  for (final reduceMotion in [false, true]) {
    testWidgets(
      'menu resizes for task drafts (reduced motion: $reduceMotion)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: child!,
            ),
            home: Scaffold(
              floatingActionButton: PulseQuickTaskAction(
                isActive: () => true,
                watchProjects: () => Stream.value(const []),
                addTask: (_) async {},
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('pulse.quick-task.fab')));
        await tester.pumpAndSettle();
        final panel = find.byKey(const ValueKey('pulse.quick-task.panel'));
        Rect bounds() => tester
            .widget<ClipPath>(panel)
            .clipper!
            .getClip(tester.getSize(panel))
            .getBounds();
        final empty = bounds();
        final controller = tester.widget<TextField>(_input).controller;

        for (final text in [
          'Первая задача',
          'Первая задача\nВторая задача',
          '',
        ]) {
          final before = bounds();
          await tester.enterText(_input, text);
          await tester.pump();
          final firstFrame = bounds();
          await tester.pump(const Duration(milliseconds: 80));
          final middle = bounds();
          await tester.pumpAndSettle();
          final after = bounds();
          expect(after.bottomRight, empty.bottomRight);
          if (reduceMotion) {
            expect(firstFrame, rectMoreOrLessEquals(after, epsilon: .01));
            expect(middle, rectMoreOrLessEquals(after, epsilon: .01));
          } else {
            expect(firstFrame, rectMoreOrLessEquals(before, epsilon: .01));
            expect(
              middle.height,
              greaterThan(
                before.height < after.height ? before.height : after.height,
              ),
            );
            expect(
              middle.height,
              lessThan(
                before.height > after.height ? before.height : after.height,
              ),
            );
            expect(middle.bottomRight, empty.bottomRight);
          }
          expect(tester.widget<TextField>(_input).controller, same(controller));
          expect(tester.widget<TextField>(_input).focusNode!.hasFocus, isTrue);
        }
        expect(bounds(), rectMoreOrLessEquals(empty, epsilon: .01));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'an expanded FAB reverses an interrupted opening without a jump',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            floatingActionButton: PulseQuickTaskAction(
              isActive: () => true,
              watchProjects: () => Stream.value(const []),
              addTask: (_) async {},
            ),
          ),
        ),
      );
      final fab = find.byKey(const ValueKey('pulse.quick-task.fab'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(fab));
      await tester.pumpAndSettle();
      final expanded = tester.getRect(fab);
      expect(expanded.width, greaterThan(56));
      await tester.tap(fab, kind: PointerDeviceKind.mouse);
      await tester.pump();
      final panel = find.byKey(const ValueKey('pulse.quick-task.panel'));
      Rect bounds() => tester
          .widget<ClipPath>(panel)
          .clipper!
          .getClip(tester.getSize(panel))
          .getBounds();
      expect(bounds(), rectMoreOrLessEquals(expanded, epsilon: .01));
      await tester.pump(const Duration(milliseconds: 100));
      final interrupted = bounds();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(bounds(), rectMoreOrLessEquals(interrupted, epsilon: .01));
      await tester.pump(const Duration(milliseconds: 50));
      expect(bounds().width, lessThan(interrupted.width));
      expect(fab.hitTestable(), findsNothing);
      await tester.pumpAndSettle();
      expect(fab.hitTestable(), findsOneWidget);
      await mouse.removePointer();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'short landscape panel fits large text and blocks close while saving',
    (tester) async {
      tester.view.physicalSize = const Size(700, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final writing = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(1.7),
              viewInsets: const EdgeInsets.only(bottom: 100),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            floatingActionButton: PulseQuickTaskAction(
              isActive: () => true,
              watchProjects: () => Stream.value(const []),
              addTask: (_) => writing.future,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('pulse.quick-task.fab')));
      await tester.pumpAndSettle();
      await tester.enterText(_input, 'Проверить отчёт');
      await tester.pumpAndSettle();
      await tester.ensureVisible(_save);
      await tester.pumpAndSettle();
      await tester.tap(_save);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tapAt(const Offset(2, 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_input, findsOneWidget);
      expect(tester.widget<TextField>(_input).readOnly, isTrue);
      expect(tester.takeException(), isNull);
      writing.complete();
      await tester.pumpAndSettle();
      expect(_input, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'floating entry expands, anchors its panel and retains the draft',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      await SettingsService.setLocale(const Locale('ru'));
      addTearDown(() => SettingsService.setLocale(null));
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('pulse');
      await pumpStorage(tester);
      expect(find.byType(AppBar), findsNothing);
      final fab = find.byKey(const ValueKey('pulse.quick-task.fab'));
      final closed = tester.getRect(fab);
      expect(closed.width, closed.height);
      expect(closed.right, closeTo(1184, 1));
      expect(closed.bottom, closeTo(784, 1));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(closed.center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final extendingWidth = tester.getSize(fab).width;
      expect(extendingWidth, greaterThan(closed.width));
      await tester.pumpAndSettle();
      final expanded = tester.getRect(fab);
      expect(extendingWidth, lessThan(expanded.width));
      expect(expanded.width, greaterThan(closed.width));
      expect(expanded.right, closed.right);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.getRect(fab), closed);

      await tester.tap(fab);
      await tester.pump();
      final panel = find.byKey(const ValueKey('pulse.quick-task.panel'));
      Rect surfaceBounds() => tester
          .widget<ClipPath>(panel)
          .clipper!
          .getClip(tester.getSize(panel))
          .getBounds();
      expect(surfaceBounds(), closed);
      expect(fab.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 90));
      final opening = surfaceBounds();
      expect(opening.width, greaterThan(closed.width));
      expect(opening.width, lessThan(660));
      expect(opening.right, closeTo(closed.right, 1));
      expect(opening.bottom, closeTo(closed.bottom, 1));
      await tester.pumpAndSettle();
      final dialog = find
          .descendant(
            of: find.byKey(const ValueKey('pulse.quick-task.panel')),
            matching: find.byType(Material),
          )
          .first;
      expect(tester.getRect(dialog).right, closeTo(closed.right, 1));
      expect(tester.getRect(dialog).bottom, closeTo(closed.bottom, 1));
      expect(
        tester.getRect(_save).left,
        greaterThan(tester.getRect(_input).right),
      );
      final note = List.generate(
        6,
        (index) => 'Задача номер $index',
      ).join('\n');
      await tester.enterText(_input, note);
      await tester.pumpAndSettle();
      final drafts = find.byKey(const ValueKey('pulse.quick-task.drafts'));
      await tester.ensureVisible(drafts);
      await tester.pumpAndSettle();
      final inputRect = tester.getRect(_input);
      await tester.drag(drafts, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(tester.getRect(_input), inputRect);
      expect(tester.takeException(), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(surfaceBounds().width, greaterThan(closed.width));
      expect(surfaceBounds().width, lessThan(660));
      expect(fab.hitTestable(), findsNothing);
      await tester.pumpAndSettle();
      expect(_input, findsNothing);
      expect(fab.hitTestable(), findsOneWidget);
      // Move between presentations while the hover tooltip is visible.
      await mouse.moveTo(tester.getCenter(fab));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      tester.view.physicalSize = const Size(390, 800);
      await tester.pumpAndSettle();
      expect(fab, findsNothing);
      await tester.ensureVisible(find.byType(PulseQuickTaskAction));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PulseQuickTaskAction));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_input).controller!.text, note);
      final controller = tester.widget<TextField>(_input).controller!;
      tester.view.physicalSize = const Size(1200, 800);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_input).controller, same(controller));
      await tester.tapAt(const Offset(150, 100));
      await tester.pumpAndSettle();
      expect(_input, findsNothing);
      await tester.tap(fab);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_input).controller!.text, note);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(app.tasksRepository.getAllTasks), isEmpty);
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
      semantics.dispose();
    },
  );

  testWidgets(
    'Pulse note previews, edits and saves two scheduled tasks',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      addTearDown(() => SettingsService.setLocale(null));
      await SettingsService.setLocale(const Locale('ru'));
      final study = Project.create(name: 'Учёба');
      final filming = Project.create(name: 'Съёмка');
      final home = Project.create(name: 'Дом');
      final secondHome = Project.create(name: 'Дом', parentProjectId: home.id);
      await tester.runAsync(() async {
        for (final project in [study, filming, home, secondHome]) {
          await app.projectsRepository.addProject(project);
        }
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      app.navigation.open('pulse');
      await pumpStorage(tester);
      await tester.tap(find.byType(PulseQuickTaskAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final panelEnteringTop = tester.getTopLeft(_input).dy;
      await pumpStorage(tester);
      expect(panelEnteringTop, greaterThan(tester.getTopLeft(_input).dy));
      await tester.enterText(_input, 'Завтра');
      await tester.pump();
      expect(_inline('Завтра'), findsNothing);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Завтра ',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      await tester.pump();
      expect(_inline('Завтра'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(_input).focusNode!.hasFocus, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Завтра ку',
          selection: TextSelection.collapsed(offset: 9),
          composing: TextRange(start: 7, end: 9),
        ),
      );
      await tester.pump();
      expect(_inline('Завтра'), findsOneWidget);
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      expect(editor.renderEditable.plainText.length, 9);
      expect(editor.widget.controller.text, 'Завтра ку');
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Завтра ',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(editor.widget.controller.text, 'Завтра');
      expect(_inline('Завтра'), findsNothing);
      await tester.enterText(_input, 'Проверить отчёт, проект: Неизвестный ');
      await tester.pumpAndSettle();
      expect(
        find.text('Проект «Неизвестный» не найден. Выберите проект.'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
      await tester.enterText(
        _input,
        'Завтра в 7 утра сделать дз, приоритет обычный, проект: учёба, '
        'а с 8 до 9 в понедельник уборку в доме, проект: "Дом" ',
      );
      await tester.pumpAndSettle();
      expect(find.text('Черновики задач · 2'), findsOneWidget);
      expect(_inline('07:00'), findsOneWidget);
      expect(_inline('08:00–09:00'), findsOneWidget);
      expect(_inline('учёба'), findsOneWidget);
      expect(
        find.text('У нескольких проектов название «Дом». Выберите нужный.'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
      expect(await tester.runAsync(app.tasksRepository.getAllTasks), isEmpty);

      await tester.tap(_inline('Дом'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey(('pulse.quick-task.project', secondHome.id))),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);

      final studyChip = _inline('учёба');
      final chipBounds = tester.getRect(studyChip);
      await tester.tap(studyChip, kind: PointerDeviceKind.mouse);
      final currentOption = find.byKey(
        ValueKey(('pulse.quick-task.project', study.id)),
      );
      final replacement = find.byKey(
        ValueKey(('pulse.quick-task.project', filming.id)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<String>), findsNWidgets(5));
      expect(
        find.ancestor(of: replacement, matching: find.byType(SlideTransition)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: currentOption,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.getTopLeft(replacement).dy, greaterThan(chipBounds.bottom));
      await tester.tap(replacement);
      await tester.pumpAndSettle();
      expect(_inline('Съёмка'), findsOneWidget);
      expect(_inline('учёба'), findsNothing);
      expect(find.byType(PopupMenuItem<String>), findsNothing);

      final dateChip = find.ancestor(
        of: _inline('Завтра'),
        matching: find.byType(ActionChip),
      );
      expect(tester.widget<ActionChip>(dateChip).avatar, isA<Icon>());
      expect(
        tester.widget<ActionChip>(dateChip).shape,
        isA<RoundedRectangleBorder>(),
      );
      await tester.ensureVisible(_inline('Завтра'));
      await tester.pumpAndSettle();
      await tester.tap(_inline('Завтра'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(_inline('Завтра'), findsNothing);

      await tester.ensureVisible(_inline('08:00–09:00'));
      await tester.pumpAndSettle();
      await tester.tap(_inline('08:00–09:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Убрать окончание'));
      await tester.pump();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(_inline('08:00'), findsOneWidget);

      await tester.ensureVisible(_inline('приоритет обычный'));
      await tester.pumpAndSettle();
      await tester.tap(_inline('приоритет обычный'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Высокий'));
      await tester.pumpAndSettle();
      expect(_inline('приоритет высокий'), findsOneWidget);

      await tester.ensureVisible(_inline('сделать дз'));
      await tester.pumpAndSettle();
      await tester.tap(_inline('сделать дз'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Сдать дз');
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(_inline('Сдать дз'), findsOneWidget);
      final updatedText = tester.widget<TextField>(_input).controller!.text;
      expect(updatedText, startsWith('на '));
      expect(updatedText, contains('"Сдать дз"'));
      expect(updatedText, contains('в 08:00'));
      expect(updatedText, contains('приоритет высокий'));
      expect(updatedText, isNot(contains('\u2060')));
      await tester.tap(_save);
      await pumpStorage(tester);

      final tasks = (await tester.runAsync(app.tasksRepository.getAllTasks))!;
      final homework = tasks.singleWhere((task) => task.title == 'Сдать дз');
      final cleaning = tasks.singleWhere(
        (task) => task.title == 'уборку в доме',
      );
      expect(homework.startsAt!.hour, 7);
      expect(homework.priority, 2);
      expect(homework.projectId, filming.id);
      expect(homework.dueDate, isNull);
      expect(cleaning.startsAt!.weekday, DateTime.monday);
      expect(cleaning.startsAt!.hour, 8);
      expect(cleaning.endsAt, isNull);
      expect(cleaning.projectId, secondHome.id);
      expect(_input, findsNothing);
      expect(find.text('Добавлено задач: 2'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Добавлено задач: 2')).dy,
        lessThan(100),
      );
      app.navigation.open('tasks');
      await tester.pumpAndSettle();
      expect(find.byType(PulseQuickTaskAction), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await disposeTestApp(tester, app);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'English quick entry keeps the note across languages and saves it',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('ru'));
        final project = Project.create(name: 'Research');
        await tester.runAsync(() => app.projectsRepository.addProject(project));
        await tester.pumpWidget(MyApp(diContainer: app));
        app.navigation.open('pulse');
        await pumpStorage(tester);
        await tester.tap(find.byType(PulseQuickTaskAction));
        await tester.pumpAndSettle();
        await tester.enterText(_input, 'Finish proposal tomorrow at 27:00 ');
        await tester.pumpAndSettle();
        expect(find.text('Уточните время задачи.'), findsOneWidget);
        expect(tester.widget<FilledButton>(_save).onPressed, isNull);

        await SettingsService.setLocale(const Locale('en'));
        await tester.pumpAndSettle();
        expect(find.text('Check the task time.'), findsOneWidget);
        expect(
          tester.widget<TextField>(_input).controller!.text,
          'Finish proposal tomorrow at 27:00 ',
        );

        const note =
            'Finish proposal tomorrow at 7 pm, deadline 2090-12-25, '
            'priority high, project: Research ';
        await tester.enterText(_input, note);
        await tester.pumpAndSettle();
        expect(find.text('Task drafts · 1'), findsOneWidget);
        expect(_inline('7:00 PM'), findsOneWidget);
        expect(_inline('Research'), findsOneWidget);
        expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);

        await tester.tap(_inline('7:00 PM'));
        await tester.pumpAndSettle();
        expect(find.text('Task time'), findsOneWidget);
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(_input).controller!.text,
          contains('at 19:00'),
        );
        final now = DateTime.now();
        await tester.tap(_save);
        await pumpStorage(tester);
        final saved = (await tester.runAsync(
          app.tasksRepository.getAllTasks,
        ))!.single;
        expect(saved.title, 'Finish proposal');
        expect(saved.startsAt, DateTime(now.year, now.month, now.day + 1, 19));
        expect(saved.dueDate, DateTime(2090, 12, 25));
        expect(saved.priority, 2);
        expect(saved.projectId, project.id);
        expect(saved.endsAt, isNull);
        expect(_input, findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
      }
    },
  );

  testWidgets('quick input saves a day without time separately from midnight', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = (await tester.runAsync(
      () => createTestApp(enableObsidian: false),
    ))!;
    addTearDown(() => SettingsService.setLocale(null));
    await SettingsService.setLocale(const Locale('ru'));
    await tester.pumpWidget(MyApp(diContainer: app));
    app.navigation.open('pulse');
    await pumpStorage(tester);
    await tester.tap(find.byType(PulseQuickTaskAction));
    await pumpStorage(tester);
    await tester.enterText(
      _input,
      'Оплатить счёт\nПроверка в 00:00\nУборка в 8 ',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Дата'));
    await tester.pumpAndSettle();
    final date = tester
        .widget<DatePickerDialog>(find.byType(DatePickerDialog))
        .initialDate!;
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    await tester.tap(_inline('08:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Убрать время'));
    await tester.pumpAndSettle();
    expect(_inline('08:00'), findsNothing);

    await tester.tap(_save);
    for (
      var attempt = 0;
      attempt < 10 && _input.evaluate().isNotEmpty;
      attempt++
    ) {
      await pumpStorage(tester);
    }
    expect(_input, findsNothing);
    final tasks = (await tester.runAsync(app.tasksRepository.getAllTasks))!;
    final dateOnly = tasks.singleWhere((task) => task.title == 'Оплатить счёт');
    final midnight = tasks.singleWhere((task) => task.title == 'Проверка');
    final cleared = tasks.singleWhere((task) => task.title == 'Уборка');
    expect(dateOnly.startsAt, date.startOfDay);
    expect(dateOnly.endsAt, isNull);
    expect(midnight.startsAt!.isDateOnly, isFalse);
    expect(midnight.startsAt!.hour, 0);
    expect(midnight.startsAt!.minute, 0);
    expect(cleared.startsAt, midnight.startsAt!.startOfDay);
    expect(cleared.endsAt, isNull);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await disposeTestApp(tester, app);
  });

  testWidgets('unsaved note survives closing and retry excludes saved tasks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 750);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saved = <String>[];
    var fail = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          appBar: AppBar(
            actions: [
              PulseQuickTaskAction(
                isActive: () => true,
                watchProjects: () => Stream.value(const []),
                addTask: (task) async {
                  if (fail && task.title == 'Вторая задача') {
                    fail = false;
                    throw StateError('test write error');
                  }
                  saved.add(task.title);
                },
              ),
            ],
          ),
        ),
      ),
    );
    final action = find.byTooltip('Быстрый ввод');
    await tester.tap(action);
    await tester.pumpAndSettle();
    const note = 'Первая задача\nВторая задача';
    await tester.enterText(_input, note);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(_inline('Вторая')).top,
      greaterThan(tester.getRect(_inline('Первая задача')).bottom),
    );
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(_inline('Первая задача'), findsOneWidget);
    final controller = tester.widget<TextField>(_input).controller!;
    expect(controller.text, note);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(controller.text, 'Вторая задача');
    expect(saved, ['Первая задача']);
    expect(find.textContaining('Сохранено: 1.'), findsOneWidget);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(saved, ['Первая задача', 'Вторая задача']);
    expect(_input, findsNothing);
    expect(tester.getTopLeft(find.text('Задача создана')).dy, lessThan(100));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
