import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/task_card.dart';
import 'package:life_os/core/ui/task_drag.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:tasks_api/tasks_api.dart';

import '../../features/tasks/support/memory_tasks.dart';

void main() {
  final task = Task.blank().copyWith(title: 'Move this task');
  const targetKey = ValueKey('drop-target');

  Widget buildTestApp({
    bool compact = false,
    bool enabled = true,
    WorkLogsApi? workLogs,
    ScrollController? scrollController,
    VoidCallback? onTap,
    VoidCallback? onCheckChanged,
    VoidCallback? onDragStarted,
    VoidCallback? onDragEnd,
    ValueChanged<TaskDrag>? onAccept,
  }) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 300,
            height: 500,
            child: SingleChildScrollView(
              controller: scrollController,
              child: Column(
                children: [
                  TaskDraggable(
                    task: task,
                    enabled: enabled,
                    onDragStarted: onDragStarted,
                    onDragEnd: onDragEnd,
                    child: TaskCard(
                      task: task,
                      workLogs: workLogs,
                      compact: compact,
                      onTap: onTap,
                      onCheckChanged: onCheckChanged,
                      onSelected: () {},
                      onDelete: () {},
                      swipeToDelete: false,
                    ),
                  ),
                  const SizedBox(key: ValueKey('next-task'), height: 80),
                  const SizedBox(height: 1000),
                ],
              ),
            ),
          ),
          DragTarget<TaskDrag>(
            onAcceptWithDetails: (details) => onAccept?.call(details.data),
            builder: (_, _, _) =>
                const SizedBox(key: targetKey, width: 200, height: 300),
          ),
        ],
      ),
    ),
  );

  for (final kind in [
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.mouse,
  ]) {
    for (final compact in [false, true]) {
      for (final firstMove in [
        const Offset(40, 0),
        const Offset(-40, 0),
        const Offset(0, 40),
      ]) {
        testWidgets('drags ${compact ? 'compact' : 'regular'} card with $kind '
            'with $firstMove movement', (tester) async {
          var starts = 0;
          var ends = 0;
          var taps = 0;
          TaskDrag? accepted;
          await tester.pumpWidget(
            buildTestApp(
              compact: compact,
              onTap: () => taps++,
              onDragStarted: () => starts++,
              onDragEnd: () => ends++,
              onAccept: (drag) => accepted = drag,
            ),
          );

          final gesture = await tester.startGesture(
            tester.getCenter(find.text(task.title)),
            kind: kind,
          );
          expect(starts, 0);
          if (kind != PointerDeviceKind.mouse) {
            await tester.pump(
              kLongPressTimeout - const Duration(milliseconds: 1),
            );
            expect(starts, 0);
            await tester.pump(const Duration(milliseconds: 1));
            expect(starts, 1);
          }
          await gesture.moveBy(firstMove);
          await tester.pump();
          expect(starts, 1);

          await gesture.moveTo(tester.getCenter(find.byKey(targetKey)));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();

          expect(accepted?.task.id, task.id);
          expect(ends, 1);
          expect(taps, 0);
        });
      }
    }
  }

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
    testWidgets('a quick $kind swipe over a card scrolls instead of dragging', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var starts = 0;
      var taps = 0;
      await tester.pumpWidget(
        buildTestApp(
          scrollController: scroll,
          onDragStarted: () => starts++,
          onTap: () => taps++,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(task.title)),
        kind: kind,
      );
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump(kLongPressTimeout);
      expect(scroll.offset, greaterThan(0));
      expect(starts, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(starts, 0);
      expect(taps, 0);
    });
  }

  testWidgets('touch and mouse keep their own activation on the same card', (
    tester,
  ) async {
    var starts = 0;
    await tester.pumpWidget(buildTestApp(onDragStarted: () => starts++));
    for (final kind in [
      PointerDeviceKind.mouse,
      PointerDeviceKind.touch,
      PointerDeviceKind.mouse,
      PointerDeviceKind.stylus,
    ]) {
      final previousStarts = starts;
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(task.title)),
        kind: kind,
      );
      if (kind != PointerDeviceKind.mouse) {
        await tester.pump(kLongPressTimeout - const Duration(milliseconds: 1));
        expect(starts, previousStarts);
        await tester.pump(const Duration(milliseconds: 1));
      }
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(starts, previousStarts + 1);
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('removing a card cancels a pending touch hold', (tester) async {
    var starts = 0;
    await tester.pumpWidget(buildTestApp(onDragStarted: () => starts++));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(task.title)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(kLongPressTimeout);
    await gesture.up();
    expect(starts, 0);
    expect(tester.takeException(), isNull);
  });

  for (final cancel in [true, false]) {
    testWidgets(
      'drag preserves expanded card and scroll position (cancel: $cancel)',
      (tester) async {
        final logs = MemoryWorkLogs();
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await logs.addWorkLog(
          WorkLog(
            id: 'log',
            taskId: task.id,
            status: 1,
            date: DateTime(2026, 12, 2),
            description: 'Expanded work log',
          ),
        );
        await tester.pumpWidget(
          buildTestApp(workLogs: logs, scrollController: scroll),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('task.worklogs.toggle')));
        await tester.pumpAndSettle();
        scroll.jumpTo(12);
        await tester.pump();

        final source = find.byType(TaskCard);
        final next = find.byKey(const ValueKey('next-task'));
        final sourceRect = tester.getRect(source);
        final nextRect = tester.getRect(next);
        final scrollOffset = scroll.offset;
        void expectStableList() {
          expect(tester.getRect(source), sourceRect);
          expect(tester.getRect(next), nextRect);
          expect(scroll.offset, scrollOffset);
          expect(find.text('Expanded work log'), findsOneWidget);
          expect(logs.watches, 1);
        }

        final gesture = await tester.startGesture(
          tester.getCenter(find.text(task.title)),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveBy(const Offset(40, 0));
        await tester.pump();
        expectStableList();
        await gesture.moveTo(tester.getCenter(find.byKey(targetKey)));
        for (final elapsed in [16, 100, 300]) {
          await tester.pump(Duration(milliseconds: elapsed));
          expectStableList();
        }
        if (cancel) {
          await gesture.cancel();
        } else {
          await gesture.up();
        }
        await tester.pump();
        expectStableList();
        await tester.pumpAndSettle();
        expectStableList();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(logs.listeners, isEmpty);
      },
    );
  }

  testWidgets('tap and checkbox keep working without starting a drag', (
    tester,
  ) async {
    var taps = 0;
    var checks = 0;
    var starts = 0;
    await tester.pumpWidget(
      buildTestApp(
        onTap: () => taps++,
        onCheckChanged: () => checks++,
        onDragStarted: () => starts++,
      ),
    );

    await tester.tap(find.text(task.title));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckDot));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(checks, 1);
    expect(starts, 0);
  });

  testWidgets('disabled source cannot be dragged', (tester) async {
    var starts = 0;
    TaskDrag? accepted;
    await tester.pumpWidget(
      buildTestApp(
        enabled: false,
        onDragStarted: () => starts++,
        onAccept: (drag) => accepted = drag,
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text(task.title)),
    );
    await tester.pump(kLongPressTimeout);
    await gesture.moveTo(tester.getCenter(find.byKey(targetKey)));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(starts, 0);
    expect(accepted, isNull);
  });
}
