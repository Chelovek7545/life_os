import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/tasks/presentation/components/date_header.dart';
import 'package:life_os/l10n/app_localizations.dart';

Widget createTestWidget(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData.dark(),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('DateHeader', () {
    testWidgets('animates TODAY and moves the date within a fixed badge', (
      tester,
    ) async {
      final today = DateTime.now();
      Future<void> mount(DateTime date) => tester.pumpWidget(
        createTestWidget(
          DateHeader(
            anchorDate: date,
            title: '21.12.2026',
            onDateChange: (_) {},
          ),
        ),
      );
      final date = find.byKey(const ValueKey('date-header.date'));
      final label = find.text('TODAY');
      final badge = find.byType(TextButton);
      void expectLabelAnimating() {
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: label, matching: find.byType(FadeTransition)).first,
        );
        final size = tester.widget<SizeTransition>(
          find.ancestor(of: label, matching: find.byType(SizeTransition)).first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 1));
        expect(size.sizeFactor.value, inExclusiveRange(0, 1));
      }

      await mount(today);
      await tester.pumpAndSettle();
      final originalBadge = tester.getRect(badge);
      final todayY = tester.getCenter(date).dy;
      final centeredY = originalBadge.center.dy;
      expect(todayY, greaterThan(centeredY));

      await mount(DateUtils.addDaysToDate(today, 1));
      expect(tester.getCenter(date).dy, todayY);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(badge), originalBadge);
      expect(tester.getCenter(date).dy, inExclusiveRange(centeredY, todayY));
      expectLabelAnimating();
      await tester.pumpAndSettle();
      expect(label, findsNothing);
      expect(tester.getCenter(date).dy, closeTo(centeredY, .01));

      await mount(today);
      expect(tester.getCenter(date).dy, closeTo(centeredY, .01));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(badge), originalBadge);
      expect(tester.getCenter(date).dy, inExclusiveRange(centeredY, todayY));
      expectLabelAnimating();
      await tester.pumpAndSettle();
      expect(tester.getCenter(date).dy, closeTo(todayY, .01));
      expect(tester.getRect(badge), originalBadge);
      expect(tester.takeException(), isNull);
    });

    for (final width in [250.0, 1000.0]) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'keeps badge size and centers other dates at width $width, scale $scale',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width, 800);
            addTearDown(tester.view.reset);
            final today = DateTime.now();
            Future<void> mount(DateTime date) => tester.pumpWidget(
              createTestWidget(
                MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: DateHeader(
                    anchorDate: date,
                    title: '21.12.2026',
                    onDateChange: (_) {},
                  ),
                ),
              ),
            );
            await mount(today);
            await tester.pumpAndSettle();
            final badge = find.byType(TextButton);
            final todayRect = tester.getRect(badge);
            await mount(DateUtils.addDaysToDate(today, 1));
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.getRect(badge), todayRect);
            await tester.pumpAndSettle();
            expect(find.text('TODAY'), findsNothing);
            expect(tester.getRect(badge), todayRect);
            final dateText = find.byKey(const ValueKey('date-header.date'));
            expect(
              tester.getCenter(dateText).dx,
              closeTo(todayRect.center.dx, .01),
            );
            expect(
              tester.getCenter(dateText).dy,
              closeTo(todayRect.center.dy, .01),
            );
            await mount(today);
            await tester.pumpAndSettle();
            expect(tester.getRect(badge), todayRect);
            expect(find.text('TODAY'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('keeps the badge width when TODAY is wider than its title', (
      tester,
    ) async {
      final today = DateTime.now();
      Future<void> mount(DateTime date) => tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: date, title: '21', onDateChange: (_) {}),
        ),
      );
      await mount(today);
      await tester.pumpAndSettle();
      final badge = find.byType(TextButton);
      final original = tester.getSize(badge);
      await mount(DateUtils.addDaysToDate(today, 1));
      await tester.pumpAndSettle();
      expect(tester.getSize(badge), original);
      expect(
        tester.getCenter(find.byKey(const ValueKey('date-header.date'))),
        tester.getCenter(badge),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps the date button compact on wide and narrow screens', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1500, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: DateTime.now(), onDateChange: (_) {}),
        ),
      );

      final button = find.byType(TextButton);
      expect(tester.getSize(button).width, lessThan(400));
      expect(tester.getCenter(button).dx, closeTo(750, .01));

      tester.view.physicalSize = const Size(250, 700);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DateHeader)).width,
        lessThanOrEqualTo(250),
      );
      expect(tester.getCenter(button).dx, closeTo(125, .01));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders formatted date', (tester) async {
      final date = DateTime(2024, 7, 15);
      await tester.pumpWidget(
        createTestWidget(DateHeader(anchorDate: date, onDateChange: (_) {})),
      );

      expect(find.text('7/15/2024'), findsOneWidget);
    });

    testWidgets('shows TODAY when anchorDate is today', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: DateTime.now(), onDateChange: (_) {}),
        ),
      );

      expect(find.text('TODAY'), findsOneWidget);
    });

    testWidgets('hides TODAY when anchorDate is not today', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: DateTime(2023, 1, 1), onDateChange: (_) {}),
        ),
      );

      expect(find.text('TODAY'), findsNothing);
    });

    testWidgets('renders left and right chevron icons', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: DateTime.now(), onDateChange: (_) {}),
        ),
      );

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    });

    testWidgets('calls onDateChange with previous day on left chevron', (
      tester,
    ) async {
      DateTime? result;
      final date = DateTime(2024, 6, 15);
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: date, onDateChange: (d) => result = d),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(result, DateTime(2024, 6, 14));
    });

    testWidgets('calls onDateChange with next day on right chevron', (
      tester,
    ) async {
      DateTime? result;
      final date = DateTime(2024, 6, 15);
      await tester.pumpWidget(
        createTestWidget(
          DateHeader(anchorDate: date, onDateChange: (d) => result = d),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(result, DateTime(2024, 6, 16));
    });
  });
}
