import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/features/tasks/presentation/components/duration_task_strip.dart';
import '../../../../test_helpers.dart';

void main() {
  final first = DateTime(2026, 12, 21);
  final task = Task.blank().copyWith(
    title: 'Move this range',
    startsAt: Wrapped(DateTime(2026, 12, 22, 9, 15)),
    endsAt: Wrapped(DateTime(2026, 12, 24, 18, 30)),
  );
  final body = find.byKey(ValueKey(('duration.move', task.id)));

  Future<void> mount(
    WidgetTester tester,
    Future<void> Function(Task, DateTime, DateTime) change, {
    ValueChanged<Task>? open,
    Future<void> Function(Task)? create,
  }) async {
    await tester.pumpWidget(
      createTestWidget(
        child: Align(
          alignment: Alignment.topLeft,
          child: DurationTaskStrip(
            tasks: [task],
            firstDay: first,
            dayCount: 7,
            columnWidth: 100,
            onChanged: change,
            onOpen: open ?? (_) {},
            onCreate: create,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (days, kind) in [
    (2, PointerDeviceKind.mouse),
    (-1, PointerDeviceKind.touch),
  ]) {
    testWidgets('immediate drag moves whole range by $days days with $kind', (
      tester,
    ) async {
      final saved = <(DateTime, DateTime)>[];
      var opens = 0, creates = 0;
      await mount(
        tester,
        (_, from, to) async => saved.add((from, to)),
        open: (_) => opens++,
        create: (_) async => creates++,
      );
      final before = tester.getRect(body);
      final gesture = await tester.startGesture(
        tester.getCenter(body),
        kind: kind,
      );
      await gesture.moveBy(Offset(days * 100, 0));
      await tester.pump();
      final preview = tester.getRect(body);
      expect(preview.left, closeTo(before.left + days * 100, .1));
      expect(preview.width, before.width);
      expect(saved, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(saved, [
        (
          DateTime(2026, 12, 22 + days, 9, 15),
          DateTime(2026, 12, 24 + days, 18, 30),
        ),
      ]);
      expect(
        saved.single.$2.difference(saved.single.$1),
        task.endsAt!.difference(task.startsAt!),
      );
      expect(opens, 0);
      expect(creates, 0);
      expect(find.byKey(const ValueKey('duration.create-ghost')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tap opens and cancelled move does not save', (tester) async {
    var writes = 0, opens = 0;
    await mount(tester, (_, from, to) async => writes++, open: (_) => opens++);
    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(opens, 1);
    final before = tester.getRect(body);
    final drag = await tester.startGesture(tester.getCenter(body));
    await drag.moveBy(const Offset(100, 0));
    await tester.pump();
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getRect(body), before);
    expect(writes, 0);
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed move restores original range', (tester) async {
    var writes = 0;
    await mount(tester, (_, from, to) async {
      writes++;
      throw StateError('write failed');
    });
    final before = tester.getRect(body);
    final gesture = await tester.startGesture(tester.getCenter(body));
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(tester.getRect(body).left, before.left + 100);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(tester.getRect(body), before);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
