import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/features/settings/settings_service.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:tasks_api/tasks_api.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late GraphStorageTarget previous;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp(
      'pulse_display_settings_',
    );
    previous = SettingsService.graphStorageTarget.value;
    SettingsService.graphStorageTarget.value = GraphStorageTarget(
      mode: GraphStorageMode.local,
      localPath: p.join(temporary.path, 'Pulse'),
    );
  });
  tearDown(() async {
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

  test('old canvases stay opted out after unrelated edits', () async {
    final app = await createTestApp(enableObsidian: false);
    addTearDown(app.dispose);
    final board = await app.pulseScreenViewModel.createCanvas(title: 'Old');
    final model = await app.pulseScreenViewModel.openCanvas(board);
    expect(model.canvasDisplayOptions.value, isNull);
    await model.createNote();
    final snapshot = await model.snapshotCanvas();
    expect(snapshot['pulse'] as Map, isNot(contains('displaySettings')));
    expect(
      jsonDecode(await File(model.canvasBoardPath!).readAsString())['pulse'],
      isNot(contains('displaySettings')),
    );
    await model.dispose();
  });

  test(
    'opt in, live edits, export and reopen keep all display preferences',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final task = Task.blank().copyWith(title: 'Keep layout');
      await app.tasksRepository.addTask(task);
      final board = await app.pulseScreenViewModel.createCanvas(title: 'Saved');
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.addCanvasEntity(task.id, const Offset(-300, 240));
      await model.createNote(position: const Offset(100, 440));
      await model.createCanvasFilterGroup(
        graph.GraphSelection(
          nodeIds: [task.id],
          noteIds: [model.notes.single.id],
        ),
        'Keep group',
      );
      final before = await model.snapshotCanvas();
      const options = CanvasDisplayOptions(
        passiveCards: true,
        experimentalEngine: true,
        nodeScale: 1.3,
        focusZoom: .65,
        grid: false,
        straight: true,
        animations: false,
        labels: false,
        details: false,
        projectProgress: false,
        goalProgress: true,
        centerEditedTask: false,
        filters: CanvasFilters(
          kinds: {'task', 'note'},
          statuses: {'inProgress', 'open'},
          projects: {'project-two', 'project-one'},
          tags: {'research', 'dev'},
        ),
      );
      model.setCanvasDisplayOptions(const CanvasDisplayOptions());
      model.setCanvasDisplayOptions(options);
      final exported = await model.snapshotCanvas();
      expect((exported['pulse'] as Map)['displaySettings'], options.toJson());
      expect(exported['nodes'], before['nodes']);
      expect(exported['edges'], before['edges']);
      expect(
        (exported['pulse'] as Map)['filterGroups'],
        (before['pulse'] as Map)['filterGroups'],
      );
      final file = File(model.canvasBoardPath!);
      expect(
        jsonDecode(await file.readAsString())['pulse']['displaySettings'],
        options.toJson(),
      );
      await model.dispose();
      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(reopened.canvasDisplayOptions.value!.toJson(), options.toJson());
      reopened.setCanvasDisplayOptions(null);
      final disabled = await reopened.snapshotCanvas();
      expect(disabled['pulse'] as Map, isNot(contains('displaySettings')));
      expect(
        jsonDecode(await file.readAsString())['pulse'],
        isNot(contains('displaySettings')),
      );
      expect(disabled['nodes'], before['nodes']);
      await reopened.dispose();
      final last = await app.pulseScreenViewModel.openCanvas(board);
      expect(last.canvasDisplayOptions.value, isNull);
      await last.dispose();
    },
  );

  test(
    'reloading synced metadata updates listeners and preserves extensions',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Synced',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.flush();
      final file = File(model.canvasBoardPath!);
      final data = jsonDecode(await file.readAsString());
      data['pulse']['projects'] = ['a-project'];
      data['pulse']['futureMetadata'] = {'custom': true};
      data['pulse']['displaySettings'] = {
        'grid': false,
        'futureOption': 42,
        'filters': {
          'tags': ['synced'],
          'futureFilter': {'enabled': true},
        },
        'camera': {
          'centerX': -1200,
          'centerY': 400,
          'zoom': .45,
          'futureCameraOption': true,
        },
      };
      await file.writeAsString(jsonEncode(data));
      var updates = 0;
      model.canvasDisplayOptions.addListener(() => updates++);
      await model.refreshSyncedCanvas({board.id});
      expect(updates, 1);
      expect(model.canvasDisplayOptions.value!.grid, isFalse);
      expect(model.canvasDisplayOptions.value!.filters.tags, {'synced'});
      expect(
        model.canvasCamera,
        const CanvasCameraState(centerX: -1200, centerY: 400, zoom: .45),
      );
      expect(model.canvasCameraRestoration.value, model.canvasCamera);
      model.setCanvasDisplayOptions(
        model.canvasDisplayOptions.value!.copyWith(focusZoom: .7),
      );
      final snapshot = await model.snapshotCanvas();
      final metadata = snapshot['pulse'] as Map;
      expect((metadata['displaySettings'] as Map)['futureOption'], 42);
      expect(
        metadata['displaySettings']['camera']['futureCameraOption'],
        isTrue,
      );
      expect(metadata['displaySettings']['filters']['futureFilter'], {
        'enabled': true,
      });
      expect(metadata['projects'], ['a-project']);
      expect(metadata['futureMetadata'], {'custom': true});
      data['pulse'].remove('displaySettings');
      await file.writeAsString(jsonEncode(data));
      await model.reloadCanvasBoard();
      expect(model.canvasDisplayOptions.value, isNull);
      expect(model.canvasCamera, isNull);
      await model.dispose();
    },
  );

  test('display metadata validates types and finite slider ranges', () {
    expect(const CanvasDisplayOptions().passiveCards, isFalse);
    expect(const CanvasDisplayOptions().experimentalEngine, isFalse);
    expect(
      CanvasDisplayOptions.read({
        'experimentalEngine': 'yes',
      })!.experimentalEngine,
      isFalse,
    );
    expect(
      CanvasDisplayOptions.read({'grid': false})!.experimentalEngine,
      isFalse,
    );
    expect(
      CanvasDisplayOptions.read({'passiveCards': 'true'})!.passiveCards,
      isFalse,
    );
    final optimized = const CanvasDisplayOptions().copyWith(passiveCards: true);
    expect(CanvasDisplayOptions.read(optimized.toJson())!.passiveCards, isTrue);
    expect(optimized.copyWith(grid: false).passiveCards, isTrue);
    expect(optimized.copyWith(passiveCards: false).passiveCards, isFalse);
    for (final data in [null, 'invalid', [], 12]) {
      expect(CanvasDisplayOptions.read(data), isNull);
    }
    final parsed = CanvasDisplayOptions.read({
      'nodeScale': -20,
      'focusZoom': 900,
      'grid': 'false',
      'labels': false,
    })!;
    expect(parsed.nodeScale, .8);
    expect(parsed.focusZoom, 1.5);
    expect(parsed.grid, isTrue);
    expect(parsed.labels, isFalse);
    final nonfinite = CanvasDisplayOptions.read({
      'nodeScale': double.nan,
      'focusZoom': double.infinity,
    })!;
    expect(nonfinite.nodeScale, 1);
    expect(nonfinite.focusZoom, .85);
    expect(
      CanvasDisplayOptions.read({})!.toJson(),
      const CanvasDisplayOptions().toJson(),
    );
  });

  test('writers without display metadata preserve the existing preference', () {
    final document = CanvasBoardDocument(
      jsonEncode({
        'nodes': [],
        'edges': [],
        'pulse': {
          'displaySettings': {'grid': false},
          'projects': ['project'],
        },
      }),
    );
    final preserved = document.merge({
      'nodes': [],
      'edges': [],
      'pulse': {'title': 'Updated elsewhere'},
    });
    expect((preserved['pulse'] as Map)['displaySettings'], {'grid': false});
    final removed = document.merge({
      'nodes': [],
      'edges': [],
      'pulse': {'displaySettings': null},
    });
    expect(removed['pulse'] as Map, isNot(contains('displaySettings')));
    expect((removed['pulse'] as Map)['projects'], ['project']);
  });

  test(
    'camera changes require opt in and flush the last movement on disposal',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Camera',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      const first = CanvasCameraState(centerX: -3200, centerY: 900, zoom: .4);
      model.updateCanvasCamera(first);
      expect(model.canvasCamera, isNull);
      expect(
        (await model.snapshotCanvas())['pulse'] as Map,
        isNot(contains('displaySettings')),
      );
      const settings = CanvasDisplayOptions(
        grid: false,
        filters: CanvasFilters(kinds: {'note'}),
      );
      model.setCanvasDisplayOptions(settings, camera: first);
      await model.flush();
      final file = File(model.canvasBoardPath!);
      final before = file.readAsStringSync();
      var displayNotifications = 0;
      var restorationRequests = 0;
      model.canvasDisplayOptions.addListener(() => displayNotifications++);
      model.canvasCameraRestoration.addListener(() => restorationRequests++);
      for (var i = 0; i < 100; i++) {
        model.updateCanvasCamera(
          CanvasCameraState(
            centerX: -3200 + i.toDouble(),
            centerY: 900,
            zoom: .5,
          ),
        );
      }
      expect(file.readAsStringSync(), before);
      expect(displayNotifications, 0);
      expect(restorationRequests, 0);
      await model.flush();
      expect(
        jsonDecode(
          file.readAsStringSync(),
        )['pulse']['displaySettings']['camera']['centerX'],
        -3101,
      );
      model.setCanvasDisplayOptions(null);
      model.updateCanvasCamera(first);
      await model.flush();
      expect(model.canvasCamera, isNull);
      expect(
        jsonDecode(file.readAsStringSync())['pulse'],
        isNot(contains('displaySettings')),
      );
      model.setCanvasDisplayOptions(settings, camera: first);
      const last = CanvasCameraState(centerX: -9000, centerY: -1200, zoom: .37);
      model.updateCanvasCamera(last);
      await model.dispose();
      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(reopened.canvasCamera, last);
      expect(reopened.canvasCameraRestoration.value, last);
      expect(reopened.canvasDisplayOptions.value!.toJson(), settings.toJson());
      await reopened.dispose();
    },
  );

  test('camera metadata validates coordinates and positive finite scale', () {
    for (final data in [
      null,
      [],
      'invalid',
      {},
      {'centerX': 1, 'centerY': 2, 'zoom': 0},
      {'centerX': 1, 'centerY': 2, 'zoom': -1},
      {'centerX': double.nan, 'centerY': 2, 'zoom': 1},
      {'centerX': 1, 'centerY': 2, 'zoom': double.infinity},
      {'centerX': '1', 'centerY': 2, 'zoom': 1},
    ]) {
      expect(CanvasCameraState.read(data), isNull);
    }
    const state = CanvasCameraState(centerX: -1234.5, centerY: 0, zoom: .003);
    expect(CanvasCameraState.read(state.toJson()), state);
  });

  test(
    'filters validate old or malformed metadata without losing valid entries',
    () {
      expect(
        CanvasDisplayOptions.read({'grid': false})!.filters.active,
        isFalse,
      );
      for (final data in [null, 'invalid', [], 12]) {
        expect(CanvasFilters.read(data).active, isFalse);
      }
      final filters = CanvasFilters.read({
        'kinds': ['task', 12, 'task', '', 'note'],
        'statuses': 'done',
        'projects': ['project-id', null],
        'tags': ['Русский тег', 'dev', false],
      });
      expect(filters.toJson(), {
        'kinds': ['note', 'task'],
        'statuses': [],
        'projects': ['project-id'],
        'tags': ['dev', 'Русский тег'],
      });
      expect(
        CanvasDisplayOptions.read({'filters': []})!.filters.active,
        isFalse,
      );
    },
  );

  test(
    'reset filters persists empty selections and keeps display and all cards',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Reset filters',
      );
      final model = await app.pulseScreenViewModel.openCanvas(board);
      await model.createNote(position: const Offset(-300, 240));
      const options = CanvasDisplayOptions(
        grid: false,
        filters: CanvasFilters(kinds: {'task'}, tags: {'dev'}),
      );
      model.setCanvasDisplayOptions(options);
      final before = await model.snapshotCanvas();
      model.setCanvasDisplayOptions(
        options.copyWith(filters: const CanvasFilters()),
      );
      final cleared = await model.snapshotCanvas();
      expect(cleared['nodes'], before['nodes']);
      expect(
        (cleared['pulse'] as Map)['displaySettings']['filters'],
        const CanvasFilters().toJson(),
      );
      await model.dispose();
      final reopened = await app.pulseScreenViewModel.openCanvas(board);
      expect(reopened.canvasDisplayOptions.value!.filters.active, isFalse);
      expect(reopened.canvasDisplayOptions.value!.grid, isFalse);
      expect(reopened.notes, hasLength(1));
      await reopened.dispose();
    },
  );
}
