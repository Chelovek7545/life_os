import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habits_api/habits_api.dart';
import 'package:life_os/features/habits/presentation/widgets/habit_calendar_map.dart';
import 'package:life_os/l10n/app_localizations.dart';

void main() {
  group('HabitCalendarMap', () {
    final now = DateTime.now();
    final habit = Habit(
      id: 'h-1',
      title: 'Read',
      type: const MorningHabit(),
      schedule: HabitSchedule(daysOfWeek: kAllWeekdays),
      colorHex: '#4FC3F7',
      createdAt: DateTime(now.year, now.month, 1),
      updatedAt: DateTime.now(),
    );

    Widget createMap({
      Set<String>? completed,
      Locale locale = const Locale('en'),
    }) {
      return MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HabitCalendarMap(
            habit: habit,
            completedDateKeys: completed ?? const {},
          ),
        ),
      );
    }

    testWidgets('renders current month title', (tester) async {
      await tester.pumpWidget(createMap());
      await tester.pump();

      const monthNames = [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ];
      expect(
        find.text('${monthNames[now.month - 1]} ${now.year}'),
        findsOneWidget,
      );
    });

    testWidgets('shows completed days count', (tester) async {
      final yesterday = now.subtract(const Duration(days: 1));
      await tester.pumpWidget(
        createMap(completed: {formatDateKey(yesterday), formatDateKey(now)}),
      );
      await tester.pump();

      expect(find.text('2 days'), findsOneWidget);
    });

    testWidgets('uses Russian plural forms for the count', (tester) async {
      for (final (count, label) in [
        (1, '1 день'),
        (2, '2 дня'),
        (5, '5 дней'),
      ]) {
        await tester.pumpWidget(
          createMap(
            locale: const Locale('ru'),
            completed: {
              for (var offset = 0; offset < count; offset++)
                formatDateKey(DateTime(now.year, now.month, now.day - offset)),
            },
          ),
        );
        await tester.pump();
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('shows habit title and icon', (tester) async {
      await tester.pumpWidget(createMap());
      await tester.pump();

      expect(find.text('Read'), findsOneWidget);
      expect(find.byIcon(Icons.task_alt), findsOneWidget);
    });
  });
}
