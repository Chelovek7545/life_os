import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/updates/app_update_service.dart';
import 'package:life_os/core/updates/pulse_release.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/features/settings/app_updates_settings.dart';
import 'package:life_os/l10n/app_localizations.dart';

http.Response tag(String version) => http.Response(
  '',
  302,
  headers: {'location': '/Chelovek7545/life_os/releases/tag/v$version'},
);

void main() {
  test(
    'Android checks only the stable tag and the named production APK',
    () async {
      var version = '0.2.0';
      var asset = 404;
      var heads = 0;
      final check = PulseReleaseCheck(
        android: true,
        client: () => MockClient((request) async {
          expect(request.followRedirects, isFalse);
          if (request.url == latestPulseRelease) {
            expect(request.method, 'GET');
            return tag(version);
          }
          heads++;
          expect(request.method, 'HEAD');
          expect(
            request.url,
            latestPulseRelease.resolve(
              'download/v$version/Pulse-$version-android.apk',
            ),
          );
          return http.Response(
            '',
            asset,
            headers: {'location': 'https://example.test/asset'},
          );
        }),
      );
      expect((await check('0.2.0+2')).status, UpdateStatus.current);
      expect((await check('0.3.0+1')).status, UpdateStatus.current);
      expect(heads, 0);
      version = '0.10.0';
      expect((await check('0.2.0+2')).status, UpdateStatus.noApk);
      asset = 503;
      expect((await check('0.2.0+2')).status, UpdateStatus.unavailable);
      asset = 302;
      expect(await check('0.2.0+2'), (
        status: UpdateStatus.manual,
        version: '0.10.0',
      ));
      version = '0.11.0-rc.2';
      expect((await check('0.2.0+2')).status, UpdateStatus.invalid);
      expect(heads, 3);
    },
  );

  test(
    'invalid redirects and connection failures never offer Android installation',
    () async {
      final check = PulseReleaseCheck(
        android: true,
        client: () => MockClient(
          (request) async => http.Response(
            '',
            302,
            headers: {'location': 'https://other.invalid/releases/tag/v4.0.0'},
          ),
        ),
      );
      expect((await check('0.2.0+2')).status, UpdateStatus.unavailable);
      final offline = PulseReleaseCheck(
        android: true,
        client: () =>
            MockClient((_) async => throw http.ClientException('offline')),
      );
      expect((await offline('0.2.0+2')).status, UpdateStatus.offline);
    },
  );

  for (final permanent in [true, false]) {
    testWidgets(
      'Android checks only on tap and explains signing (permanent=$permanent)',
      (tester) async {
        tester.view.physicalSize = const Size(340, 620);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const channel = MethodChannel('pulse/android_updates');
        final calls = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            calls.add(call.method);
            return {'version': '0.2.0+2', 'permanent': permanent};
          },
        );
        var requests = 0;
        final service = AppUpdateService(
          releases: PulseReleaseCheck(
            android: true,
            client: () => MockClient((request) async {
              requests++;
              return request.method == 'HEAD'
                  ? http.Response('', 200)
                  : tag('0.2.1');
            }),
          ),
        );
        addTearDown(service.dispose);
        await service.initialize('ru');
        expect(AppUpdateService.supported, isTrue);
        await tester.pumpWidget(
          UpdateScope(
            service: service,
            child: MaterialApp(
              locale: const Locale('ru'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: AppTheme.darkTheme,
              home: const Scaffold(
                body: SingleChildScrollView(child: AppUpdatesSettings()),
              ),
            ),
          ),
        );
        expect(find.byType(SwitchListTile), findsNothing);
        expect(find.textContaining('0.2.0+2'), findsOneWidget);
        expect(requests, 0);
        await tester.tap(find.text('Проверить обновления'));
        await tester.pumpAndSettle();
        expect(find.text('Доступно обновление'), findsOneWidget);
        expect(find.text('Открыть на GitHub'), findsOneWidget);
        expect(find.text('Скачать обновление'), findsNothing);
        expect(
          find.textContaining(permanent ? '-android.apk' : 'тестовая подпись'),
          findsOneWidget,
        );
        expect(requests, 2);
        expect(calls, ['version']);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }
}
