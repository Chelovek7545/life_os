import 'package:life_os/features/projects/presentation/widgets/project_editing_card.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:projects_api/projects_api.dart' show Project, Wrapped;
import 'package:life_os/features/projects/presentation/projects_screen.dart';
import 'package:projects_plugin/projects_logic.dart'
    show
        ProjectsScreenState,
        ProjectsLoading,
        ProjectsLoaded,
        ProjectsError,
        ProjectsViewModel;
import 'package:life_os/features/projects/presentation/widgets/project_card.dart';
import 'package:tasks_api/tasks_api.dart' show Task, TaskStatus;
import 'package:rxdart/rxdart.dart';

import '../../../test_helpers.dart';

class FakeProjectsViewModel extends Fake implements ProjectsViewModel {
  final BehaviorSubject<ProjectsScreenState> _stateController;

  FakeProjectsViewModel({ProjectsScreenState? initialState})
    : _stateController = BehaviorSubject<ProjectsScreenState>.seeded(
        initialState ?? const ProjectsLoading(),
      );

  @override
  Stream<ProjectsScreenState> get state => _stateController.stream;

  @override
  void initialize() {}

  @override
  Stream<List<Task>> watchAllTasks() => taskController.stream;

  final taskController = BehaviorSubject<List<Task>>.seeded([]);
  final addedProjects = <Project>[];
  final updatedProjects = <Project>[];
  final statusChanges = <(String, TaskStatus)>[];
  bool rejectStatus = false;

  @override
  Future<void> setTaskStatus(String id, TaskStatus status) async {
    if (rejectStatus) throw StateError('write failed');
    statusChanges.add((id, status));
    taskController.add([
      for (final task in taskController.value)
        if (task.id == id) task.copyWith(status: status) else task,
    ]);
  }

  @override
  Future<void> dispose() async {
    await _stateController.close();
    await taskController.close();
  }

  @override
  Future<void> addProjects(Project project) async => addedProjects.add(project);

  @override
  Future<void> updateProject(Project project) async =>
      updatedProjects.add(project);

  @override
  Future<void> deleteProject(String id) async {}

  @override
  Future<Project?> getProject(String id) async => null;

  @override
  Stream<List<Task>> watchTaskByProject(String projectId) => Stream.value([]);

  @override
  Future<void> updateTask(covariant Task task) async {}
}

