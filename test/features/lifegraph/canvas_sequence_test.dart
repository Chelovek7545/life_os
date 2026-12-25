import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:goals_api/goals_api.dart';
import 'package:graph_api/graph_api.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('goal chains are independent per canvas and survive reload', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final model = app.pulseScreenViewModel;
    final goals = [
      for (final name in ['First', 'Shared', 'Last', 'Alternative'])
        Goal.create(name: name, sphereId: ''),
    ];
    for (final goal in goals) {
      await app.goalsRepository.addGoal(goal);
    }
    final [first, shared, last, alternative] = goals.map((g) => g.id).toList();
    final project = Project.create(name: 'Work', goalId: shared);
    await app.projectsRepository.addProject(project);
    for (final status in [TaskStatus.done, TaskStatus.inProgress]) {
      await app.tasksRepository.addTask(
        Task.blank().copyWith(
          title: status.name,
          projectId: Wrapped(project.id),
          status: status,
        ),
      );
    }
    final a = await model.createCanvas(title: 'A');
    final b = await model.createCanvas(title: 'B');
    Future<void> connect(LifeGraphViewModel graph, String from, String to) =>
        graph.connectCanvasCards(from, to, linkType: GraphLinkType.sequence);
    final graphA = await model.openCanvas(a);
    for (final (index, id) in [first, shared, last, alternative].indexed) {
      await graphA.addCanvasEntity(id, Offset(index * 300, 0));
    }
    expect(graphA.canvasLinkTypes(first, shared), {GraphLinkType.sequence});
    await connect(graphA, first, shared);
    await connect(graphA, shared, last);
    await connect(graphA, shared, alternative);
    expect(graphA.taskProgressFor(shared), (total: 2, completed: 1));
    expect(
      graphA.canConnectCanvasCards(
        last,
        first,
        linkType: GraphLinkType.sequence,
      ),
      isFalse,
    );
    expect(
      graphA.canConnectCanvasCards(
        first,
        shared,
        linkType: GraphLinkType.sequence,
      ),
      isFalse,
    );
    await graphA.dispose();
    final graphB = await model.openCanvas(b);
    for (final (index, id) in [shared, first, last].indexed) {
      await graphB.addCanvasEntity(id, Offset(index * 300, 0));
    }
    // The reverse direction on B does not form a cycle with A.
    await connect(graphB, shared, first);
    await connect(graphB, first, last);
    expect(graphB.taskProgressFor(shared), (total: 2, completed: 1));
    await graphB.dispose();

    await model.reloadCanvases();
    List<CanvasGoalChain> chains() => CanvasGoalChain.collect(
      model.canvases,
      goals.map((goal) => goal.id).toSet(),
    );
    final chainA = chains().singleWhere((c) => c.canvas.id == a.id);
    final chainB = chains().singleWhere((c) => c.canvas.id == b.id);
    expect(chainA.goalIds, [first, shared, last, alternative]);
    expect(chainA.hasBranches, isTrue);
    expect(chainA.predecessors[alternative], {shared});
    expect(chainB.goalIds, [shared, first, last]);
    expect(chainB.hasBranches, isFalse);
    await model.renameGoalChain(chainB, 'Different scenario');
    await model.reloadCanvases();
    expect(
      chains().singleWhere((c) => c.canvas.id == b.id).savedTitle,
      'Different scenario',
    );
    expect(chains().singleWhere((c) => c.canvas.id == a.id).savedTitle, isNull);

    final reopened = await model.openCanvas(a);
    expect(reopened.nodeById(shared)!.parentId, isNull);
    expect(reopened.graph.singleWhere((n) => n.id == shared).predecessorIds, [
      first,
    ]);
    await reopened
        .disconnectionsFor(shared)
        .singleWhere((option) => option.link.source.id == first)
        .apply();
    await reopened.removeCanvasSelection([alternative], []);
    await reopened.dispose();
    await model.reloadCanvases();
    expect(chains().singleWhere((c) => c.canvas.id == a.id).goalIds, [
      shared,
      last,
    ]);
    expect(chains().singleWhere((c) => c.canvas.id == b.id).goalIds, [
      shared,
      first,
      last,
    ]);
    expect((await app.goalsRepository.getGoal(shared))!.sphereId, isEmpty);
  });

  test(
    'sequence links persist in tasks and canvas, preserve parents and reject cycles',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final project = Project.create(name: 'Проект');
      await app.projectsRepository.addProject(project);
      final source = Task.blank().copyWith(title: 'Первая');
      final other = Task.blank().copyWith(title: 'Другая');
      final target = Task.blank().copyWith(
        title: 'Следующая',
        projectId: Wrapped(project.id),
      );
      for (final task in [source, other, target]) {
        await app.tasksRepository.addTask(task);
      }
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Последовательности',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      for (final (i, task) in [source, other, target].indexed) {
        await model.addCanvasEntity(task.id, Offset(i * 300, -100));
      }
      final positions = {
        for (final node in model.graph) node.id: node.position,
      };
      expect(
        model.canvasLinkTypes(source.id, target.id),
        contains(GraphLinkType.sequence),
      );
      expect(
        model.canConnectCanvasCards(
          project.id,
          target.id,
          linkType: GraphLinkType.sequence,
        ),
        isFalse,
      );
      await model.connectCanvasCards(
        source.id,
        target.id,
        linkType: GraphLinkType.sequence,
      );
      await model.connectCanvasCards(
        other.id,
        target.id,
        linkType: GraphLinkType.sequence,
      );
      await model.flush();
      final stored = (await app.tasksRepository.getById(target.id))!;
      expect(stored.projectId, project.id);
      expect(stored.parentTaskId, isNull);
      expect(stored.predecessorTaskIds, unorderedEquals([source.id, other.id]));
      expect(
        model.graph.singleWhere((e) => e.id == target.id).predecessorIds,
        unorderedEquals([source.id, other.id]),
      );
      expect(
        model.canConnectCanvasCards(
          target.id,
          source.id,
          linkType: GraphLinkType.sequence,
        ),
        isFalse,
      );
      await model.connectCanvasCards(
        target.id,
        source.id,
        linkType: GraphLinkType.sequence,
      );
      expect(
        (await app.tasksRepository.getById(source.id))!.predecessorTaskIds,
        isEmpty,
      );
      final detach = model
          .disconnectionsFor(target.id)
          .singleWhere(
            (e) =>
                e.link.linkType == GraphLinkType.sequence &&
                e.link.source.id == source.id,
          );
      await detach.apply();
      await model.flush();
      expect(
        (await app.tasksRepository.getById(target.id))!.predecessorTaskIds,
        [other.id],
      );
      for (final node in model.graph) {
        expect(node.position, positions[node.id]);
      }
      await model.dispose();
      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(
        reopened.graph.singleWhere((e) => e.id == target.id).predecessorIds,
        [other.id],
      );
      final session = await app.pulseScreenViewModel.canvasStore!
          .openCatalogCanvas(board.id);
      final document =
          jsonDecode((await session.read())!) as Map<String, dynamic>;
      expect((document['edges'] as List).single['pulse']['kind'], 'sequence');
      await reopened.dispose();
    },
  );

  test(
    'sequence validation includes off-board tasks and supports subtasks',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final parent = Task.blank().copyWith(title: 'Родитель');
      final source = Task.blank().copyWith(title: 'Начало');
      final hidden = Task.blank().copyWith(
        title: 'Вне доски',
        predecessorTaskIds: [source.id],
      );
      final target = Task.blank().copyWith(
        title: 'Конец',
        predecessorTaskIds: [hidden.id],
      );
      final child = Task.blank().copyWith(
        title: 'Подзадача',
        parentTaskId: Wrapped(parent.id),
      );
      for (final task in [parent, source, hidden, target, child]) {
        await app.tasksRepository.addTask(task);
      }
      final board = await app.pulseScreenViewModel.createCanvas(title: 'Связи');
      final model = await app.pulseScreenViewModel.openCanvas(board);
      for (final (i, task) in [source, target, child].indexed) {
        await model.addCanvasEntity(task.id, Offset(i * 300, 100));
      }
      expect(model.nodeById(hidden.id), isNull);
      expect(model.nodeById(child.id)!.kind, 'subTask');
      expect(
        model.canConnectCanvasCards(
          target.id,
          source.id,
          linkType: GraphLinkType.sequence,
        ),
        isFalse,
      );
      await model.connectCanvasCards(
        child.id,
        target.id,
        linkType: GraphLinkType.sequence,
      );
      await model.connectCanvasCards(
        source.id,
        child.id,
        linkType: GraphLinkType.sequence,
      );
      expect(
        (await app.tasksRepository.getById(target.id))!.predecessorTaskIds,
        unorderedEquals([hidden.id, child.id]),
      );
      final storedChild = (await app.tasksRepository.getById(child.id))!;
      expect(storedChild.predecessorTaskIds, [source.id]);
      expect(storedChild.parentTaskId, parent.id);
      await model.dispose();
    },
  );

  for (final types in [
    {GraphLinkType.hierarchy},
    {GraphLinkType.sequence},
    {GraphLinkType.hierarchy, GraphLinkType.sequence},
  ]) {
    test('extension follows only selected link types: $types', () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final source = Task.blank().copyWith(title: 'Начало');
      final child = Task.blank().copyWith(
        title: 'Дочерняя',
        parentTaskId: Wrapped(source.id),
      );
      final next = Task.blank().copyWith(
        title: 'Следующая',
        predecessorTaskIds: [source.id],
      );
      final last = Task.blank().copyWith(
        title: 'Последняя',
        predecessorTaskIds: [next.id],
      );
      final nextChild = Task.blank().copyWith(
        title: 'Дочерняя следующей',
        parentTaskId: Wrapped(next.id),
      );
      for (final task in [source, child, next, last, nextChild]) {
        await app.tasksRepository.addTask(task);
      }
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Типы достройки',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.addCanvasEntity(source.id, const Offset(-500, -100));
      await model.createNote(position: const Offset(-260, -200));
      expect(
        await model.extendCanvasBranch(source.id, linkTypes: types),
        isTrue,
      );
      expect(
        await model.extendCanvasBranch(source.id, linkTypes: types),
        isFalse,
      );
      final hierarchy = types.contains(GraphLinkType.hierarchy);
      final sequence = types.contains(GraphLinkType.sequence);
      expect(
        model.graph.map((e) => e.id),
        unorderedEquals([
          source.id,
          if (hierarchy) child.id,
          if (sequence) ...[next.id, last.id],
          if (hierarchy && sequence) nextChild.id,
        ]),
      );
      expect(
        model.graph.singleWhere((e) => e.id == source.id).position,
        const Offset(-500, -100),
      );
      if (sequence) {
        final a = model.graph.singleWhere((e) => e.id == source.id);
        final b = model.graph.singleWhere((e) => e.id == next.id);
        expect(b.predecessorIds, [source.id]);
        expect(b.position.dx, greaterThan(a.position.dx));
        expect((a.position & a.size).overlaps(b.position & b.size), isFalse);
      }
      for (final node in model.graph) {
        expect(
          (node.position & node.size).overlaps(
            model.notes.single.position & model.notes.single.size,
          ),
          isFalse,
        );
        if (!hierarchy) expect(node.parentId, isNull);
        if (!sequence) expect(node.predecessorIds, isEmpty);
      }
      await model.dispose();
      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      if (sequence) {
        expect(
          reopened.graph.singleWhere((e) => e.id == last.id).predecessorIds,
          [next.id],
        );
      }
      if (hierarchy) expect(reopened.nodeById(child.id)!.parentId, source.id);
      await reopened.dispose();
    });
  }

  test(
    'sequence support is opt-in and does not reuse hierarchy permissions',
    () async {
      final commands = GraphCommandRegistry();
      addTearDown(commands.dispose);
      var writes = 0;
      commands.register('sample', [
        GraphNodeCommands(
          kind: 'item',
          attachParentKinds: {'folder'},
          sequenceParentKinds: {'item'},
          attach: (request) async {
            writes++;
            return request.id;
          },
        ),
      ]);
      expect(commands.canAttachSequence('item', 'item'), isTrue);
      expect(commands.canAttachSequence('item', 'folder'), isFalse);
      expect(commands.canAttach('item', 'item'), isFalse);
      await expectLater(
        commands.attach(
          GraphAttachRequest(
            scope: const GraphScope(rootId: 'c', rootKind: 'canvas'),
            parent: GraphNodeData(
              id: 'f',
              kind: 'folder',
              title: 'Folder',
              color: '#ffffff',
            ),
            kind: 'item',
            id: 'to',
            linkType: GraphLinkType.sequence,
          ),
        ),
        throwsUnsupportedError,
      );
      expect(writes, 0);
    },
  );
}
