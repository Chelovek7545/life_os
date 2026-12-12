import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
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

void main() {
  testWidgets(
    'saved display is restored, searched with and toggled without changing global zoom',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);
      final temporary = Directory.systemTemp.createTempSync(
        'pulse_display_ui_',
      );
      final previous = SettingsService.graphStorageTarget.value;
      final previousZoom = SettingsService.canvasFocusZoom.value;
      SettingsService.graphStorageTarget.value = GraphStorageTarget(
        mode: GraphStorageMode.local,
        localPath: p.join(temporary.path, 'Pulse'),
      );
      addTearDown(() async {
        SettingsService.graphStorageTarget.value = previous;
        SettingsService.canvasFocusZoom.value = previousZoom;
        final actual = await temporary.resolveSymbolicLinks();
        if (!p.isWithin(
          await Directory.systemTemp.resolveSymbolicLinks(),
          actual,
        )) {
          throw StateError('Invalid test directory');
        }
        await temporary.delete(recursive: true);
      });
      Future<T> finish<T>(Future<T> operation) async {
        var done = false;
        final result = operation.whenComplete(() => done = true);
        for (var i = 0; i < 300 && !done; i++) {
          await tester.pump(const Duration(milliseconds: 25));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(done, isTrue);
        return result;
      }

      final task = Task.blank().copyWith(title: 'Find my card');
      final (app, model, session, board) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.tasksRepository.addTask(task);
        final board = await app.pulseScreenViewModel.createCanvas(
          title: 'Preferences',
        );
        final paths = await app.pulseScreenViewModel.canvasStore!
            .openCatalogCanvas(board.id);
        final session = _MemoryBoard(paths, await paths.read());
        final data = jsonDecode(session.content!);
        data['pulse']['displaySettings'] = const CanvasDisplayOptions(
          nodeScale: 1.2,
          focusZoom: .7,
          grid: false,
          straight: true,
          filters: CanvasFilters(kinds: {'task'}),
        ).toJson();
        data['pulse']['displaySettings']['camera'] = const CanvasCameraState(
          centerX: -450,
          centerY: 210,
          zoom: .6,
        ).toJson();
        session.content = jsonEncode(data);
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
        await model.openCanvas(board, session);
        await model.addCanvasEntity(task.id, const Offset(-300, -100));
        await model.createNote(position: const Offset(100, 100));
        await model.flush();
        return (app, model, session, board);
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      SettingsService.canvasFocusZoom.value = .95;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: model),
        ),
      );
      await tester.pumpAndSettle();
      graph.GraphView view() => tester.widget(find.byType(graph.GraphView));
      expect(view().showGrid, isFalse);
      expect(view().straightEdges, isTrue);
      expect(view().nodePainterBuilder, isNull);
      expect(view().camera!.viewportCenter!.dx, closeTo(-450, .001));
      expect(view().camera!.viewportCenter!.dy, closeTo(210, .001));
      expect(view().camera!.scale.value, closeTo(.6, .001));
      await tester.tap(find.byKey(const ValueKey('canvas-display-button')));
      await tester.pumpAndSettle();
      final optimization = find.byKey(
        const ValueKey('canvas-display-passive-cards'),
      );
      await tester.ensureVisible(optimization);
      await tester.tap(optimization);
      await tester.pumpAndSettle();
      expect(view().nodePainterBuilder, isNotNull);
      expect(model.canvasDisplayOptions.value!.passiveCards, isTrue);
      final engine = find.byKey(
        const ValueKey('canvas-display-experimental-engine'),
      );
      expect(view().sceneCardAdapter, isNull);
      await tester.ensureVisible(engine);
      await tester.tap(engine);
      await tester.pumpAndSettle();
      expect(view().sceneCardAdapter, isNotNull);
      expect(model.canvasDisplayOptions.value!.experimentalEngine, isTrue);
      expect(find.byKey(const ValueKey('graph-scene-cards')), findsOneWidget);
      expect(optimization, findsNothing);
      expect(view().camera!.scale.value, closeTo(.6, .001));
      await tester.tap(engine);
      await tester.pumpAndSettle();
      expect(view().sceneCardAdapter, isNull);
      expect(model.canvasDisplayOptions.value!.experimentalEngine, isFalse);
      expect(model.canvasDisplayOptions.value!.passiveCards, isTrue);
      await tester.ensureVisible(optimization);
      await tester.tap(optimization);
      await tester.pumpAndSettle();
      expect(view().nodePainterBuilder, isNull);
      expect(model.canvasDisplayOptions.value!.passiveCards, isFalse);
      await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
      await tester.pumpAndSettle();
      expect(find.byType(graph.DefaultNoteCard), findsNothing);
      await tester.tap(find.byKey(const ValueKey('canvas-search-control')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('canvas-search-field')),
        'Find my',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find my card').last);
      await tester.pumpAndSettle();
      expect(view().camera!.scale.value, closeTo(.7, .001));
      expect(
        view().camera!.screenBoundsOfNode(task.id)!.width,
        closeTo(model.graph.single.size.width * 1.2 * .7, .1),
      );

      final filtersButton = find.byKey(const ValueKey('canvas-filters-button'));
      final taskFilter = find.byKey(const ValueKey('canvas-filter-kinds-task'));
      final noteFilter = find.byKey(const ValueKey('canvas-filter-kinds-note'));
      await tester.tap(filtersButton);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(taskFilter).selected, isTrue);
      expect(tester.widget<FilterChip>(noteFilter).selected, isFalse);
      await tester.tap(noteFilter);
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value!.filters.kinds, {'task', 'note'});
      expect(find.byType(graph.DefaultNoteCard), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('canvas-display-button')));
      await tester.pumpAndSettle();
      final toggle = find.byKey(
        const ValueKey('canvas-display-save-in-canvas'),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      final zoom = find.byKey(const ValueKey('canvas-focus-zoom'));
      await tester.ensureVisible(zoom);
      await tester.drag(zoom, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value!.focusZoom, .5);
      expect(SettingsService.canvasFocusZoom.value, .95);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value, isNull);
      expect(view().showGrid, isFalse);
      expect(view().straightEdges, isTrue);
      expect(find.byType(graph.DefaultNoteCard), findsOneWidget);
      await finish(model.flush());
      expect(
        jsonDecode(session.content!)['pulse'],
        isNot(contains('displaySettings')),
      );
      await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
      await tester.pumpAndSettle();
      await tester.tap(filtersButton);
      await tester.pumpAndSettle();
      await tester.tap(taskFilter);
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value, isNull);
      await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('canvas-display-button')));
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value!.focusZoom, .5);
      expect(model.canvasDisplayOptions.value!.filters.kinds, {'note'});
      await tester.tap(find.byKey(const ValueKey('canvas-display-reset')));
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value!.focusZoom, .85);
      expect(view().showGrid, isTrue);
      expect(SettingsService.canvasFocusZoom.value, .95);
      await finish(model.flush());
      expect(
        Map.of(jsonDecode(session.content!)['pulse']['displaySettings'])
          ..remove('camera'),
        const CanvasDisplayOptions(
          filters: CanvasFilters(kinds: {'note'}),
        ).toJson(),
      );
      await tester.tap(find.byKey(const ValueKey('canvas-display-close')));
      await tester.pumpAndSettle();
      await tester.tap(filtersButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('canvas-filters-reset')));
      await tester.pumpAndSettle();
      expect(model.canvasDisplayOptions.value!.filters.active, isFalse);
      await finish(model.flush());
      expect(jsonDecode(session.content!)['nodes'], hasLength(2));
      expect(
        jsonDecode(session.content!)['pulse']['displaySettings']['filters'],
        const CanvasFilters().toJson(),
      );
      await tester.tap(find.byKey(const ValueKey('canvas-filters-close')));
      await tester.pumpAndSettle();
      view().camera!.restoreViewport((
        center: const Offset(-2400, 1700),
        scale: .42,
      ));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(600, 400), const Offset(130, -60));
      await tester.pumpAndSettle();
      view().camera!.zoomBy(1.2);
      await tester.pumpAndSettle();
      final lastCenter = view().camera!.viewportCenter!;
      final lastZoom = view().camera!.scale.value;
      expect(lastCenter.dx, isNot(closeTo(-2400, 1)));
      expect(lastZoom, closeTo(.42 * 1.2, .001));
      await tester.pumpWidget(const SizedBox.shrink());
      await finish(model.dispose());
      final saved = jsonDecode(
        session.content!,
      )['pulse']['displaySettings']['camera'];
      expect(saved['centerX'], closeTo(lastCenter.dx, .001));
      expect(saved['centerY'], closeTo(lastCenter.dy, .001));
      expect(saved['zoom'], closeTo(lastZoom, .001));
      final reopened = LifeGraphViewModel(
        spheresRepository: app.spheresRepository,
        positionsRepository: app.graphPositionsRepository,
        notesRepository: MemoryCanvasNotes(),
        graphBuilder: app.graphBuilder,
        nodePresentations: app.graphPresentations,
        nodeEditors: app.graphEditors,
        commands: app.graphCommands,
        obsidianRepository: app.graphStorageRepository,
      );
      await finish(reopened.openCanvas(board, session));
      tester.view.physicalSize = const Size(900, 650);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: reopened),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(view().camera!.viewportCenter!.dx, closeTo(lastCenter.dx, .001));
      expect(view().camera!.viewportCenter!.dy, closeTo(lastCenter.dy, .001));
      expect(view().camera!.scale.value, closeTo(lastZoom, .001));
      await tester.pumpWidget(const SizedBox.shrink());
      await finish(reopened.dispose());
      expect(tester.takeException(), isNull);
    },
  );
}
