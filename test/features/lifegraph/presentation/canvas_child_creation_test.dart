import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:graph_api/graph_api.dart';
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_child_draft.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:spheres_api/spheres_api.dart';

import '../../../support/test_app.dart';

final titleField = find.byKey(const ValueKey('canvas-child-title'));

void main() {
  testWidgets('side plus omits standalone goal creation', (tester) async {
    final (app, editor) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      final model = app.pulseScreenViewModel;
      final board = await model.createCanvas(title: 'Canvas');
      return (app, await model.openCanvas(board));
    }))!;
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LifeGraphScreen(viewModel: editor),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Добавить карточку'));
      await tester.pumpAndSettle();
      expect(find.text('Добавить на канвас'), findsOneWidget);
      expect(find.text('Создать цель'), findsNothing);
      expect(find.text('Добавить из списка'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await disposeTestApp(tester, app);
    }
  });
  testWidgets(
    'draft validates names, prevents double submission and retains failed input',
    (tester) async {
      final accepted = Completer<void>();
      var submissions = 0;
      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 210,
                height: 116,
                child: CanvasChildDraftCard(
                  kind: 'task',
                  onCancel: () => cancelled = true,
                  onSubmit: (title) async {
                    submissions++;
                    expect(title, 'Draft');
                    await accepted.future;
                    throw StateError('Storage unavailable');
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(submissions, 0);
      expect(find.text('Введите название.'), findsOneWidget);
      await tester.enterText(titleField, ' Draft ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(submissions, 1);
      accepted.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(titleField).controller!.text, ' Draft ');
      expect(
        find.text('Не удалось создать узел. Повторите попытку.'),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(cancelled, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'plus creates editable children on the board with persisted hierarchy',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final sphere = Sphere.create(name: 'Работа');
      Future<T> finish<T>(Future<T> operation) async {
        var done = false;
        final result = operation.whenComplete(() => done = true);
        for (var i = 0; i < 100 && !done; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 2)),
          );
        }
        expect(done, isTrue);
        return result;
      }

      final (app, editor, board) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        await app.spheresRepository.addSphere(sphere);
        final pulse = app.pulseScreenViewModel;
        final board = await pulse.createCanvas(title: 'Новые ноды');
        final editor = await pulse.openCanvas(board);
        await editor.addCanvasEntity(sphere.id, const Offset(-2500, -1800));
        return (app, editor, board);
      }))!;
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: LifeGraphScreen(viewModel: editor),
          ),
        );
        await tester.pumpAndSettle();
        final view = tester.widget<graph.GraphView>(
          find.byType(graph.GraphView),
        );
        final camera = view.camera!;
        Future<void> start(String id) async {
          camera.focusCard(id, zoom: true);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey('graph-connect:$id')));
          await tester.pumpAndSettle();
          expect(titleField, findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
        }

        await start(sphere.id);
        expect(
          tester
              .widget<CanvasChildDraftCard>(find.byType(CanvasChildDraftCard))
              .kind,
          'goal',
        );
        expect(editor.graph, hasLength(1));
        expect(camera.scale.value, closeTo(.85, .001));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(titleField, findsNothing);
        expect(editor.graph, hasLength(1));
        await tester.binding.setSurfaceSize(const Size(360, 400));
        await tester.pumpAndSettle();
        await tester.binding.setSurfaceSize(const Size(1100, 760));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => SettingsService.setCanvasFocusZoom(.65));

        Future<String> create(String parent, String kind, String title) async {
          final count = editor.graph.length;
          await start(parent);
          expect(
            tester
                .widget<CanvasChildDraftCard>(find.byType(CanvasChildDraftCard))
                .kind,
            kind,
          );
          expect(editor.graph.length, count);
          expect(camera.scale.value, closeTo(.65, .001));
          await tester.enterText(titleField, title);
          await tester.runAsync(
            () => tester.testTextInput.receiveAction(TextInputAction.done),
          );
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 30));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            if (editor.graph.any(
              (node) => editor.nodeById(node.id)?.title == title,
            )) {
              break;
            }
          }
          final created = editor.graph.singleWhere(
            (node) => editor.nodeById(node.id)?.title == title,
          );
          await tester.pumpAndSettle();
          expect(titleField, findsNothing);
          expect(created.parentId, parent);
          expect(editor.nodeById(created.id)!.kind, kind);
          final parentNode = editor.graph.singleWhere(
            (node) => node.id == parent,
          );
          expect(
            created.position.dx,
            greaterThan(parentNode.position.dx + parentNode.size.width),
          );
          expect(created.position.dy, lessThan(0));
          return created.id;
        }

        final goal = await create(sphere.id, 'goal', 'Новая цель');
        final project = await create(goal, 'project', 'Новый проект');
        final task = await create(project, 'task', 'Новая задача');
        final subtask = await create(task, 'subTask', 'Подзадача');
        final nested = await create(subtask, 'subTask', 'Вложенная подзадача');
        final spare = await finish(
          editor.standaloneCreationAt(
            editor.graph.singleWhere((node) => node.id == project).position +
                const Offset(320, 180),
          )(
            GraphNodeDraft(kind: 'task', title: 'Существующая задача'),
            () => true,
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 50 && !editor.canEditCanvasEntity(spare); i++) {
          await tester.pump(const Duration(milliseconds: 10));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
        }
        expect(editor.canConnectCanvasCards(project, spare), isTrue);
        camera.focusCard(project, zoom: true);
        await tester.pumpAndSettle();
        final connection = await tester.startGesture(
          tester.getCenter(find.byKey(ValueKey('graph-connect:$project'))),
          kind: PointerDeviceKind.mouse,
        );
        await connection.moveBy(const Offset(-40, 0));
        await tester.pump();
        await connection.moveTo(camera.screenBoundsOfNode(spare)!.center);
        await tester.pump();
        expect(
          tester
              .widget<InteractiveViewer>(find.byType(InteractiveViewer))
              .panEnabled,
          isFalse,
        );
        await connection.up();
        await tester.pumpAndSettle();
        await finish(editor.flush());
        expect(titleField, findsNothing);
        expect(editor.nodeById(spare)!.parentId, project);
        await tester.runAsync(() async {
          expect(
            (await app.goalsRepository.getGoal(goal))!.sphereId,
            sphere.id,
          );
          expect(
            (await app.projectsRepository.getProjectById(project))!.goalId,
            goal,
          );
          expect((await app.tasksRepository.getById(task))!.projectId, project);
          expect(
            (await app.tasksRepository.getById(subtask))!.parentTaskId,
            task,
          );
          expect(
            (await app.tasksRepository.getById(nested))!.parentTaskId,
            subtask,
          );
          expect(
            (await app.tasksRepository.getById(spare))!.projectId,
            project,
          );
        });
        await finish(editor.flush());
        final positions = {
          for (final node in editor.graph) node.id: node.position,
        };
        await tester.pumpWidget(const SizedBox());
        await finish(editor.dispose());
        final reopened = await finish(
          app.pulseScreenViewModel.openCanvas(board),
        );
        try {
          expect(reopened.graph, hasLength(7));
          expect(reopened.nodeById(goal)!.parentId, sphere.id);
          expect(reopened.nodeById(project)!.parentId, goal);
          expect(reopened.nodeById(task)!.parentId, project);
          expect(reopened.nodeById(subtask)!.parentId, task);
          expect(reopened.nodeById(nested)!.parentId, subtask);
          expect(reopened.nodeById(spare)!.parentId, project);
          for (final node in reopened.graph) {
            expect(node.position, positions[node.id]);
          }
          expect(
            reopened.graph.any((node) => node.id.startsWith('draft:')),
            isFalse,
          );
        } finally {
          await finish(reopened.dispose());
        }
        expect(tester.takeException(), isNull);
      } finally {
        await disposeTestApp(tester, app);
      }
    },
  );
}
