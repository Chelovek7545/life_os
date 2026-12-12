import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../support/canvas_finders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:tasks_api/tasks_api.dart';

import '../../../support/test_app.dart';
import '../../../support/memory_graph_sources.dart';

class _MemoryBoard implements CanvasBoardSession {
  _MemoryBoard(this.paths, this.content);
  final CanvasBoardSession paths;
  String? content;
  @override
  String get path => paths.path;
  @override
  String notePath(String path) => paths.notePath(path);
  @override
  String resolveNote(String path) => paths.resolveNote(path);
  @override
  Future<String?> read() async => content;
  @override
  Future<bool> isDeleted() async => content == null;
  @override
  Future<void> delete({required String? expected}) async {
    if (content != expected) throw StateError('Board changed');
    content = null;
  }

  @override
  Future<void> write(
    String value, {
    required String? expected,
    bool backupPrevious = false,
  }) async {
    if (content != expected) throw StateError('Board changed');
    content = value;
  }
}

Future<void> until(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 300; i++) {
    await tester.pump(const Duration(milliseconds: 25));
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(condition(), isTrue);
}

void main() {
  testWidgets(
    'context menus edit mixed and single group members; filters keep working',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);
      final temporary = Directory.systemTemp.createTempSync('pulse_filter_ui_');
      final previous = SettingsService.graphStorageTarget.value;
      SettingsService.graphStorageTarget.value = GraphStorageTarget(
        mode: GraphStorageMode.local,
        localPath: p.join(temporary.path, 'Pulse'),
      );
      addTearDown(() async {
        SettingsService.graphStorageTarget.value = previous;
        final actual = await temporary.resolveSymbolicLinks();
        if (!p.isWithin(
          await Directory.systemTemp.resolveSymbolicLinks(),
          actual,
        )) {
          throw StateError('Invalid test directory');
        }
        await temporary.delete(recursive: true);
      });
      final task = Task.blank().copyWith(title: 'Исследование');
      final outside = Task.blank().copyWith(title: 'Снаружи');
      final (app, model, attachment) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.tasksRepository.addTask(task);
        await app.tasksRepository.addTask(outside);
        final board = await app.pulseScreenViewModel.createCanvas(
          title: 'Материалы',
        );
        final session = await app.pulseScreenViewModel.canvasStore!
            .openCatalogCanvas(board.id);
        final model = LifeGraphViewModel(
          spheresRepository: app.spheresRepository,
          positionsRepository: app.graphPositionsRepository,
          notesRepository: MemoryCanvasNotes(),
          graphBuilder: app.graphBuilder,
          nodePresentations: app.graphPresentations,
          nodeEditors: app.graphEditors,
          commands: app.graphCommands,
          obsidianRepository: app.graphStorageRepository,
        );
        await model.openCanvas(
          board,
          _MemoryBoard(session, await session.read()),
        );
        await model.addCanvasEntity(task.id, const Offset(-240, -120));
        await model.addCanvasEntity(outside.id, const Offset(800, 200));
        final attachment = await model.addAttachment(
          'prices.csv',
          Uint8List.fromList(utf8.encode('Name,Price\nTea,5')),
          const Offset(35, 25),
        );
        await model.flush();
        return (app, model, attachment);
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: model),
        ),
      );
      await until(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      final graphView = find.byType(graph.GraphView);
      final view = tester.widget<graph.GraphView>(graphView);
      final camera = view.camera!;
      final taskBounds = camera.screenBoundsOfNode(task.id)!;
      final noteBounds = tester.getRect(find.byType(graph.DefaultNoteCard));
      final selection = taskBounds.expandToInclude(noteBounds).inflate(16);
      final positions = {
        for (final node in model.graph) node.id: node.position,
      };
      final notePosition = model.notes.single.position;
      await tester.tap(find.byTooltip('Выделение рамкой'));
      await tester.pumpAndSettle();
      await tester.dragFrom(
        selection.topLeft,
        selection.bottomRight - selection.topLeft,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await tester.tapAt(
        (taskBounds.bottomRight + noteBounds.topLeft) / 2,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(canvasText('Создать фильтрационную группу'));
      await tester.pumpAndSettle();
      final name = find.byKey(const ValueKey('canvas-filter-group-name'));
      await tester.enterText(name, 'Материалы исследования');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('canvas-filter-group-save')));
      await until(
        tester,
        () => model.canvasFilterGroups.isNotEmpty && name.evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      final group = model.canvasFilterGroups.single;
      expect(group.nodeIds, {task.id});
      expect(group.noteIds, {attachment});
      const addLabel = 'Добавить в фильтрационную группу…';
      const removeLabel = 'Убрать из фильтрационной группы…';
      Future<void> chooseMembership(String label, int expectedCount) async {
        await tester.tap(canvasText(label));
        await tester.pumpAndSettle();
        await tester.runAsync(() => tester.tap(canvasText(group.name)));
        await until(
          tester,
          () => model.canvasFilterGroups.single.length == expectedCount,
        );
        await tester.pumpAndSettle();
      }

      Future<void> mixedMenu() async {
        await tester.tapAt(
          (taskBounds.bottomRight + noteBounds.topLeft) / 2,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
      }

      await mixedMenu();
      expect(
        find.byKey(ValueKey('canvas-context-filter-group-${group.id}')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('canvas-context-filter-groups')),
        findsNothing,
      );
      expect(canvasText(addLabel), findsNothing);
      expect(canvasText(removeLabel), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      model.updateCanvasFilterGroupMembers(
        group.id,
        graph.GraphSelection(noteIds: [attachment]),
        adding: false,
      );
      await until(
        tester,
        () => model.canvasFilterGroups.single.noteIds.isEmpty,
      );
      expect(model.graph, hasLength(2));
      expect(model.notes, hasLength(1));
      await mixedMenu();
      expect(canvasText('Не входит в группы'), findsNothing);
      expect(canvasText(removeLabel), findsNothing);
      await chooseMembership(addLabel, 2);
      expect(model.canvasFilterGroups.single.nodeIds, {task.id});
      expect(model.canvasFilterGroups.single.noteIds, {attachment});
      final filtersButton = find.byKey(const ValueKey('canvas-filters-button'));
      final filtersPanel = find.byKey(const ValueKey('canvas-filters-panel'));
      final toggle = find.byKey(
        ValueKey('canvas-filter-group-toggle-${group.id}'),
      );
      await tester.tap(filtersButton);
      await tester.pumpAndSettle();
      expect(canvasText(group.name), findsOneWidget);
      await tester.tap(toggle);
      await until(tester, () => !model.canvasFilterGroups.single.visible);
      await tester.pumpAndSettle();
      expect(filtersPanel, findsOneWidget);
      expect(
        find.descendant(of: graphView, matching: canvasText(task.title)),
        findsNothing,
      );
      expect(find.byType(graph.DefaultNoteCard), findsNothing);
      expect(camera.screenBoundsOfNode(outside.id), isNotNull);
      expect(model.graph, hasLength(2));
      expect(model.notes, hasLength(1));
      await tester.tap(find.byKey(const ValueKey('canvas-filters-reset')));
      await until(tester, () => model.canvasFilterGroups.single.visible);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: graphView, matching: canvasText(task.title)),
        findsOneWidget,
      );
      expect(find.byType(graph.DefaultNoteCard), findsOneWidget);
      expect({
        for (final node in model.graph) node.id: node.position,
      }, positions);
      expect(model.notes.single.position, notePosition);

      // Searching for a hidden attachment reveals its group before focusing it.
      await tester.tap(toggle);
      await until(tester, () => !model.canvasFilterGroups.single.visible);
      await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Поиск по канвасу'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('canvas-search-field')),
        'prices',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('canvas-search-result-$attachment')),
      );
      await until(tester, () => model.canvasFilterGroups.single.visible);
      await tester.pumpAndSettle();
      expect(find.byType(graph.DefaultNoteCard), findsOneWidget);

      Future<void> attachmentMenu() async {
        await tester.tapAt(
          tester.getTopLeft(find.byType(graph.DefaultNoteCard)) +
              const Offset(28, 16),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        expect(canvasText(removeLabel), findsNothing);
        expect(
          find.byKey(ValueKey('canvas-context-filter-group-${group.id}')),
          findsNothing,
        );
      }

      await attachmentMenu();
      expect(canvasText(addLabel), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      model.updateCanvasFilterGroupMembers(
        group.id,
        graph.GraphSelection(noteIds: [attachment]),
        adding: false,
      );
      await until(
        tester,
        () => model.canvasFilterGroups.single.noteIds.isEmpty,
      );
      expect(model.canvasFilterGroups.single.nodeIds, {task.id});
      expect(model.notes.single.id, attachment);
      await attachmentMenu();
      await chooseMembership(addLabel, 2);

      camera.focusCard(outside.id, zoom: true, zoomScale: .8);
      await tester.pumpAndSettle();
      Future<void> taskMenu() async {
        await tester.tapAt(
          camera.screenBoundsOfNode(outside.id)!.center,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('canvas-context-filter-group-${group.id}')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('canvas-context-filter-groups')),
          findsNothing,
        );
        await tester.tap(find.byTooltip('Другие действия').hitTestable().last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('canvas-context-filter-groups')),
          findsOneWidget,
        );
        expect(canvasText(removeLabel), findsNothing);
        expect(
          find.byKey(ValueKey('canvas-context-filter-group-${group.id}')),
          model.canvasFilterGroups.single.nodeIds.contains(outside.id)
              ? findsOneWidget
              : findsNothing,
        );
      }

      await taskMenu();
      await chooseMembership(addLabel, 3);
      expect(model.canvasFilterGroups.single.nodeIds, {task.id, outside.id});
      await taskMenu();
      await tester.runAsync(
        () => tester.tap(
          find.byKey(
            ValueKey('canvas-context-filter-group-remove-${group.id}'),
          ),
        ),
      );
      await until(
        tester,
        () => !model.canvasFilterGroups.single.nodeIds.contains(outside.id),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('canvas-context-filter-groups')),
        findsNothing,
      );
      expect(model.canvasFilterGroups.single.id, group.id);
      expect(model.canvasFilterGroups.single.noteIds, {attachment});
      expect(model.graph, hasLength(2));
      expect(model.canvasFilterGroups.single.nodeIds, {task.id});

      var noteCreated = false;
      model
          .createNote(position: const Offset(350, 600))
          .then((_) => noteCreated = true);
      await until(tester, () => noteCreated);
      final sticker = model.notes.singleWhere((note) => note.id != attachment);
      await tester.pumpAndSettle();
      camera.focusCard(sticker.id, note: true, zoom: true, zoomScale: .8);
      await tester.pumpAndSettle();
      final stickerCard = find.byWidgetPredicate(
        (widget) =>
            widget is graph.DefaultNoteCard &&
            widget.state.note.id == sticker.id,
      );
      Future<void> stickerMenu() async {
        await tester.tapAt(
          tester.getCenter(stickerCard),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        expect(canvasText(removeLabel), findsNothing);
        expect(
          find.byKey(ValueKey('canvas-context-filter-group-${group.id}')),
          findsNothing,
        );
      }

      await stickerMenu();
      await chooseMembership(addLabel, 3);
      expect(model.canvasFilterGroups.single.noteIds, {attachment, sticker.id});
      await stickerMenu();
      expect(canvasText(addLabel), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(model.canvasFilterGroups.single.noteIds, {attachment, sticker.id});

      Future<void> more() async {
        if (filtersPanel.evaluate().isEmpty) await tester.tap(filtersButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('canvas-filter-group-more-${group.id}')),
        );
        await tester.pumpAndSettle();
      }

      await more();
      await tester.tap(canvasText('Переименовать'));
      await tester.pumpAndSettle();
      await tester.enterText(name, 'Справочники');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('canvas-filter-group-save')));
      await until(
        tester,
        () =>
            model.canvasFilterGroups.single.name == 'Справочники' &&
            name.evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      await more();
      await tester.tap(canvasText('Удалить группу'));
      await until(tester, () => model.canvasFilterGroups.isEmpty);
      await tester.pumpAndSettle();
      expect(model.graph, hasLength(2));
      expect(model.notes, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      var flushed = false;
      Object? flushError;
      await tester.runAsync(() async {
        model.dispose().then(
          (_) => flushed = true,
          onError: (Object error) {
            flushError = error;
            flushed = true;
          },
        );
      });
      await until(tester, () => flushed);
      expect(flushError, isNull);
    },
  );
}
