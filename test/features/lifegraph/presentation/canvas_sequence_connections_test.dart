import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../support/canvas_finders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goals_api/goals_api.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../../support/test_app.dart';

void main() {
  testWidgets('drag connects two goal cards directly with a sequence', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 800);
    addTearDown(tester.view.reset);
    final first = Goal.create(name: 'Первая цель', sphereId: '');
    final next = Goal.create(name: 'Следующая цель', sphereId: '');
    final (app, model) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      for (final goal in [first, next]) {
        await app.goalsRepository.addGoal(goal);
      }
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(title: 'Цепочка целей');
      final model = await pulse.openCanvas(board);
      await model.addCanvasEntity(first.id, const Offset(1200, 1000));
      await model.addCanvasEntity(next.id, const Offset(1580, 1000));
      return (app, model);
    }))!;
    var disposed = false;
    addTearDown(() async {
      if (!disposed) await disposeTestApp(tester, app);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: LifeGraphScreen(viewModel: model),
      ),
    );
    await tester.pumpAndSettle();
    final camera = tester
        .widget<graph.GraphView>(find.byType(graph.GraphView))
        .camera!;
    camera.focusCard(first.id, zoom: true, zoomScale: .8);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey('graph-connect:${first.id}'))),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(-40, 0));
    await tester.pump();
    await drag.moveTo(camera.screenBoundsOfNode(next.id)!.center);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    for (var i = 0; i < 100; i++) {
      if (model.graph
          .singleWhere((node) => node.id == next.id)
          .predecessorIds
          .contains(first.id)) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    expect(
      model.graph.singleWhere((node) => node.id == next.id).predecessorIds,
      [first.id],
    );
    expect(model.nodeById(next.id)!.parentId, isNull);
    expect(canvasText('Тип связи'), findsNothing);
    await disposeTestApp(tester, app);
    disposed = true;
  });

  testWidgets(
    'drag and context menu create dashed task sequences without reparenting',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 800);
      addTearDown(tester.view.reset);
      final first = Task.blank().copyWith(title: 'Первая задача');
      final second = Task.blank().copyWith(title: 'Вторая задача');
      final third = Task.blank().copyWith(title: 'Третья задача');
      final (app, model, board) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        for (final task in [first, second, third]) {
          await app.tasksRepository.addTask(task);
        }
        final board = await app.pulseScreenViewModel.createCanvas(
          title: 'Последовательности',
        );
        final model = await app.pulseScreenViewModel.openCanvas(board);
        await model.addCanvasEntity(first.id, const Offset(1200, 1000));
        await model.addCanvasEntity(second.id, const Offset(1580, 1000));
        await model.addCanvasEntity(third.id, const Offset(1200, 1300));
        return (app, model, board);
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: model),
        ),
      );
      await tester.pumpAndSettle();
      final camera = tester
          .widget<graph.GraphView>(find.byType(graph.GraphView))
          .camera!;
      camera.focusCard(first.id, zoom: true, zoomScale: .8);
      await tester.pumpAndSettle();
      final original = {for (final node in model.graph) node.id: node.position};
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey('graph-connect:${first.id}'))),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(const Offset(-40, 0));
      await tester.pump();
      await drag.moveTo(camera.screenBoundsOfNode(second.id)!.center);
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(canvasText('Тип связи'), findsOneWidget);
      expect(canvasText('Обычная · иерархия'), findsOneWidget);
      await tester.tap(canvasText('Пунктирная · последовательность'));
      await tester.pumpAndSettle();

      Future<void> waitFor(String target, String predecessor) async {
        for (var i = 0; i < 100; i++) {
          if (model.graph
              .singleWhere((e) => e.id == target)
              .predecessorIds
              .contains(predecessor)) {
            return;
          }
          await tester.pump(const Duration(milliseconds: 16));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
        }
        fail('The sequence was not created.');
      }

      await waitFor(second.id, first.id);
      expect(find.byKey(const ValueKey('canvas-child-draft')), findsNothing);
      final stored = await tester.runAsync(
        () => app.tasksRepository.getById(second.id),
      );
      expect(stored!.predecessorTaskIds, [first.id]);
      expect(stored.parentTaskId, isNull);

      await tester.tapAt(
        camera.screenBoundsOfNode(second.id)!.center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Связать с карточкой'));
      await tester.pumpAndSettle();
      await tester.tap(canvasText(third.title).last);
      await tester.pumpAndSettle();
      expect(canvasText('Пунктирная · последовательность'), findsOneWidget);
      await tester.tap(canvasText('Пунктирная · последовательность'));
      await tester.pumpAndSettle();
      await waitFor(third.id, second.id);
      expect(
        (await tester.runAsync(
          () => app.tasksRepository.getById(third.id),
        ))!.parentTaskId,
        isNull,
      );
      for (final node in model.graph) {
        expect(node.position, original[node.id]);
      }
      var flushed = false;
      Object? flushError;
      model.flush().then(
        (_) => flushed = true,
        onError: (Object error) {
          flushError = error;
          flushed = true;
        },
      );
      for (var i = 0; i < 100 && !flushed; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(flushed, isTrue);
      expect(flushError, isNull);
      final document = await tester.runAsync(() async {
        final file = await app.pulseScreenViewModel.canvasStore!
            .openCatalogCanvas(board.id);
        return jsonDecode((await file.read())!) as Map<String, dynamic>;
      });
      expect((document!['edges'] as List).map((e) => e['pulse']['kind']), [
        'sequence',
        'sequence',
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
