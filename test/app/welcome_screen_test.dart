import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/pulse_intro.dart';
import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_board_layout.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/settings/welcome_screen.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  final name = find.byKey(const ValueKey('welcome.name'));
  final blue = find.byKey(const ValueKey('accent-preset-#3B82F6'));
  final greeting = find.byKey(const ValueKey('pulse.header.greeting'));
  final flight = find.byKey(const ValueKey('pulse.intro.flight'));

  testWidgets('explicit welcome leaves the saved profile and layouts intact', (
    tester,
  ) async {
    final app = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      await SettingsService.init();
      await SettingsService.setDisplayName('Saved name');
      await app.pulseLayouts.write(
        PulseBoardLayouts(PulseBoardLayout.daily, {}),
      );
      return app;
    }))!;
    try {
      expect(SettingsService.needsWelcome, isFalse);
      await tester.pumpWidget(MyApp(diContainer: app, showWelcome: true));
      await pumpStorage(tester);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(tester.widget<TextField>(name).controller!.text, 'Saved name');
      expect(SettingsService.displayName.value, 'Saved name');
      expect(
        (await app.pulseLayouts.read())!.active.toJson(),
        PulseBoardLayout.daily.toJson(),
      );
    } finally {
      await disposeTestApp(tester, app);
    }
  });

  Future<DependencyContainer> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final app = (await tester.runAsync(() async {
      final app = await createTestApp(firstLaunch: true, enableObsidian: false);
      await SettingsService.init();
      return app;
    }))!;
    await tester.pumpWidget(MyApp(diContainer: app));
    await pumpStorage(tester);
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(greeting, findsNothing);
    return app;
  }

  testWidgets(
    'skip discards the draft and remembers an anonymous profile',
    (tester) => withClock(Clock.fixed(DateTime(2026, 12, 31, 14)), () async {
      final app = await launch(tester);
      try {
        final initial = SettingsService.accentColor.value;
        final initialTheme = SettingsService.themeMode.value;
        await tester.tap(find.byKey(const ValueKey('welcome.theme')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('welcome.theme.light')));
        await tester.pumpAndSettle();
        expect(Theme.of(tester.element(name)).brightness, Brightness.light);
        expect(SettingsService.themeMode.value, initialTheme);
        await tester.enterText(name, 'Alex');
        await tester.tap(blue);
        await tester.tap(find.text('Daily plan'));
        await tester.pump();
        expect(find.text('Good Day, Alex!'), findsOneWidget);
        await tester.tap(find.text('Skip'));
        await tester.pump();
        await tester.pump();
        expect(find.byType(PulseIntro), findsNothing);
        await pumpStorage(tester);
        expect(find.byType(WelcomeScreen), findsNothing);
        expect(tester.widget<Text>(greeting).data, 'Good Day!');
        await SettingsService.init();
        expect(SettingsService.needsWelcome, isFalse);
        expect(SettingsService.displayName.value, isEmpty);
        expect(SettingsService.accentColor.value, initial);
        expect(SettingsService.themeMode.value, initialTheme);
        expect(await app.pulseLayouts.read(), isNull);
      } finally {
        await disposeTestApp(tester, app);
      }
    }),
  );

  for (final size in [const Size(1400, 960), const Size(390, 844)]) {
    testWidgets(
      'greeting lands in the header as tiles appear at $size',
      (tester) => withClock(Clock.fixed(DateTime(2026, 12, 31, 14)), () async {
        final app = await launch(tester);
        try {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          await tester.enterText(name, 'Alex');
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Get started'));
          await tester.pumpAndSettle();
          final visibleStart = tester.getTopLeft(find.text('Good Day, Alex!'));
          await tester.tap(find.text('Get started'));
          await tester.pump();
          await tester.pump();
          expect(flight, findsOneWidget);
          expect(tester.getTopLeft(flight), visibleStart);
          double opacity(String id) {
            final tile = find.byKey(ValueKey('pulse.board.tile.$id'));
            final fade = find.descendant(
              of: tile,
              matching: find.byType(FadeTransition),
            );
            return tester.widget<FadeTransition>(fade.first).opacity.value;
          }

          expect(opacity('annual-goals'), 0);
          await tester.pump(const Duration(milliseconds: 320));
          final middle = tester.getTopLeft(flight);
          expect(middle.dy, lessThan(visibleStart.dy));
          expect(
            tester.widget<Text>(flight).style!.fontSize,
            inExclusiveRange(24, 32),
          );
          expect(opacity('today'), inExclusiveRange(0, 1));
          expect(opacity('annual-goals'), 0);
          await tester.pump(const Duration(milliseconds: 360));
          final landing = tester.getTopLeft(flight);
          expect(landing.dy, lessThan(middle.dy));
          await pumpStorage(tester);
          expect(flight, findsNothing);
          expect(find.byType(WelcomeScreen), findsNothing);
          expect(tester.getTopLeft(greeting), landing);
          expect(tester.widget<Text>(greeting).data, 'Good Day, Alex!');
          expect(opacity('today'), 1);
          expect(Navigator.of(tester.element(greeting)).canPop(), isFalse);
        } finally {
          await disposeTestApp(tester, app);
        }
      }),
    );
  }

  testWidgets('reduced motion goes straight to the dashboard', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await launch(tester);
    try {
      await tester.tap(find.text('Get started'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(PulseIntro), findsNothing);
      expect(greeting, findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
    } finally {
      await disposeTestApp(tester, app);
    }
  });

  testWidgets(
    'preview, save and edit from settings without replacing the board',
    (tester) => withClock(Clock.fixed(DateTime(2026, 12, 31, 20)), () async {
      final app = await launch(tester);
      try {
        await tester.enterText(name, '  Анзор  ');
        await tester.tap(find.byIcon(Icons.language_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Русский'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('welcome.theme')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('welcome.theme.light')));
        await tester.pumpAndSettle();
        expect(find.text('Добрый вечер, Анзор!'), findsOneWidget);
        await tester.tap(blue);
        await tester.tap(find.text('Дела на день'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Начать'));
        await pumpStorage(tester);
        expect(tester.widget<Text>(greeting).data, 'Добрый вечер, Анзор!');
        await SettingsService.init();
        expect(SettingsService.needsWelcome, isFalse);
        expect(SettingsService.displayName.value, 'Анзор');
        expect(SettingsService.locale.value, const Locale('ru'));
        expect(SettingsService.themeMode.value, ThemeMode.light);
        expect(Theme.of(tester.element(greeting)).brightness, Brightness.light);
        expect(SettingsService.accentColor.value, const Color(0xFF3B82F6));
        final layouts = await app.pulseLayouts.read();
        expect(layouts!.active.toJson(), PulseBoardLayout.daily.toJson());

        await tester.tap(find.byTooltip('Настройки'));
        await tester.pumpAndSettle();
        expect(find.text('Добрый вечер, Анзор!'), findsOneWidget);
        await tester.tap(find.text('Персонализация'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(name).controller!.text, 'Анзор');
        await tester.enterText(name, '   ');
        await tester.tap(find.text('Обзор'));
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(find.text('Заменить текущий макет?'), findsOneWidget);
        await tester.tap(find.text('Отмена').last);
        await tester.pumpAndSettle();
        expect(SettingsService.displayName.value, 'Анзор');
        await tester.tap(find.text('Текущий'));
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(find.byType(WelcomeScreen), findsNothing);
        await tester.tap(find.byType(BackButton));
        await pumpStorage(tester);
        expect(tester.widget<Text>(greeting).data, 'Добрый вечер!');
        await SettingsService.init();
        expect(SettingsService.needsWelcome, isFalse);
        expect(SettingsService.displayName.value, isEmpty);
        expect((await app.pulseLayouts.read())!.toJson(), layouts.toJson());
      } finally {
        await disposeTestApp(tester, app);
      }
    }),
  );

  testWidgets('narrow light theme with large text retains saved copies', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    final store = PulseBoardLayoutStore();
    await store.write(
      PulseBoardLayouts(PulseBoardLayout.overview, {
        'Home': PulseBoardLayout.overview,
      }),
    );
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await SettingsService.setLocale(const Locale('ru'));
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.7)),
          child: child!,
        ),
        home: WelcomeScreen(layouts: store, onFinished: (_) => finished = true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Очень длинное имя для проверки вёрстки');
    await tester.pump();
    for (final label in ['Дела на день', 'Начать', 'Заменить']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(finished, isTrue);
    final updated = await store.read();
    expect(updated!.active.toJson(), PulseBoardLayout.daily.toJson());
    expect(updated.saved['Home']!.toJson(), PulseBoardLayout.overview.toJson());
    expect(tester.takeException(), isNull);
  });
}
