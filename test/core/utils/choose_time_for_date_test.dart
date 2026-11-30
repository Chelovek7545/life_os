import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/app_localizations.dart';

Widget createTestWidget(Widget child, {Locale? locale}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
    home: Scaffold(body: child),
  );
}

void main() {
  group('chooseTimeForDate', () {
    testWidgets(
      'clear time updates in an open picker when the language changes',
      (tester) async {
        final opener = Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () =>
                  chooseTimeForDate(context, DateTime(2024, 6, 15, 9, 30)),
              child: const Text('pick'),
            ),
          ),
        );
        await tester.pumpWidget(
          createTestWidget(opener, locale: const Locale('ru')),
        );
        await tester.tap(find.text('pick'));
        await tester.pumpAndSettle();

        final clear = find.byKey(const Key('clear-time-picker'));
        expect(
          find.descendant(of: clear, matching: find.text('Убрать время')),
          findsOneWidget,
        );
        await tester.pumpWidget(
          createTestWidget(opener, locale: const Locale('en')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: clear, matching: find.text('Clear time')),
          findsOneWidget,
        );
      },
    );

    testWidgets('hides clear button for date-only', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => chooseTimeForDate(
                  context,
                  DateTime(2024, 6, 15, 0, 0, 0, 1),
                ),
                child: const Text('pick'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('pick'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('clear-time-picker')), findsNothing);
    });

    testWidgets('tapping clear returns startOfDay', (tester) async {
      DateTime? result;
      await tester.pumpWidget(
        createTestWidget(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () async {
                  result = await chooseTimeForDate(
                    context,
                    DateTime(2024, 6, 15, 9, 30),
                  );
                },
                child: const Text('pick'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('pick'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('clear-time-picker')));
      await tester.pumpAndSettle();

      expect(result, DateTime(2024, 6, 15, 0, 0, 0, 1));
    });

    testWidgets('positions clear button centered above the dialog', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () =>
                    chooseTimeForDate(context, DateTime(2024, 6, 15, 9, 30)),
                child: const Text('pick'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('pick'));
      await tester.pumpAndSettle();

      final screenSize = tester.getSize(find.byType(Scaffold));
      final buttonRect = tester.getRect(
        find.byKey(const Key('clear-time-picker')),
      );

      expect(buttonRect.bottom, lessThan(screenSize.height / 2));
      expect(
        (buttonRect.center.dx - screenSize.width / 2).abs(),
        lessThan(120),
      );
    });
  });
}
