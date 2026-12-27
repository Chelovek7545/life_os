import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/month_calendar.dart';

void main() {
  testWidgets('standalone month selects dates across the year boundary', (
    tester,
  ) async {
    DateTime? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: MonthCalendar(
              month: DateTime(2026, 12),
              selectedDate: DateTime(2026, 12, 17),
              today: DateTime(2026, 12, 22),
              onDaySelected: (day) => selection = day,
            ),
          ),
        ),
      ),
    );
    Finder day(DateTime date) => find.byKey(ValueKey(('month.day', date)));
    final monday = day(DateTime(2026, 11, 30));
    final sunday = day(DateTime(2027, 1, 3));
    expect(tester.getCenter(monday).dx, lessThan(tester.getCenter(sunday).dx));
    expect(tester.getCenter(monday).dy, lessThan(tester.getCenter(sunday).dy));
    await tester.tap(sunday);
    expect(selection, DateTime(2027, 1, 3));
    await tester.tap(day(DateTime(2026, 12, 18)));
    expect(selection, DateTime(2026, 12, 18));
    expect(tester.takeException(), isNull);
  });
}
