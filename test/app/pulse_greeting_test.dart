import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/pulse_greeting.dart';
import 'package:life_os/l10n/app_localizations.dart';

void main() {
  Widget greetings(String language) => MaterialApp(
    locale: Locale(language),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Scaffold(
      body: Column(
        children: [
          PulseGreetingText(name: ' Alex '),
          PulseGreetingText(name: '  '),
        ],
      ),
    ),
  );

  for (final (language, phrases) in [
    ('ru', ['Доброе утро', 'Добрый день', 'Добрый вечер', 'Доброй ночи']),
    ('en', ['Good Morning', 'Good Day', 'Good Evening', 'Good Night']),
  ]) {
    testWidgets(
      'updates at each local boundary and across midnight ($language)',
      (tester) async {
        var now = DateTime(2026, 12, 31, 4, 59, 59);
        await withClock(Clock(() => now), () async {
          await tester.pumpWidget(greetings(language));
          void check(String phrase) {
            expect(find.text('$phrase, Alex!'), findsOneWidget);
            expect(find.text('$phrase!'), findsOneWidget);
          }

          check(phrases.last);
          for (final (index, hour) in [5, 12, 18, 23, 29].indexed) {
            final next = DateTime(2026, 12, 31, hour);
            final until = next.difference(now);
            now = next;
            await tester.pump(until);
            check(phrases[index % 4]);
          }
        });
      },
    );
  }

  testWidgets('rechecks the local clock and reschedules on resume', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 1, 8);
    await withClock(Clock(() => now), () async {
      await tester.pumpWidget(greetings('ru'));
      expect(find.text('Доброе утро!'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = DateTime(2026, 10, 1, 22, 59, 59);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Добрый вечер!'), findsOneWidget);
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Доброй ночи!'), findsOneWidget);
    });
  });
}
