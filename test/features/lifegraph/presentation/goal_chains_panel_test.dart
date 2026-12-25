import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goals_api/goals_api.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/goal_chains_panel.dart';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../../support/test_app.dart';

void main() {
  testWidgets(
    'shared goals filter chains by canvas and show one live progress',
    (tester) async {
      final shared = Goal.create(name: 'Общая', sphereId: '', color: '#42A5F5');
      final first = Goal.create(name: 'Первая', sphereId: '');
      final second = Goal.create(name: 'Вторая', sphereId: '');
      final other = Goal.create(name: 'Отдельная', sphereId: '');
      final end = Goal.create(name: 'Конец', sphereId: '');
      final app = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        for (final goal in [shared, first, second, other, end]) {
          await app.goalsRepository.addGoal(goal);
        }
        final project = Project.create(name: 'Work', goalId: shared.id);
        await app.projectsRepository.addProject(project);
        for (final status in [TaskStatus.done, TaskStatus.inProgress]) {
          await app.tasksRepository.addTask(
            Task.blank().copyWith(
              title: status.name,
              status: status,
              projectId: Wrapped(project.id),
            ),
          );
        }
        final model = app.pulseScreenViewModel;
        for (final (title, from, to) in [
          ('Карьера', first, shared),
          ('Финансы', shared, second),
          ('Спорт', other, end),
        ]) {
          final canvas = await model.createCanvas(title: title);
          final graph = await model.openCanvas(canvas);
          await graph.addCanvasEntity(from.id, Offset.zero);
          await graph.addCanvasEntity(to.id, const Offset(300, 0));
          await graph.connectCanvasCards(
            from.id,
            to.id,
            linkType: GraphLinkType.sequence,
          );
          await graph.dispose();
        }
        await model.reloadCanvases();
        return app;
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: GoalChainsPanel(model: app.pulseScreenViewModel),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Канвас «Карьера» ↗'), findsOneWidget);
      expect(find.text('Канвас «Финансы» ↗'), findsOneWidget);
      expect(find.text('Канвас «Спорт» ↗'), findsOneWidget);
      expect(find.text('50%'), findsNWidgets(2));
      const goalColor = Color(0xFF42A5F5);
      final progressBars = tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .where((bar) => bar.value == .5);
      expect(progressBars, hasLength(2));
      expect(progressBars.map((bar) => bar.color), everyElement(goalColor));
      expect(
        tester
            .widgetList<Icon>(find.byIcon(Icons.link))
            .map((icon) => icon.color),
        everyElement(goalColor),
      );
      final sharedLink = find.byTooltip('Показать все цепочки этой цели').first;
      await tester.ensureVisible(sharedLink);
      await tester.tap(sharedLink);
      await tester.pumpAndSettle();
      expect(find.text('Общая цель'), findsOneWidget);
      expect(find.text('2 канваса'), findsOneWidget);
      expect(find.text('Канвас «Карьера» ↗'), findsOneWidget);
      expect(find.text('Канвас «Финансы» ↗'), findsOneWidget);
      expect(find.text('Канвас «Спорт» ↗'), findsNothing);
      expect(find.text('50%'), findsNWidgets(2));
      expect(
        tester
            .widgetList<Material>(find.byType(Material))
            .where(
              (material) => material.color == goalColor.withValues(alpha: .13),
            ),
        hasLength(2),
      );
      final chip = tester.widget<InputChip>(find.byType(InputChip));
      chip.onDeleted!();
      await tester.pumpAndSettle();
      expect(find.text('Канвас «Спорт» ↗'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final destination = find.text(second.name).last;
      await tester.ensureVisible(destination);
      await tester.tap(destination);
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(LifeGraphScreen).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      await tester.pumpAndSettle();
      expect(find.byType(LifeGraphScreen), findsOneWidget);
      final view = find.byType(graph.GraphView);
      final camera = tester.widget<graph.GraphView>(view).camera!;
      expect(
        camera.screenBoundsOfNode(second.id)?.center.dx,
        closeTo(tester.getCenter(view).dx, 2),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
