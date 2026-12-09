import 'dart:ui' as ui;
import 'package:core_contracts/core_contracts.dart' show StorageException;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' show GraphSelection;
import 'package:goals_api/goals_api.dart';
import 'package:graph_api/graph_api.dart' show GraphPoint;
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvases_panel.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'canvas cards scroll beneath the fixed gradient header and keep stretching',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(380, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final app = (await tester.runAsync(() async {
        final container = await createTestApp(enableObsidian: false);
        await container.pulseScreenViewModel.createCanvas(title: 'Один канвас');
        return container;
      }))!;
      final pulse = app.pulseScreenViewModel;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          theme: ThemeData.dark(),
          home: Scaffold(
            body: RepaintBoundary(
              key: boundary,
              child: CanvasesPanel(model: pulse),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(CustomScrollView);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      final tile = find.byKey(ValueKey('canvas:${pulse.canvases.single.id}'));
      final height = tester.getSize(tile).height;
      final header = find.byKey(const ValueKey('canvases.header'));
      final headerRect = tester.getRect(header);
      final gradient = find.byKey(const ValueKey('canvases.header.gradient'));
      expect(tester.getRect(gradient).top, headerRect.top);
      expect(tester.getRect(gradient).bottom, greaterThan(headerRect.bottom));
      expect(tester.getTopLeft(tile).dy, tester.getBottomLeft(gradient).dy);
      Future<List<int>> headerPixels() async =>
          (await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            final headerBottom =
                (headerRect.bottom - tester.getTopLeft(find.byKey(boundary)).dy)
                    .floor();
            final result = data.take(image.width * headerBottom * 4).toList();
            image.dispose();
            return result;
          }))!;
      final initialHeader = await headerPixels();
      final pull = await tester.startGesture(tester.getCenter(list));
      await pull.moveBy(const Offset(0, 140));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(tile).height, greaterThan(height));
      expect(tester.getRect(header), headerRect);
      expect(await headerPixels(), initialHeader);
      await pull.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(tile).height, closeTo(height, .01));
      final press = await tester.startGesture(tester.getCenter(list));
      await press.moveBy(const Offset(0, -140));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(tile).height, lessThan(height));
      expect(tester.getRect(header), headerRect);
      await press.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(tile).height, closeTo(height, .01));
      await tester.runAsync(() async {
        for (var i = 0; i < 5; i++) {
          await pulse.createCanvas(title: 'Другой канвас $i');
        }
      });
      await tester.pumpAndSettle();
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      scroll.position.jumpTo(80);
      await tester.pumpAndSettle();
      expect(tester.getRect(header), headerRect);
      final visibleCards = pulse.canvases
          .map((board) => find.byKey(ValueKey('canvas:${board.id}')))
          .where((finder) => finder.evaluate().isNotEmpty)
          .map(tester.getRect);
      expect(
        visibleCards.any(
          (rect) =>
              rect.top < headerRect.bottom && rect.bottom > headerRect.top,
        ),
        isTrue,
      );
      expect(await headerPixels(), isNot(initialHeader));
      expect(tester.takeException(), isNull);
      await disposeTestApp(tester, app);
    },
  );

  test(
    'canvas hierarchy arrows persist goals, projects, tasks and subtasks',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final sphere = Sphere.create(name: 'Sphere');
      final goal = Goal.create(name: 'Goal', sphereId: '');
      final project = Project.create(name: 'Project');
      final other = Project.create(name: 'Other');
      final task = Task.blank().copyWith(title: 'Task');
      final child = Task.blank().copyWith(title: 'Child');
      final hidden = Task.blank().copyWith(parentTaskId: Wrapped(child.id));
      final descendant = Task.blank().copyWith(
        parentTaskId: Wrapped(hidden.id),
      );
      await app.spheresRepository.addSphere(sphere);
      await app.goalsRepository.addGoal(goal);
      await app.projectsRepository.addProject(project);
      await app.projectsRepository.addProject(other);
      await app.tasksRepository.addTask(task);
      await app.tasksRepository.addTask(child);
      await app.tasksRepository.addTask(hidden);
      await app.tasksRepository.addTask(descendant);
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(title: 'Hierarchy');
      final model = await pulse.openCanvas(board);
      addTearDown(model.dispose);
      for (final (index, id) in [
        sphere.id,
        goal.id,
        project.id,
        other.id,
        task.id,
        child.id,
      ].indexed) {
        await model.addCanvasEntity(id, Offset(index * 280.0, 0));
      }
      await model.connectCanvasCards(sphere.id, goal.id);
      await model.connectCanvasCards(goal.id, project.id);
      await model.connectCanvasCards(project.id, task.id);
      await model.connectCanvasCards(task.id, child.id);
      expect((await app.goalsRepository.getGoal(goal.id))!.sphereId, sphere.id);
      expect(
        (await app.projectsRepository.getProjectById(project.id))!.goalId,
        goal.id,
      );
      expect(
        (await app.tasksRepository.getById(task.id))!.projectId,
        project.id,
      );
      expect(
        (await app.tasksRepository.getById(child.id))!.parentTaskId,
        task.id,
      );
      expect(
        ProjectTree(
          await app.projectsRepository.getAllProjects(),
          await app.tasksRepository.getAllTasks(),
        ).progress(project.id).total,
        4,
      );
      expect(model.canConnectCanvasCards(child.id, task.id), isFalse);
      await model.addCanvasEntity(descendant.id, const Offset(1700, 0));
      // The board cannot see the intermediate task; SQLite must reject the cycle.
      expect(model.canConnectCanvasCards(descendant.id, task.id), isTrue);
      await expectLater(
        model.connectCanvasCards(descendant.id, task.id),
        throwsA(isA<StorageException>()),
      );
      expect(
        (await app.tasksRepository.getById(task.id))!.parentTaskId,
        isNull,
      );
      expect(model.nodeById(task.id)?.parentId, project.id);
      await model.connectCanvasCards(other.id, child.id);
      final moved = (await app.tasksRepository.getById(child.id))!;
      expect(moved.parentTaskId, isNull);
      expect(moved.projectId, other.id);
      await model.disconnectionsFor(child.id).single.apply();
      final detached = (await app.tasksRepository.getById(child.id))!;
      expect(detached.parentTaskId, isNull);
      expect(detached.projectId, isNull);
      await model.dispose();
      final reopened = await pulse.openCanvas(board);
      addTearDown(reopened.dispose);
      expect(reopened.nodeById(task.id)?.parentId, project.id);
      expect(reopened.nodeById(child.id)?.parentId, isNull);
    },
  );

  test(
    'removing a stale canvas arrow preserves the current database parent',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final first = Project.create(name: 'First');
      final second = Project.create(name: 'Second');
      final task = Task.blank().copyWith(projectId: Wrapped(first.id));
      await app.projectsRepository.addProject(first);
      await app.projectsRepository.addProject(second);
      await app.tasksRepository.addTask(task);
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(title: 'Stale arrow');
      final model = await pulse.openCanvas(board);
      addTearDown(model.dispose);
      await model.addCanvasEntity(first.id, Offset.zero);
      await model.extendCanvasBranch(first.id);
      final updated = model.graphStream.firstWhere(
        (_) => model.canvasEntityData(task.id)?.parentId == second.id,
      );
      await app.tasksRepository.updateTask(
        (await app.tasksRepository.getById(
          task.id,
        ))!.copyWith(projectId: Wrapped(second.id)),
      );
      await updated.timeout(const Duration(seconds: 5));
      expect(model.nodeById(task.id)?.parentId, first.id);
      await model.disconnectionsFor(task.id).single.apply();
      expect(
        (await app.tasksRepository.getById(task.id))!.projectId,
        second.id,
      );
      expect(model.nodeById(task.id)?.parentId, isNull);
    },
  );

  test(
    'project arrows move live subprojects and reject cycles through hidden projects',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final repository = app.projectsRepository;
      final first = Project.create(name: 'First');
      final second = Project.create(name: 'Second');
      final child = Project.create(
        name: 'Child',
        description: 'Keep this description',
      );
      final hidden = Project.create(name: 'Hidden', parentProjectId: child.id);
      final cycleCandidate = Project.create(
        name: 'Visible descendant',
        parentProjectId: hidden.id,
      );
      for (final project in [first, second, child, hidden, cycleCandidate]) {
        await repository.addProject(project);
      }
      final task = Task.blank().copyWith(projectId: Wrapped(child.id));
      await app.tasksRepository.addTask(task);
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(title: 'Projects');
      final model = await pulse.openCanvas(board);
      addTearDown(model.dispose);
      for (final (index, project) in [
        first,
        second,
        child,
        cycleCandidate,
      ].indexed) {
        await model.addCanvasEntity(project.id, Offset(index * 280.0, 0));
      }
      final state = app.projectViewModel.state
          .where((state) => state is ProjectsLoaded)
          .cast<ProjectsLoaded>()
          .firstWhere(
            (state) => state.projects.any(
              (project) =>
                  project.id == child.id &&
                  project.parentProejectId == first.id,
            ),
          );
      await model.connectCanvasCards(first.id, child.id);
      final visible = await state.timeout(const Duration(seconds: 5));
      expect(
        ProjectTree(visible.projects, [task]).branchTasks(first.id).single.id,
        task.id,
      );
      expect(model.nodeById(child.id)?.parentId, first.id);

      // The existing board edge can be applied again if it is only local or stale.
      final changed = model.graphStream.firstWhere(
        (_) => model.canvasEntityData(child.id)?.parentId == second.id,
      );
      await repository.setProjectParent(child.id, second.id);
      await changed.timeout(const Duration(seconds: 5));
      expect(model.canConnectCanvasCards(first.id, child.id), isTrue);
      await model.connectCanvasCards(first.id, child.id);
      expect(
        (await repository.getProjectById(child.id))?.parentProejectId,
        first.id,
      );

      await model.connectCanvasCards(second.id, child.id);
      expect(
        (await repository.getProjectById(child.id))?.parentProejectId,
        second.id,
      );
      expect(
        (await repository.getProjectById(child.id))?.description,
        child.description,
      );
      expect(model.canConnectCanvasCards(cycleCandidate.id, child.id), isTrue);
      await expectLater(
        model.connectCanvasCards(cycleCandidate.id, child.id),
        throwsStateError,
      );
      expect(
        (await repository.getProjectById(child.id))?.parentProejectId,
        second.id,
      );
      expect(model.nodeById(child.id)?.parentId, second.id);

      await model.dispose();
      final reopened = await pulse.openCanvas(board);
      addTearDown(reopened.dispose);
      expect(reopened.nodeById(child.id)?.parentId, second.id);
      await reopened.disconnectionsFor(child.id).single.apply();
      expect(
        (await repository.getProjectById(child.id))?.parentProejectId,
        isNull,
      );
      expect(reopened.nodeById(child.id)?.parentId, isNull);
    },
  );

  test(
    'frames survive reopening as native groups and dissolve safely',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final pulse = app.pulseScreenViewModel;
      final task = Task.blank().copyWith(title: 'Задача в группе');
      await app.tasksRepository.addTask(task);
      final board = await pulse.createCanvas(title: 'Рамки');
      final model = await pulse.openCanvas(board);
      await model.addCanvasEntity(task.id, const Offset(-200, 30));
      await model.createNote(position: const Offset(60, 130));
      final note = model.notes.single.id;

      // An empty frame inside the new group moves with its parent.
      await model.createCanvasFrame(const Offset(-210, -20));
      final inner = model.canvasFrames.value.single;
      await model.groupCanvasSelection(
        GraphSelection(nodeIds: [task.id], noteIds: [note]),
      );
      final frame = model.canvasFrames.value.first;
      await model.renameCanvasFrame(frame.id, 'План');
      final drag = model.startCanvasFrameDrag(frame.id)!;
      const delta = Offset(-80, 24);
      drag.move(delta);
      drag.end();
      final resize = model.startCanvasFrameDrag(
        frame.id,
        resizeEdge: Alignment.topLeft,
      )!;
      const resizeDelta = Offset(-36, -18);
      resize.move(resizeDelta);
      resize.end();
      final snapshot = await model.snapshotCanvas();
      final nodes = snapshot['nodes'] as List;
      expect(nodes.first, containsPair('type', 'group'));
      expect(nodes.first, containsPair('label', 'План'));
      await model.dispose();
      await pulse.reloadCanvases();
      expect(pulse.canvases.single.cardCount, 2);

      final reopened = await pulse.openCanvas(board);
      expect(reopened.canvasFrames.value.first.label, 'План');
      expect(
        reopened.canvasFrames.value.first.bounds,
        Rect.fromPoints(
          frame.bounds.topLeft + delta + resizeDelta,
          frame.bounds.bottomRight + delta,
        ),
      );
      expect(
        reopened.canvasFrames.value.last.bounds,
        inner.bounds.shift(delta),
      );
      expect(reopened.graph.single.position, const Offset(-280, 54));
      expect(reopened.notes.single.position, const Offset(-20, 154));
      await reopened.removeCanvasFrame(frame.id);
      final dissolved = await reopened.snapshotCanvas();
      expect((dissolved['nodes'] as List).map((node) => node['id']), [
        inner.id,
        'pulse:${task.id}',
        'note:$note',
      ]);
      expect(reopened.graph.single.id, task.id);
      expect(reopened.notes.single.id, note);
      await reopened.dispose();
    },
  );

  test(
    'moved cards keep their positions across frame drags and resizes',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final inside = Task.blank().copyWith(title: 'Inside');
      final outside = Task.blank().copyWith(title: 'Outside');
      await app.tasksRepository.addTask(inside);
      await app.tasksRepository.addTask(outside);
      final pulse = app.pulseScreenViewModel;
      final canvas = await pulse.createCanvas(title: 'Moved cards');
      final model = await pulse.openCanvas(canvas);
      await model.addCanvasEntity(inside.id, const Offset(50, 70));
      await model.addCanvasEntity(outside.id, const Offset(700, 70));
      await model.createCanvasFrame(Offset.zero);
      await model.createNote(position: const Offset(50, 380));
      await model.flush();
      final frame = model.canvasFrames.value.single;
      final note = model.notes.single;
      model.moveNode(inside.id, 100, 90);
      model.commitMove(inside.id, 120, 95);
      model.commitMove(outside.id, 900, 145);
      final drag = model.startCanvasFrameDrag(frame.id)!;
      drag.move(const Offset(60, -25));
      drag.end();
      Offset position(String id) =>
          model.graph.singleWhere((node) => node.id == id).position;
      expect(position(inside.id), const Offset(180, 70));
      expect(position(outside.id), const Offset(900, 145));
      model.commitNoteResize(note.id, 320, 240, position: note.position);
      final resize = model.startCanvasFrameDrag(
        frame.id,
        resizeEdge: Alignment.topLeft,
      )!;
      resize.move(const Offset(-35, -20));
      resize.end();
      expect(position(inside.id), const Offset(180, 70));
      expect(position(outside.id), const Offset(900, 145));
      await model.dispose();
      final reopened = await pulse.openCanvas(canvas);
      expect(
        reopened.graph.singleWhere((node) => node.id == inside.id).position,
        const Offset(180, 70),
      );
      expect(
        reopened.graph.singleWhere((node) => node.id == outside.id).position,
        const Offset(900, 145),
      );
      expect(reopened.notes.single.position, note.position);
      expect(reopened.notes.single.size, const Size(320, 240));
      await reopened.dispose();
    },
  );

  test(
    'canvases keep explicit membership, local links and live task data',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final pulse = app.pulseScreenViewModel;
      final sphere = Sphere.create(name: 'Сфера');
      final goal = Goal.create(name: 'Цель', sphereId: sphere.id);
      final project = Project.create(name: 'Проект', goalId: goal.id);
      final selected = Task.blank().copyWith(
        title: 'Выбранная',
        projectId: Wrapped(project.id),
      );
      final omitted = Task.blank().copyWith(
        title: 'Пропущенная',
        projectId: Wrapped(project.id),
      );
      await app.spheresRepository.addSphere(sphere);
      await app.goalsRepository.addGoal(goal);
      await app.projectsRepository.addProject(project);
      await app.tasksRepository.addTask(selected);
      await app.tasksRepository.addTask(omitted);
      expect(pulse.canvases, isEmpty);

      final board = await pulse.createCanvas(
        title: '  План  ',
        sourceId: project.id,
        selectedIds: {project.id, selected.id, sphere.id},
      );
      expect(board.id, isNot(project.id));
      expect(board.title, 'План');
      expect(board.cardCount, 2);
      final model = await pulse.openCanvas(board);
      expect(model.graph.map((card) => card.id), [project.id, selected.id]);
      expect(model.nodeById(selected.id)?.parentId, project.id);
      expect(
        model.availableCanvasEntities.map((entity) => entity.id),
        containsAll([sphere.id, goal.id, omitted.id]),
      );

      final statusChanged = model.graphStream.firstWhere(
        (_) => model.nodeById(selected.id)?.taskStatus == TaskStatus.done,
      );
      await app.tasksRepository.setTaskStatus(selected.id, TaskStatus.done);
      await statusChanged.timeout(const Duration(seconds: 5));
      final newer = Task.blank().copyWith(
        title: 'Новая задача',
        projectId: Wrapped(project.id),
      );
      await app.tasksRepository.addTask(newer);
      await model.graphStream
          .firstWhere(
            (_) => model.availableCanvasEntities.any(
              (node) => node.id == newer.id,
            ),
          )
          .timeout(const Duration(seconds: 5));
      expect(model.nodeById(newer.id), isNull);

      await model.addCanvasEntity(sphere.id, const Offset(700, 500));
      expect(model.canConnectCanvasCards(sphere.id, selected.id), isFalse);
      await model.connectCanvasCards(sphere.id, selected.id);
      expect(model.nodeById(selected.id)?.parentId, project.id);
      expect(
        (await app.tasksRepository.getById(selected.id))?.projectId,
        project.id,
      );
      await model.removeCanvasSelection([project.id], const []);
      expect(
        (await app.projectsRepository.getAllProjects()).single.id,
        project.id,
      );
      await model.dispose();
      await pulse.reloadCanvases();

      final reopened = await pulse.openCanvas(pulse.canvases.single);
      expect(reopened.nodeById(selected.id)?.parentId, isNull);
      expect(
        reopened.graph.singleWhere((node) => node.id == sphere.id).position,
        const Offset(700, 500),
      );
      expect(reopened.nodeById(project.id), isNull);
      await reopened.dispose();
    },
  );

  test('extending a branch adds descendants and preserves the board', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final sphere = Sphere.create(name: 'Сфера');
    final goal = Goal.create(name: 'Цель', sphereId: sphere.id);
    final project = Project.create(name: 'Проект', goalId: goal.id);
    final nested = Project.create(
      name: 'Подпроект',
      parentProjectId: project.id,
    );
    final task = Task.blank().copyWith(
      title: 'Задача',
      projectId: Wrapped(nested.id),
    );
    final child = Task.blank().copyWith(
      title: 'Подзадача',
      parentTaskId: Wrapped(task.id),
    );
    final next = Task.blank().copyWith(
      title: 'Следующая задача',
      projectId: Wrapped(nested.id),
      predecessorTaskIds: [task.id],
    );
    final standalone = Project.create(name: 'Отдельный проект');

    await app.spheresRepository.addSphere(sphere);
    await app.goalsRepository.addGoal(goal);
    for (final item in [project, nested, standalone]) {
      await app.projectsRepository.addProject(item);
    }
    for (final item in [task, child, next]) {
      await app.tasksRepository.addTask(item);
    }
    final pulse = app.pulseScreenViewModel;
    final board = await pulse.createCanvas(title: 'Достроить дерево');
    final model = await pulse.openCanvas(board);
    final originalPositions = {
      goal.id: const Offset(-500, -100),
      task.id: const Offset(620, -90),
      next.id: const Offset(620, 150),
      standalone.id: const Offset(300, 150),
    };
    for (final entry in originalPositions.entries) {
      await model.addCanvasEntity(entry.key, entry.value);
    }
    await model.connectCanvasCards(standalone.id, next.id);
    await model.createNote(position: const Offset(-252, -200));
    final note = model.notes.single;

    expect(await model.extendCanvasBranch(task.id), isTrue);
    expect(model.nodeById(child.id)?.parentId, task.id);
    expect(model.nodeById(project.id), isNull);

    expect(await model.extendCanvasBranch(goal.id), isTrue);
    expect(await model.extendCanvasBranch(goal.id), isFalse);
    final cards = {for (final node in model.graph) node.id: node};
    expect(
      cards.keys,
      unorderedEquals([
        goal.id,
        project.id,
        nested.id,
        task.id,
        child.id,
        next.id,
        standalone.id,
      ]),
    );
    expect(cards[project.id]?.parentId, goal.id);
    expect(cards[nested.id]?.parentId, project.id);
    expect(cards[task.id]?.parentId, nested.id);
    expect(cards[next.id]?.parentId, standalone.id);
    expect(cards[next.id]?.predecessorIds, [task.id]);
    for (final entry in originalPositions.entries) {
      expect(cards[entry.key]?.position, entry.value);
    }
    final placed = cards[project.id]!;
    expect(placed.position.dx, greaterThan(cards[goal.id]!.position.dx));
    expect(
      (placed.position & placed.size).overlaps(note.position & note.size),
      isFalse,
    );
    await model.dispose();

    final reopened = await pulse.openCanvas(board);
    expect(reopened.nodeById(nested.id)?.parentId, project.id);
    expect(reopened.nodeById(child.id)?.parentId, task.id);
    expect(
      reopened.graph.singleWhere((node) => node.id == next.id).predecessorIds,
      [task.id],
    );
    expect(await reopened.extendCanvasBranch(goal.id), isFalse);
    await reopened.dispose();
  });

  test('a board without entities saves stickers and can be reopened', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final pulse = app.pulseScreenViewModel;
    final board = await pulse.createCanvas(title: 'Свободная доска');
    expect(board.sourceId, isNull);
    final first = await pulse.openCanvas(board);
    expect(first.graph, isEmpty);
    await first.createNoteWithText(title: 'Заметка', text: 'Текст');
    await first.dispose();
    await pulse.reloadCanvases();
    expect(pulse.canvases.single.cardCount, 1);
    final reopened = await pulse.openCanvas(pulse.canvases.single);
    expect(reopened.notes.single.text, 'Заметка\n\nТекст');
    await reopened.removeCanvasSelection(const [], [reopened.notes.single.id]);
    await reopened.dispose();
    await pulse.reloadCanvases();
    expect(pulse.canvases.single.cardCount, 0);
  });

  test('deleted legacy board is not recreated from its saved layout', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final pulse = app.pulseScreenViewModel;
    final sphere = Sphere.create(name: 'Прежняя сфера');
    await app.spheresRepository.addSphere(sphere);
    await app.graphPositionsRepository.savePositions(sphere.id, {
      sphere.id: const GraphPoint(300, 400),
    });
    await pulse.retryCanvasCatalog();
    final board = pulse.canvases.single;
    expect(board.id, sphere.id);

    final open = await pulse.openCanvas(board);
    await expectLater(pulse.deleteCanvas(board), throwsStateError);
    await open.dispose();
    await pulse.deleteCanvas(board);

    await pulse.retryCanvasCatalog();
    expect(pulse.canvases, isEmpty);
    expect(await app.spheresRepository.getSphere(sphere.id), isNotNull);
    await expectLater(pulse.openCanvas(board), throwsStateError);
  });

  test(
    'an open board stops accepting writes after synchronized deletion',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(
        title: 'Канвас на двух устройствах',
      );
      final open = await pulse.openCanvas(board);
      final session = await app.graphStorageRepository.openCatalogCanvas(
        board.id,
      );
      await session.delete(expected: await session.read());

      await pulse.refreshSyncedCanvas({board.id});
      expect(open.canvasDeleted.value, isTrue);
      expect(pulse.canvases, isEmpty);
      await expectLater(open.createNote(), throwsStateError);
      await pulse.flushGraphs();
      await open.dispose();
      expect(await session.read(), isNull);
    },
  );

  test('sphere deletion detaches goals and preserves a legacy board', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final pulse = app.pulseScreenViewModel;
    final sphere = Sphere.create(name: 'Прежняя сфера');
    final goal = Goal.create(name: 'Сохранённая цель', sphereId: sphere.id);
    final project = Project.create(name: 'Сохранённый проект', goalId: goal.id);
    final task = Task.blank().copyWith(projectId: Wrapped(project.id));
    await app.spheresRepository.addSphere(sphere);
    await app.goalsRepository.addGoal(goal);
    await app.projectsRepository.addProject(project);
    await app.tasksRepository.addTask(task);
    final session = await app.graphStorageRepository.openCatalogCanvas(
      sphere.id,
    );
    await session.write('{"nodes": [], "edges": []}', expected: null);
    await pulse.spheresStream.firstWhere((items) => items.isNotEmpty);
    await pulse.reloadCanvases();

    await pulse.deleteSphere(sphere);
    await pulse.reloadCanvases();
    expect(await app.spheresRepository.getSphere(sphere.id), isNull);
    expect((await app.goalsRepository.getGoal(goal.id))?.sphereId, isEmpty);
    expect(
      (await app.projectsRepository.getAllProjects()).single.goalId,
      goal.id,
    );
    expect((await app.tasksRepository.getById(task.id))?.projectId, project.id);
    expect(pulse.canvases.single.title, sphere.name);
  });

  testWidgets('Pulse confirms deletion of a board and a sphere separately', (
    tester,
  ) async {
    final sphere = Sphere.create(name: 'Сфера для удаления');
    final app = (await tester.runAsync(() async {
      final container = await createTestApp(enableObsidian: false);
      final pulse = container.pulseScreenViewModel;
      await container.spheresRepository.addSphere(sphere);
      await pulse.createCanvas(title: 'Доска для удаления');
      await pulse.createCanvas(
        title: 'Сохранённый канвас',
        sourceId: sphere.id,
        selectedIds: {sphere.id},
      );
      await pulse.spheresStream.firstWhere((items) => items.isNotEmpty);
      return container;
    }))!;
    final pulse = app.pulseScreenViewModel;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Expanded(child: CanvasesPanel(model: pulse)),
              Expanded(
                child: SpheresPanel(
                  viewModel: pulse,
                  onCreate: () {},
                  onOpenSphere: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> openDeletion(Finder tile, String tooltip, String name) async {
      await tester.tap(
        find.descendant(of: tile, matching: find.byTooltip(tooltip)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    Future<void> confirmDeletion(Finder tile) async {
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      for (
        var attempt = 0;
        attempt < 30 && tile.evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(tile, findsNothing);
    }

    final target = pulse.canvases.singleWhere(
      (board) => board.sourceId == null,
    );
    final tile = find.byKey(ValueKey('canvas:${target.id}'));
    final sphereTile = find.byKey(ValueKey(sphere.id));
    await openDeletion(tile, 'Действия канваса', 'Удалить канвас');
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(tile, findsOneWidget);

    await openDeletion(tile, 'Действия канваса', 'Удалить канвас');
    await confirmDeletion(tile);
    expect(sphereTile, findsOneWidget);

    await openDeletion(sphereTile, 'Действия сферы', 'Удалить сферу');
    await confirmDeletion(sphereTile);
    expect(find.text('Сохранённый канвас'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  test(
    'canvases preserve coordinates beyond both sides of the old bounds',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final pulse = app.pulseScreenViewModel;
      final task = Task.blank().copyWith(title: 'Дальняя задача');
      await app.tasksRepository.addTask(task);
      final board = await pulse.createCanvas(title: 'Свободное пространство');
      final model = await pulse.openCanvas(board);
      await model.addCanvasEntity(task.id, const Offset(-18000, -9000));
      await model.createNoteWithText(
        title: '',
        text: 'Стикер далеко справа',
        position: const Offset(32000, 17000),
      );
      expect(model.graph.single.position, const Offset(-18000, -9000));
      expect(model.notes.single.position, const Offset(32000, 17000));

      model.commitMove(task.id, 26000, -11000);
      model.commitNoteMove(model.notes.single.id, -14000, 22000);
      await model.dispose();
      await pulse.reloadCanvases();

      final reopened = await pulse.openCanvas(pulse.canvases.single);
      expect(reopened.graph.single.position, const Offset(26000, -11000));
      expect(reopened.notes.single.position, const Offset(-14000, 22000));
      await reopened.dispose();
    },
  );

  testWidgets('Pulse panel creates a canvas with selected branches', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(380, 840);
    addTearDown(tester.view.reset);
    final project = Project.create(name: 'Проект для импорта');
    final excluded = Task.blank().copyWith(
      title: 'Убрать из импорта',
      projectId: Wrapped(project.id),
    );
    final app = (await tester.runAsync(() async {
      final container = await createTestApp(enableObsidian: false);
      await container.projectsRepository.addProject(project);
      await container.tasksRepository.addTask(excluded);
      return container;
    }))!;
    final pulse = app.pulseScreenViewModel;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(body: CanvasesPanel(model: pulse)),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('canvas-create')));
    await tester.pumpAndSettle();
    final name = find.byKey(const ValueKey('canvas-name'));
    await tester.enterText(name, 'Импорт из проекта');
    Future<void> waitFor(Finder finder) async {
      for (var attempt = 0; attempt < 30; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (finder.evaluate().isNotEmpty) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      expect(finder, findsOneWidget);
    }

    await tester.runAsync(() => tester.tap(find.text('Из структуры')));
    final source = find.text('Сфера, цель или проект');
    await waitFor(source);
    await tester.tap(source);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Проект · ${project.name}').last);
    await tester.pumpAndSettle();
    final checkbox = find.byKey(ValueKey('canvas-include:${excluded.id}'));
    await tester.ensureVisible(checkbox);
    await tester.pumpAndSettle();
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(find.text('Будет добавлено: 1 карточка'), findsOneWidget);
    await tester.runAsync(() => tester.tap(find.text('Создать канвас')));
    final addCard = find.byTooltip('Добавить карточку');
    await waitFor(addCard);
    await tester.pumpAndSettle();
    final board = pulse.canvases.single;
    expect(board.title, 'Импорт из проекта');
    expect(board.cardCount, 1);
    expect(addCard, findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });
}