void main() {
  group('ProjectsScreen', () {
    late FakeProjectsViewModel viewModel;

    setUp(() {
      viewModel = FakeProjectsViewModel();
    });

    tearDown(() {
      viewModel.dispose();
    });

    Widget createWidget() {
      return MaterialApp(
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: AppColors.surfaceDim,
          colorScheme: const ColorScheme.dark(
            surface: AppColors.surface,
            primary: AppColors.primary,
            onSurface: Colors.white,
          ),
        ),
        home: Scaffold(body: ProjectsScreen(viewModel: viewModel)),
      );
    }

    testWidgets('shows loading indicator initially', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(createWidget());

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows error message when state is error', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(const ProjectsError('Failed'));
      await tester.pumpWidget(createWidget());
      await tester.pump();

      expect(find.text('Не удалось загрузить проекты.'), findsOneWidget);
    });

    testWidgets('shows empty state when no projects', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(projects: [], curProject: null),
      );
      await tester.pumpWidget(createWidget());
      await tester.pump();

      await tester.pumpAndSettle();
      expect(find.text('Здесь будут ваши проекты'), findsOneWidget);
    });

    testWidgets('renders project cards when projects exist', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(
          projects: [
            createMockProject(name: 'Project A'),
            createMockProject(name: 'Project B'),
          ],
          curProject: null,
        ),
      );
      await tester.pumpWidget(createWidget());
      await tester.pump();

      await tester.pumpAndSettle();
      expect(find.byType(ProjectCard), findsNWidgets(2));
    });

    testWidgets('project details resize by their edge, clamp and reset', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = createMockProject(name: 'Resizable project');
      viewModel._stateController.add(ProjectsLoaded(projects: [project]));
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resizable project'));
      await tester.pumpAndSettle();
      final panel = find.byType(ProjectDetailsPanel);
      final handle = find.byKey(const ValueKey('project.panel.resize'));
      final before = tester.getSize(panel).width;
      await tester.drag(handle, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, greaterThan(before + 120));
      await tester.drag(handle, const Offset(2000, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, 420);
      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, before);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows new project button', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(projects: [], curProject: null),
      );
      await tester.pumpWidget(createWidget());
      await tester.pump();

      expect(find.text('Новый проект'), findsOneWidget);
      expect(find.byKey(const ValueKey('projects.filters')), findsOneWidget);
    });

    testWidgets('new project form slides down from the top and saves', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(projects: [], curProject: null),
      );
      await tester.pumpWidget(createWidget());
      await tester.pump();

      await tester.tap(find.text('Новый проект'));
      await tester.pump();
      final form = find.byType(EditProjectCard);
      final startY = tester.getTopLeft(form).dy;
      expect(startY, lessThan(0));
      await tester.pump(const Duration(milliseconds: 70));
      final midwayY = tester.getTopLeft(form).dy;
      expect(midwayY, greaterThan(startY));
      await tester.pumpAndSettle();
      final endY = tester.getTopLeft(form).dy;
      expect(endY, greaterThan(midwayY));
      expect(endY, greaterThanOrEqualTo(0));

      await tester.enterText(find.byType(TextFormField).first, 'Новый план');
      await tester.tap(find.text('Создать проект'));
      await tester.pumpAndSettle();
      expect(viewModel.addedProjects.single.name, 'Новый план');
      expect(form, findsNothing);
    });

    testWidgets('edits project color and archive status in the same dialog', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = createMockProject(
        name: 'Исходный проект',
      ).copyWith(dueDate: Wrapped(DateTime(2026, 12, 1)));
      viewModel._stateController.add(ProjectsLoaded(projects: [project]));
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Действия с проектом'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактировать'));
      await tester.pumpAndSettle();

      expect(find.text('Редактировать проект'), findsOneWidget);
      expect(find.text('HEX'), findsNothing);
      final colorButton = find.widgetWithText(OutlinedButton, 'Цвет');
      await tester.tap(colorButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, '#2866BA');
      await tester.tap(colorButton);
      await tester.pumpAndSettle();
      expect(find.text('HEX'), findsNothing);
      await tester.tap(find.byTooltip('Убрать срок'));
      await tester.tap(find.byType(DropdownButtonFormField<bool>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('В архиве').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить изменения'));
      await tester.pumpAndSettle();

      final saved = viewModel.updatedProjects.single;
      expect(saved.id, project.id);
      expect(saved.color, '#2866BA');
      expect(saved.isArchived, isTrue);
      expect(saved.dueDate, isNull);
      expect(find.byType(EditProjectCard), findsNothing);
    });

    testWidgets('filters completion and archive and reacts to task updates', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final active = createMockProject(name: 'Active project');
      final completed = createMockProject(name: 'Completed project');
      final archived = createMockProject(
        name: 'Archived project',
      ).copyWith(isArchived: true);
      viewModel._stateController.add(
        ProjectsLoaded(projects: [active, completed, archived]),
      );
      viewModel.taskController.add([
        createMockTask(projectId: active.id),
        createMockTask(projectId: completed.id, status: TaskStatus.done),
      ]);
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      expect(find.byType(ProjectCard), findsNWidgets(3));
      await tester.tap(find.text('Активные'));
      await tester.pumpAndSettle();
      expect(find.text('Active project'), findsOneWidget);
      expect(find.text('Completed project'), findsNothing);
      expect(find.text('Archived project'), findsNothing);
      await tester.tap(find.text('Завершённые'));
      await tester.pumpAndSettle();
      expect(find.text('Completed project'), findsOneWidget);
      expect(find.text('Active project'), findsNothing);
      viewModel.taskController.add([
        createMockTask(projectId: active.id, status: TaskStatus.done),
        createMockTask(projectId: completed.id, status: TaskStatus.done),
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(ProjectCard), findsNWidgets(2));
      await tester.tap(find.text('Архив'));
      await tester.pumpAndSettle();
      expect(find.text('Archived project'), findsOneWidget);
      expect(find.byType(ProjectCard), findsOneWidget);
    });

    testWidgets(
      'switches language without losing the project filter or draft',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1400, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final locale = ValueNotifier(const Locale('en'));
        addTearDown(locale.dispose);
        final active = createMockProject(name: 'Active fixture');
        final archived = createMockProject(
          name: 'Archived fixture',
        ).copyWith(isArchived: true);
        viewModel._stateController.add(
          ProjectsLoaded(projects: [active, archived]),
        );
        final screen = Scaffold(body: ProjectsScreen(viewModel: viewModel));
        await tester.pumpWidget(
          ValueListenableBuilder(
            valueListenable: locale,
            child: screen,
            builder: (_, selectedLocale, child) => MaterialApp(
              locale: selectedLocale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: child,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Active').first);
        await tester.pumpAndSettle();
        expect(find.text('Active fixture'), findsOneWidget);
        expect(find.text('Archived fixture'), findsNothing);

        await tester.tap(find.text('New project'));
        await tester.pumpAndSettle();
        final form = find.byType(EditProjectCard);
        final title = find
            .descendant(of: form, matching: find.byType(TextFormField))
            .first;
        final description = find
            .descendant(of: form, matching: find.byType(TextFormField))
            .at(1);
        await tester.enterText(title, 'Draft project');
        await tester.tap(find.text('Study'));
        await tester.pumpAndSettle();
        final template = tester
            .widget<TextFormField>(description)
            .controller!
            .text;
        expect(template, startsWith('Learning goal'));

        locale.value = const Locale('ru');
        await tester.pumpAndSettle();
        expect(find.text('Шаблон описания'), findsOneWidget);
        expect(
          tester.widget<TextFormField>(title).controller!.text,
          'Draft project',
        );
        expect(
          tester.widget<TextFormField>(description).controller!.text,
          template,
        );
        await tester.tap(find.text('Исследование'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextFormField>(description).controller!.text,
          startsWith('Исследовательский вопрос'),
        );
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        expect(find.text('Активные'), findsOneWidget);
        expect(find.text('Active fixture'), findsOneWidget);
        expect(find.text('Archived fixture'), findsNothing);
      },
    );

    testWidgets('switches gallery rows to list without losing projects', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(
          projects: [
            createMockProject(name: 'Project A'),
            createMockProject(name: 'Project B'),
          ],
        ),
      );
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      final cards = find.byType(ProjectCard);
      expect(
        tester.getTopLeft(cards.at(0)).dy,
        tester.getTopLeft(cards.at(1)).dy,
      );
      await tester.tap(find.byTooltip('Список'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(cards.at(1)).dy,
        greaterThan(tester.getTopLeft(cards.at(0)).dy),
      );
      await tester.tap(find.byTooltip('Сетка'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(cards.at(0)).dy,
        tester.getTopLeft(cards.at(1)).dy,
      );
    });

    testWidgets('gallery scrolls behind a gradient from the viewport top', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final projects = List.generate(
        18,
        (index) => createMockProject(name: 'Project $index'),
      );
      viewModel._stateController.add(ProjectsLoaded(projects: projects));
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      final card = find.byKey(ValueKey(projects.first.id));
      final filters = find.byKey(const ValueKey('projects.filters'));
      final listButton = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Список',
      );
      final filterPosition = tester.getCenter(filters);
      final buttonPosition = tester.getCenter(listButton);
      final createButton = find.text('Новый проект');
      final createPosition = tester.getCenter(createButton);
      final gallery = find.byKey(const PageStorageKey('projects.gallery'));
      final gradient = find.byKey(const ValueKey('projects.header.gradient'));
      final scroll = Scrollable.of(tester.element(card)).position;
      final cardTop = tester.getTopLeft(card).dy;
      expect(cardTop, greaterThan(tester.getBottomLeft(listButton).dy));

      scroll.jumpTo(cardTop + 12);
      await tester.pumpAndSettle();

      final viewportTop = tester.getTopLeft(gallery).dy;
      expect(tester.getTopLeft(gradient).dy, viewportTop);
      expect(
        tester.getBottomLeft(gradient).dy,
        greaterThan(tester.getBottomLeft(filters).dy),
      );
      final decoration =
          tester.widget<DecoratedBox>(gradient).decoration as BoxDecoration;
      expect(decoration.gradient!.colors.last.a, 0);
      expect(tester.getTopLeft(card).dy, lessThan(viewportTop));
      expect(card.hitTestable(at: Alignment.topCenter), findsNothing);
      expect(filters.hitTestable(), findsOneWidget);
      expect(tester.getCenter(filters), filterPosition);
      expect(tester.getCenter(listButton), buttonPosition);
      expect(tester.getCenter(createButton), createPosition);
      await tester.tap(listButton);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(listButton).isSelected, isTrue);

      final offset = scroll.pixels;
      await tester.tap(createButton);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(EditProjectCard)).dy,
        lessThan(createPosition.dy),
      );
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProjectCard), findsNothing);
      expect(scroll.pixels, offset);
    });

    testWidgets('fits narrow screen with long project text and creation form', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      viewModel._stateController.add(
        ProjectsLoaded(
          projects: [
            createMockProject(
              name: 'Очень длинное название проекта для проверки переноса',
              description: 'Подробное описание проекта ' * 20,
            ),
          ],
        ),
      );
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ProjectCard), findsOneWidget);
      await tester.tap(find.text('Новый проект'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProjectCard), findsOneWidget);
      final colorButton = find.widgetWithText(OutlinedButton, 'Цвет');
      await tester.tap(colorButton);
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      await tester.tap(colorButton);
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(360, 340));
      await tester.pumpAndSettle();
      final saveButton = find.text('Создать проект');
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      expect(saveButton.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'details share branch progress, deadlines and live task changes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1500, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = createMockProject(name: 'Root');
        final child = createMockProject(name: 'Child').copyWith(
          parentProejectId: Wrapped(root.id),
          dueDate: Wrapped(DateTime(2030, 2, 1)),
        );
        final own = createMockTask(
          title: 'Own task',
          projectId: root.id,
          status: TaskStatus.done,
        );
        final childTask = createMockTask(
          title: 'Child task',
          projectId: child.id,
        ).copyWith(dueDate: Wrapped(DateTime(2030, 1, 15)));
        final subtask = createMockTask(
          title: 'Inherited task',
        ).copyWith(parentTaskId: Wrapped(childTask.id));
        final planned = createMockTask(
          title: 'Only planned',
          projectId: root.id,
        ).copyWith(startsAt: Wrapped(DateTime(2030, 1, 10)));
        viewModel._stateController.add(ProjectsLoaded(projects: [root, child]));
        viewModel.taskController.add([own, childTask, subtask, planned]);
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Root'));
        await tester.pumpAndSettle();
        final panel = find.byType(ProjectDetailsPanel);
        expect(panel, findsOneWidget);
        expect(
          find.descendant(of: panel, matching: find.text('25%')),
          findsOneWidget,
        );
        expect(find.byKey(ValueKey('details.tree.${root.id}')), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('projects.details.progress')),
            matching: find.byType(LinearProgressIndicator),
          ),
          findsNothing,
        );
        final childRow = find.byKey(ValueKey('details.tree.${child.id}'));
        final childTaskTitle = find.text('Child task');
        expect(childTaskTitle, findsNothing);
        await tester.tap(
          find.descendant(
            of: childRow,
            matching: find.byTooltip('Развернуть ветку'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(childTaskTitle).dx,
          greaterThan(tester.getTopLeft(childRow).dx),
        );
        expect(
          tester.getTopLeft(childTaskTitle).dy,
          greaterThan(tester.getBottomLeft(childRow).dy),
        );
        final locale = Localizations.localeOf(tester.element(childTaskTitle));
        final taskRow = find.byKey(ValueKey('project.task.${childTask.id}'));
        await tester.tap(
          find.descendant(
            of: taskRow,
            matching: find.byTooltip('Свернуть ветку'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Inherited task'), findsNothing);
        expect(viewModel.statusChanges, isEmpty);
        await tester.tap(
          find.descendant(
            of: taskRow,
            matching: find.byTooltip('Развернуть ветку'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Inherited task'), findsOneWidget);
        await tester.binding.setSurfaceSize(const Size(360, 800));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('Inherited task')).dx,
          greaterThan(tester.getTopLeft(childTaskTitle).dx),
        );
        await tester.binding.setSurfaceSize(const Size(1500, 1000));
        await tester.pumpAndSettle();
        final dateLabel = DateFormat.MMMd(
          locale.toLanguageTag(),
        ).format(childTask.dueDate!);
        expect(
          find.descendant(of: panel, matching: find.text(dateLabel)),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(of: panel, matching: find.text('Задачи')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: panel, matching: find.text('Inherited task')),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find
                .ancestor(
                  of: find.text('Child task'),
                  matching: find.byType(Row),
                )
                .first,
            matching: find.byType(Checkbox),
          ),
        );
        await tester.pumpAndSettle();
        expect(viewModel.statusChanges.single, (childTask.id, TaskStatus.done));
        expect(
          find.descendant(of: panel, matching: find.text('50%')),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(of: panel, matching: find.text('Дедлайны')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: panel, matching: find.text('Child task')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: panel, matching: find.text('Child')),
          findsNWidgets(2),
        );
        expect(
          find.descendant(of: panel, matching: find.text('Only planned')),
          findsNothing,
        );
        viewModel._stateController.add(ProjectsLoaded(projects: [child]));
        await tester.pumpAndSettle();
        expect(panel, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hierarchy expands projects and compact details close with back',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = createMockProject(name: 'Root');
        final child = createMockProject(
          name: 'Child',
        ).copyWith(parentProejectId: Wrapped(root.id));
        viewModel._stateController.add(ProjectsLoaded(projects: [root, child]));
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Иерархия'));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        await tester.tap(find.byTooltip('Развернуть ветку'));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        await tester.tap(find.text('Root'));
        await tester.pumpAndSettle();
        expect(find.byType(ProjectDetailsPanel), findsOneWidget);
        await tester.binding.setSurfaceSize(const Size(360, 340));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ProjectDetailsPanel), findsNothing);
        await tester.binding.setSurfaceSize(const Size(360, 800));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Root'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.play_arrow), findsNothing);
        await tester.tap(find.byKey(const ValueKey('projects.details.close')));
        await tester.pumpAndSettle();
        expect(find.byType(ProjectDetailsPanel), findsNothing);
      },
    );

    testWidgets(
      'project filters retain ancestors, sort tasks and preserve full progress',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1500, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = createMockProject(name: 'Filter root');
        final child = createMockProject(
          name: 'Nested project',
        ).copyWith(parentProejectId: Wrapped(root.id));
        final overdue =
            createMockTask(title: 'Zulu overdue', projectId: root.id).copyWith(
              dueDate: Wrapped(
                DateTime.now().subtract(const Duration(days: 1)),
              ),
            );
        final done =
            createMockTask(
              title: 'Zulu done',
              projectId: root.id,
              status: TaskStatus.done,
            ).copyWith(
              dueDate: Wrapped(
                DateTime.now().subtract(const Duration(days: 2)),
              ),
            );
        final noDate = createMockTask(
          title: 'Bravo undated',
          projectId: root.id,
        );
        final parent = createMockTask(
          title: 'Parent context',
          projectId: child.id,
        );
        final nestedDone = createMockTask(
          title: 'Alpha nested',
          status: TaskStatus.done,
        ).copyWith(parentTaskId: Wrapped(parent.id));
        viewModel._stateController.add(ProjectsLoaded(projects: [root, child]));
        viewModel.taskController.add([
          overdue,
          done,
          noDate,
          parent,
          nestedDone,
        ]);
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.text(root.name));
        await tester.pumpAndSettle();
        final panel = find.byType(ProjectDetailsPanel);
        Finder text(String value) =>
            find.descendant(of: panel, matching: find.text(value));
        Future<void> filter(String value) async {
          await tester.tap(
            find.byKey(const ValueKey('projects.details.filters')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(CheckedPopupMenuItem<Object>, value),
          );
          await tester.pumpAndSettle();
        }

        await filter('Завершённые');
        expect(text(overdue.title), findsNothing);
        expect(text(noDate.title), findsNothing);
        expect(text(parent.title), findsOneWidget);
        expect(text(nestedDone.title), findsOneWidget);
        expect(text('40%'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.1')));
        await tester.pumpAndSettle();
        expect(text(parent.title), findsNothing);
        expect(text(done.title), findsOneWidget);
        expect(text(nestedDone.title), findsOneWidget);
        expect(
          tester.getTopLeft(text(done.title)).dy,
          lessThan(tester.getTopLeft(text(nestedDone.title)).dy),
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
        expect(
          tester.getTopLeft(text(nestedDone.title)).dy,
          lessThan(tester.getTopLeft(text(done.title)).dy),
        );

        await tester.tap(
          find.byKey(const ValueKey('projects.details.filters')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Сбросить'));
        await tester.pumpAndSettle();
        await filter('Просроченные');
        expect(text(overdue.title), findsOneWidget);
        expect(text(done.title), findsNothing);
        expect(text(noDate.title), findsNothing);
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.2')));
        await tester.pumpAndSettle();
        expect(text(overdue.title), findsOneWidget);
        expect(text(done.title), findsNothing);
        viewModel.taskController.add([
          overdue.copyWith(status: TaskStatus.done),
          done,
          noDate,
          parent,
          nestedDone,
        ]);
        await tester.pumpAndSettle();
        expect(text(overdue.title), findsNothing);
        expect(text('Ничего не найдено'), findsOneWidget);
        expect(text('60%'), findsOneWidget);
        expect(viewModel.statusChanges, isEmpty);
        await tester.tap(text('Сбросить'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.1')));
        await tester.pumpAndSettle();
        await filter('Без дедлайна');
        expect(text(noDate.title), findsOneWidget);
        expect(text(parent.title), findsOneWidget);
        expect(text(done.title), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey('projects.details.filters')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Сбросить'));
        await tester.pumpAndSettle();
        for (final option in ['По дедлайну', 'По прогрессу']) {
          await tester.tap(find.byKey(const ValueKey('projects.details.sort')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byWidgetPredicate(
              (widget) =>
                  widget is CheckedPopupMenuItem &&
                  widget.child is Text &&
                  (widget.child as Text).data == option,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(text(done.title)).dy,
            lessThan(tester.getTopLeft(text(noDate.title)).dy),
          );
        }
        await tester.binding.setSurfaceSize(const Size(360, 800));
        await tester.pumpAndSettle();
        final tabs = find.byKey(const ValueKey('projects.details.tabs'));
        final filters = find.byKey(const ValueKey('projects.details.filters'));
        expect(
          tester.getCenter(filters).dy,
          closeTo(tester.getCenter(tabs).dy, 1),
        );
        expect(
          tester.getTopLeft(filters).dx,
          greaterThan(tester.getTopRight(tabs).dx),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('failed task status keeps the panel and reports the error', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = createMockProject(name: 'Root');
      viewModel._stateController.add(ProjectsLoaded(projects: [root]));
      viewModel.taskController.add([createMockTask(projectId: root.id)]);
      viewModel.rejectStatus = true;
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Root'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ProjectDetailsPanel),
          matching: find.byType(Checkbox),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Не удалось сохранить изменения. Повторите попытку.'),
        findsOneWidget,
      );
      expect(viewModel.statusChanges, isEmpty);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });

    testWidgets(
      'search filters project names and descriptions and can be cleared',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1500, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final first = createMockProject(
          name: 'Разработка',
          description: 'Синхронизация устройств',
        );
        final second = createMockProject(name: 'Здоровье');
        viewModel._stateController.add(
          ProjectsLoaded(projects: [first, second]),
        );
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Поиск проектов'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'СИНХРОНИЗАЦИЯ');
        await tester.pumpAndSettle();
        expect(find.byType(ProjectCard), findsOneWidget);
        expect(find.text('Разработка'), findsOneWidget);
        expect(find.text('Здоровье'), findsNothing);
        await tester.enterText(find.byType(TextField), 'несуществующий');
        await tester.pumpAndSettle();
        expect(find.text('Ничего не найдено'), findsOneWidget);
        await tester.tap(find.byTooltip('Очистить поиск'));
        await tester.pumpAndSettle();
        expect(find.byType(ProjectCard), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('project header stays fixed in short and narrow windows', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = createMockProject(
        name: 'Fixed project header',
        description: 'Project description ' * 8,
      );
      viewModel._stateController.add(ProjectsLoaded(projects: [root]));
      viewModel.taskController.add([
        for (var index = 0; index < 40; index++)
          createMockTask(title: 'Task $index', projectId: root.id),
      ]);
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text(root.name));
      await tester.pumpAndSettle();
      for (final size in [
        const Size(360, 620),
        const Size(900, 620),
        const Size(360, 340),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        final header = find.byKey(const ValueKey('projects.details.header'));
        final tabs = find.byKey(const ValueKey('projects.details.tabs'));
        final filters = find.byKey(const ValueKey('projects.details.filters'));
        final viewport = find.byKey(
          PageStorageKey('project.details.${root.id}.0'),
        );
        final scroll = tester
            .state<ScrollableState>(
              find.descendant(of: viewport, matching: find.byType(Scrollable)),
            )
            .position;
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        final headerBounds = tester.getRect(header);
        final tabsBounds = tester.getRect(tabs);
        final filterBounds = tester.getRect(filters);
        expect(tester.getSize(viewport).height, greaterThan(0));
        expect(filterBounds.center.dy, closeTo(tabsBounds.center.dy, 1));
        expect(filterBounds.left, greaterThan(tabsBounds.right));
        await tester.drag(viewport, const Offset(0, -100));
        await tester.pumpAndSettle();
        expect(scroll.pixels, greaterThan(0));
        expect(tester.getRect(header), headerBounds);
        expect(tester.getRect(tabs), tabsBounds);
        expect(tester.getRect(filters), filterBounds);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'project details keep a stable top edge during scroll and overscroll',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1500, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final project = createMockProject(name: 'Scroll fixture');
        viewModel._stateController.add(ProjectsLoaded(projects: [project]));
        final scrollTasks = [
          for (var index = 0; index < 40; index++)
            createMockTask(title: 'Task $index', projectId: project.id),
        ];
        viewModel.taskController.add(scrollTasks);
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.text(project.name));
        await tester.pumpAndSettle();

        final viewport = find.byKey(
          PageStorageKey('project.details.${project.id}.0'),
        );
        final rootRow = find.byKey(
          ValueKey('project.task.${scrollTasks.first.id}'),
        );
        final tabs = find.byKey(const ValueKey('projects.details.tabs'));
        final tabsBounds = tester.getRect(tabs);
        final rootBounds = tester.getRect(rootRow);
        final scroll = Scrollable.of(tester.element(rootRow)).position;
        final center = tester.getCenter(viewport);
        Future<void> wheel(double delta) async {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              kind: PointerDeviceKind.mouse,
              position: center,
              scrollDelta: Offset(0, delta),
            ),
          );
          await tester.pump();
        }

        await wheel(30);
        expect(scroll.pixels, 30);
        expect(tester.getRect(tabs), tabsBounds);
        expect(rootRow.hitTestable(at: Alignment.topCenter), findsNothing);
        await wheel(-70);
        expect(scroll.pixels, scroll.minScrollExtent);
        expect(tester.getRect(rootRow), rootBounds);

        final drag = await tester.startGesture(center);
        await drag.moveBy(const Offset(0, 20));
        await tester.pump();
        await drag.moveBy(const Offset(0, 150));
        await tester.pump(const Duration(milliseconds: 100));
        expect(scroll.pixels, scroll.minScrollExtent);
        expect(tester.getRect(rootRow), rootBounds);
        expect(tester.getRect(tabs), tabsBounds);
        await drag.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('renders ProjectsScreen with title', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(createWidget());

      expect(find.text('Проекты'), findsOneWidget);
    });
  });
}
