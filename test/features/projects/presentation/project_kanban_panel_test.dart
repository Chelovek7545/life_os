import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'package:life_os/features/tasks/presentation/components/task_kanban_board.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:tasks_api/tasks_api.dart';

void main() {
  testWidgets(
    'project board keeps its header and tools fixed on small screens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final project = Project.create(name: 'Компактный канбан');
      final tasks = [
        for (var index = 0; index < 30; index++)
          Task.blank().copyWith(
            title: 'Задача $index',
            projectId: Wrapped(project.id),
          ),
      ];
      final tree = ProjectTree([project], tasks);
      var scale = 1.0;
      Widget host() => MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: ProjectDetailsPanel(
            tree: tree,
            projectId: project.id,
            onClose: () {},
            onEdit: (_) {},
            onOpenTask: (_) {},
            onTaskStatus: (_, _) async => throw StateError('write failed'),
          ),
        ),
      );
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('projects.details.tab.1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('projects.details.task-view.kanban')),
      );
      await tester.pumpAndSettle();
      final header = find.byKey(const ValueKey('projects.details.header'));
      final tabs = find.byKey(const ValueKey('projects.details.tabs'));
      final filters = find.byKey(const ValueKey('projects.details.filters'));
      final sort = find.byKey(const ValueKey('projects.details.sort'));
      final mode = find.byKey(const ValueKey('projects.details.task-view'));
      final column = find.byKey(
        const ValueKey(('kanban.list', TaskStatus.open)),
      );
      for (final (size, textScale) in [
        (const Size(360, 800), 1.0),
        (const Size(320, 640), 2.0),
        (const Size(900, 620), 1.0),
        (const Size(360, 340), 1.0),
      ]) {
        tester.view.physicalSize = size;
        scale = textScale;
        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
        final headerRect = tester.getRect(header);
        final tabsRect = tester.getRect(tabs);
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: column, matching: find.byType(Scrollable)),
        );
        scroll.position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.dragFrom(
          tester.getTopLeft(column) +
              Offset(100, tester.getSize(column).height * .8),
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        expect(scroll.position.pixels, greaterThan(0));
        expect(tester.getRect(header), headerRect);
        expect(tester.getRect(tabs), tabsRect);
        for (final control in [mode, filters, sort]) {
          expect(tester.getCenter(control).dy, closeTo(tabsRect.center.dy, 1));
          expect(tester.getTopLeft(control).dx, greaterThan(tabsRect.right));
        }
        expect(find.byType(StretchingOverscrollIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.drag(
        find.byKey(const ValueKey('tasks.kanban')),
        const Offset(-900, 0),
      );
      await tester.pumpAndSettle();
      expect(
        find
            .byKey(const ValueKey(('kanban.column', TaskStatus.done)))
            .hitTestable(),
        findsOneWidget,
      );
      final board = tester.widget<TaskKanbanBoard>(
        find.byType(TaskKanbanBoard),
      );
      board.onMove(tasks.first, TaskStatus.done);
      await tester.pumpAndSettle();
      expect(
        find.text('Не удалось сохранить изменения. Повторите попытку.'),
        findsOneWidget,
      );
      expect(board.items.first.task.status, TaskStatus.open);
      expect(tester.takeException(), isNull);
    },
  );
}
