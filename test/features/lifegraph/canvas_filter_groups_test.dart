import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/features/settings/settings_service.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:path/path.dart' as p;
import 'package:tasks_api/tasks_api.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late GraphStorageTarget previous;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('pulse_filter_groups_');
    previous = SettingsService.graphStorageTarget.value;
    SettingsService.graphStorageTarget.value = GraphStorageTarget(
      mode: GraphStorageMode.local,
      localPath: p.join(temporary.path, 'Pulse'),
    );
  });
  tearDown(() async {
    SettingsService.graphStorageTarget.value = previous;
    final actual = await temporary.resolveSymbolicLinks();
    final tempRoot = await Directory.systemTemp.resolveSymbolicLinks();
    if (!p.isWithin(tempRoot, actual)) {
      throw StateError('Invalid test directory');
    }
    await temporary.delete(recursive: true);
  });

  test(
    'mixed groups and visibility persist without removing cards or geometry',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final task = Task.blank().copyWith(title: 'Исследование');
      final child = Task.blank().copyWith(
        title: 'Дочерняя',
        parentTaskId: Wrapped(task.id),
      );
      for (final item in [task, child]) {
        await app.tasksRepository.addTask(item);
      }
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Группы',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.addCanvasEntity(task.id, const Offset(-300, -100));
      await model.addCanvasEntity(child.id, const Offset(400, 200));
      await model.connectCanvasCards(task.id, child.id);
      final attachment = await model.addAttachment(
        'prices.csv',
        Uint8List.fromList(utf8.encode('Name,Price\nTea,5')),
        const Offset(10, -100),
      );
      await model.createNote(position: const Offset(100, 400));
      final sticky = model.notes
          .singleWhere((note) => note.id != attachment)
          .id;
      final positions = {
        for (final node in model.graph) node.id: node.position,
      };
      final notePositions = {
        for (final note in model.notes) note.id: note.position,
      };
      final group = await model.createCanvasFilterGroup(
        graph.GraphSelection(nodeIds: [task.id], noteIds: [attachment]),
        ' Материалы ',
      );
      final other = await model.createCanvasFilterGroup(
        graph.GraphSelection(nodeIds: [child.id], noteIds: [sticky]),
        'Работа',
      );
      await model.updateCanvasFilterGroup(
        group,
        name: 'Исходники',
        visible: false,
      );
      await model.updateCanvasFilterGroup(other, visible: false);
      expect(model.isCanvasNodeVisible(task.id), isFalse);
      expect(model.isCanvasNoteVisible(attachment), isFalse);
      final exported = await model.snapshotCanvas();
      expect(exported['nodes'] as List, hasLength(4));
      expect(exported['edges'] as List, hasLength(1));
      final saved =
          jsonDecode(await File(model.canvasBoardPath!).readAsString()) as Map;
      expect(saved['pulse']['filterGroups'], hasLength(2));
      expect(saved['pulse']['filterGroups'][0]['name'], 'Исходники');
      expect(saved['pulse']['filterGroups'][0]['noteIds'], [attachment]);
      await model.dispose();

      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(reopened.canvasFilterGroups.map((g) => g.visible), [false, false]);
      expect(reopened.canvasFilterGroups.first.name, 'Исходники');
      expect(reopened.isCanvasNoteVisible(attachment), isFalse);
      expect({
        for (final node in reopened.graph) node.id: node.position,
      }, positions);
      expect({
        for (final note in reopened.notes) note.id: note.position,
      }, notePositions);
      await reopened.showCanvasFilterGroups(cardId: task.id);
      expect(reopened.isCanvasNodeVisible(task.id), isTrue);
      expect(reopened.isCanvasNodeVisible(child.id), isFalse);
      await reopened.removeCanvasFilterGroup(other);
      expect(reopened.isCanvasNoteVisible(sticky), isTrue);
      expect(reopened.notes, hasLength(2));
      await reopened.removeNote(attachment);
      await reopened.removeCanvasSelection([task.id], const []);
      expect(reopened.canvasFilterGroups.single.nodeIds, isEmpty);
      expect(reopened.canvasFilterGroups.single.noteIds, isEmpty);
      expect(await app.tasksRepository.getById(task.id), isNotNull);
      await reopened.dispose();
      final last = await app.pulseScreenViewModel.openCanvas(board);
      expect(last.canvasFilterGroups.single.id, group);
      expect(last.canvasFilterGroups.single.length, 0);
      expect(last.notes.single.id, sticky);
      await last.dispose();
    },
  );

  test(
    'overlapping groups combine and external canvas metadata reloads',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final task = Task.blank().copyWith(title: 'Общая карточка');
      await app.tasksRepository.addTask(task);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Пересечение',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.addCanvasEntity(task.id, Offset.zero);
      await model.createNote(position: const Offset(300, 100));
      await model.createNote(position: const Offset(300, 400));
      final a = await model.createCanvasFilterGroup(
        graph.GraphSelection(
          nodeIds: [task.id],
          noteIds: [model.notes.first.id],
        ),
        'Первая',
      );
      final b = await model.createCanvasFilterGroup(
        graph.GraphSelection(
          nodeIds: [task.id],
          noteIds: [model.notes.last.id],
        ),
        'Вторая',
      );
      await model.updateCanvasFilterGroup(a, visible: false);
      await model.updateCanvasFilterGroup(b, visible: false);
      await model.updateCanvasFilterGroup(a, visible: true);
      expect(model.isCanvasNodeVisible(task.id), isFalse);
      expect(model.isCanvasNoteVisible(model.notes.first.id), isTrue);
      await model.showCanvasFilterGroups(cardId: task.id);
      expect(model.canvasFilterGroups.every((g) => g.visible), isTrue);
      await model.flush();
      final file = File(model.canvasBoardPath!);
      final document =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      document['pulse']['filterGroups'][1]['visible'] = false;
      document['pulse']['filterGroups'][1]['name'] = 'Внешняя правка';
      await file.writeAsString(jsonEncode(document));
      await model.reloadCanvasBoard();
      expect(model.canvasFilterGroups.last.name, 'Внешняя правка');
      expect(model.isCanvasNodeVisible(task.id), isFalse);
      await model.showCanvasFilterGroups();
      expect(model.isCanvasNodeVisible(task.id), isTrue);
      expect(model.canvasFilterGroups.every((g) => g.visible), isTrue);
      await model.dispose();
    },
  );

  test(
    'membership edits preserve hidden state, other groups and saved layout',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final a = Task.blank().copyWith(title: 'Первая');
      final b = Task.blank().copyWith(title: 'Вторая');
    for (final task in [a, b]) {
      await app.tasksRepository.addTask(task);
    }
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Состав групп',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.addCanvasEntity(a.id, const Offset(-300, -100));
      await model.addCanvasEntity(b.id, const Offset(100, 200));
      final attachment = await model.addAttachment(
        'prices.csv',
        Uint8List.fromList(utf8.encode('Name,Price\nTea,5')),
        const Offset(400, 200),
      );
      await model.createNote(position: const Offset(100, 500));
      final sticker = model.notes
          .singleWhere((note) => note.id != attachment)
          .id;
      final group = await model.createCanvasFilterGroup(
        graph.GraphSelection(nodeIds: [a.id], noteIds: [sticker]),
        'Материалы',
      );
      final other = await model.createCanvasFilterGroup(
        graph.GraphSelection(nodeIds: [b.id], noteIds: [attachment]),
        'Другая',
      );
      final positions = {
        for (final node in model.graph) node.id: node.position,
      };
      final notePositions = {
        for (final note in model.notes) note.id: note.position,
      };
      final mixed = graph.GraphSelection(
        nodeIds: [a.id, b.id, 'missing-node'],
        noteIds: [attachment, 'missing-note'],
      );
      expect(
        model.canvasFilterGroupChoices(mixed, adding: true).map((g) => g.id),
        [group, other],
      );
      expect(
        model.canvasFilterGroupChoices(mixed, adding: false).map((g) => g.id),
        [group, other],
      );
      await model.updateCanvasFilterGroup(group, visible: false);
      await model.updateCanvasFilterGroupMembers(group, mixed, adding: true);
      await model.updateCanvasFilterGroupMembers(group, mixed, adding: true);
      expect(model.canvasFilterGroups.first.nodeIds, {a.id, b.id});
      expect(model.canvasFilterGroups.first.noteIds, {sticker, attachment});
      expect(model.canvasFilterGroups.first.visible, isFalse);
      expect(model.isCanvasNodeVisible(b.id), isFalse);
      expect(model.isCanvasNoteVisible(attachment), isFalse);
      expect(
        model.canvasFilterGroupChoices(mixed, adding: true).map((g) => g.id),
        [other],
      );
      final removing = graph.GraphSelection(
        nodeIds: [a.id],
        noteIds: [attachment],
      );
      await model.updateCanvasFilterGroupMembers(
        group,
        removing,
        adding: false,
      );
      expect(model.isCanvasNodeVisible(a.id), isTrue);
      expect(model.isCanvasNoteVisible(attachment), isTrue);
      expect(model.isCanvasNodeVisible(b.id), isFalse);
      expect(model.canvasFilterGroups.last.nodeIds, {b.id});
      expect(model.canvasFilterGroups.last.noteIds, {attachment});
      await model.dispose();

      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(reopened.canvasFilterGroups.first.nodeIds, {b.id});
      expect(reopened.canvasFilterGroups.first.noteIds, {sticker});
      expect(reopened.canvasFilterGroups.first.visible, isFalse);
      expect({
        for (final node in reopened.graph) node.id: node.position,
      }, positions);
      expect({
        for (final note in reopened.notes) note.id: note.position,
      }, notePositions);
      await reopened.updateCanvasFilterGroupMembers(
        group,
        graph.GraphSelection(nodeIds: [b.id], noteIds: [sticker]),
        adding: false,
      );
      expect(reopened.canvasFilterGroups.first.length, 0);
      expect(reopened.isCanvasNodeVisible(b.id), isTrue);
      expect(
        reopened
            .canvasFilterGroupChoices(mixed, adding: false)
            .map((g) => g.id),
        [other],
      );
      expect(reopened.graph, hasLength(2));
      expect(reopened.notes, hasLength(2));
      await reopened.removeCanvasFilterGroup(group);
      await reopened.updateCanvasFilterGroupMembers(group, mixed, adding: true);
      expect(reopened.canvasFilterGroups.single.id, other);
      await reopened.dispose();
    },
  );
}
