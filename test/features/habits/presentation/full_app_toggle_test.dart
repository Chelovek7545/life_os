import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habits_api/habits_api.dart';
import 'package:life_os/app.dart';
import 'package:life_os/l10n/l10n.dart';

import '../../../app/today_composition_test.dart' show pumpStorage;
import '../../../support/test_app.dart';

void main() {
  testWidgets('Pulse saves habit completion for the day that was tapped', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = (await tester.runAsync(createTestApp))!;
    final day = container.habitsViewModel.selectedDate;
    final yesterday = DateUtils.addDaysToDate(day, -1);
    final habit = Habit.create(
      title: 'Read',
      type: const MorningHabit(),
      schedule: HabitSchedule(daysOfWeek: [yesterday.weekday, day.weekday]),
    ).copyWith(createdAt: yesterday);

    Future<HabitEntryStatus?> readStatus(DateTime date) async {
      final entry = await tester.runAsync(
        () => container.habitsDao.getEntry(habit.id, formatDateKey(date)),
      );
      return entry?.status;
    }

    try {
      await tester.runAsync(() => container.habitsRepository.addHabit(habit));
      container.navigation.open('pulse');

      final title = find.text(habit.title);
      for (final size in [const Size(390, 844), const Size(1400, 1000)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(MyApp(diContainer: container));
        await pumpStorage(tester);
        expect(title, findsOneWidget);
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        expect(title.hitTestable(), findsOneWidget);

        await tester.tap(title);
        await pumpStorage(tester);
        expect(await readStatus(day), HabitEntryStatus.completed);

        await tester.tap(title);
        await pumpStorage(tester);
        expect(await readStatus(day), HabitEntryStatus.pending);
      }

      final dateLabel = tester.element(title).dateFormat('yMMMd');
      final pastCell = find.bySemanticsLabel(dateLabel.format(yesterday));
      expect(pastCell.hitTestable(), findsOneWidget);
      await tester.tap(pastCell);
      await pumpStorage(tester);
      expect(await readStatus(yesterday), HabitEntryStatus.completed);
      expect(await readStatus(day), HabitEntryStatus.pending);
      expect(find.text('50%'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(dateLabel.format(day)));
      await pumpStorage(tester);
      expect(await readStatus(day), HabitEntryStatus.completed);
      expect(find.text('100%'), findsOneWidget);

      await tester.tap(pastCell);
      await pumpStorage(tester);
      expect(await readStatus(yesterday), HabitEntryStatus.pending);
      expect(await readStatus(day), HabitEntryStatus.completed);
      expect(find.text('50%'), findsOneWidget);
    } finally {
      await disposeTestApp(tester, container);
    }
  });
}
