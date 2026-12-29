import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_board.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/pulse_dashboard_header.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (size, scale, language) in [
    (const Size(1280, 900), 1.0, 'ru'),
    (const Size(1280, 900), 1.0, 'en'),
    (const Size(1920, 1000), 1.7, 'ru'),
    (const Size(390, 844), 1.0, 'ru'),
    (const Size(390, 844), 1.7, 'ru'),
    (const Size(700, 360), 1.7, 'en'),
  ]) {
    testWidgets('Pulse centers its date at $size / $scale / $language', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: PulseBoard(
              widgets: const [],
              header: (context, tools) => PulseDashboardHeader(
                date: DateTime(2026, 12, 29),
                onDate: (_) {},
                tools: tools,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byType(PulseDashboardHeader);
      final l10n = AppLocalizations.of(tester.element(header))!;
      final date = find.byKey(const ValueKey('pulse.header.date'));
      final greeting = find.byKey(const ValueKey('pulse.header.greeting'));
      final controls = find.byKey(
        const ValueKey('pulse.board.layout-controls'),
      );
      void checkGeometry() {
        expect(
          tester.getCenter(greeting).dy,
          closeTo(tester.getCenter(date).dy, 1),
        );
        expect(
          tester.getCenter(controls).dy,
          closeTo(tester.getCenter(date).dy, 1),
        );
        if (size.width - 36 >= 1000 * scale) {
          expect(tester.getCenter(date).dx, closeTo(size.width / 2, 1));
          expect(tester.getTopRight(controls).dx, closeTo(size.width - 18, 1));
        } else {
          expect(
            find.descendant(
              of: header,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is SingleChildScrollView &&
                    widget.scrollDirection == Axis.horizontal,
              ),
            ),
            findsOneWidget,
          );
        }
        expect(
          tester.getRect(controls).overlaps(tester.getRect(date)),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      }

      checkGeometry();
      expect(find.byTooltip(l10n.pulseWidgetLibrary), findsNothing);
      await tester.ensureVisible(find.text(l10n.layoutEdit));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.layoutEdit));
      await tester.pumpAndSettle();
      checkGeometry();
      expect(find.byTooltip(l10n.pulseWidgetLibrary), findsOneWidget);
      await tester.ensureVisible(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(find.byTooltip(l10n.pulseWidgetLibrary), findsNothing);
      checkGeometry();
    });
  }
}
