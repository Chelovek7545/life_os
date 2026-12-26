import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/core/updates/pulse_release.dart';
import 'package:life_os/core/updates/app_update_service.dart';
import 'package:life_os/features/settings/app_updates_settings.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const releases = 'https://github.com/Chelovek7545/life_os/releases';
http.Response tag(String version) =>
    http.Response('', 302, headers: {'location': '$releases/tag/v$version'});

http.Response feed(String version, int build, {bool signed = true}) =>
    http.Response('''
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><item><sparkle:version>$version.$build</sparkle:version>
<enclosure url="$releases/download/v$version/Pulse-$version-windows-x64-Setup.exe"
sparkle:os="windows-x64" sparkle:edSignature="${signed ? base64Encode(List.filled(64, 1)) : ''}" />
</item></channel></rss>''', 200);

PulseReleaseCheck checker(
  Future<http.Response> Function(http.Request) send,
) => PulseReleaseCheck(client: () => MockClient(send));

void main() {
  test(
    'macOS uses its own feed, valid Ed25519 metadata and CFBundleVersion',
    () async {
      final signature = base64Encode(List.filled(64, 3));
      var file = 'Pulse-0.3.0-macos-adhoc.zip';
      final check = PulseReleaseCheck(
        macOS: true,
        client: () => MockClient((request) async {
          expect(
            request.url.toString(),
            '$releases/latest/download/macos-appcast.xml',
          );
          return http.Response('''
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><item><sparkle:version>12</sparkle:version>
<sparkle:shortVersionString>0.3.0</sparkle:shortVersionString>
<enclosure url="$releases/download/v0.3.0/$file" sparkle:os="macos" sparkle:edSignature="$signature"/>
</item></channel></rss>''', 200);
        }),
      );
      expect(await check('0.2.0+2'), (
        status: UpdateStatus.available,
        version: '0.3.0+12',
      ));
      expect((await check('0.3.0+12')).status, UpdateStatus.current);
      file = 'Pulse-0.3.0-windows-x64-Setup.exe';
      expect((await check('0.2.0+2')).status, UpdateStatus.invalid);
    },
  );

  testWidgets(
    'macOS settings initialize Sparkle and persist opt out independently',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'windows_updates_automatic': false,
      });
      const channel = MethodChannel('pulse/macos_updates');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return call.method == 'initialize' ? '0.2.0+2' : null;
      });
      final service = AppUpdateService();
      addTearDown(service.dispose);
      await service.initialize('ru');
      expect(service.ready, true);
      expect(service.automatic, true);
      await service.setAutomatic(false);
      await service.download();
      expect(calls.map((e) => e.method), [
        'initialize',
        'setAutomatic',
        'download',
      ]);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'macos_updates_automatic',
        ),
        false,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
  test(
    'missing feed uses only a valid stable Pulse tag, never offers installation',
    () async {
      final check = checker((request) async {
        if (request.url == latestPulseRelease) {
          expect(request.followRedirects, false);
          return tag('0.2.0');
        }
        expect(
          request.url.toString(),
          '$releases/latest/download/windows-appcast.xml',
        );
        return http.Response('', 404);
      });
      expect(await check('0.1.9+22'), (
        status: UpdateStatus.manual,
        version: '0.2.0',
      ));
      expect((await check('0.2.0+2')).status, UpdateStatus.current);
      expect((await check('0.3.0+1')).status, UpdateStatus.current);
      expect(
        (await checker((_) async => http.Response('', 404))('0.2.0+2')).status,
        UpdateStatus.unavailable,
      );
    },
  );

  test(
    'compares builds and versions numerically, rejects invalid appcasts',
    () async {
      Future<UpdateStatus> status(http.Response data) async =>
          (await checker((_) async => data)('0.2.0+2')).status;
      expect(await status(feed('0.2.0', 2)), UpdateStatus.current);
      expect(await status(feed('0.2.0', 11)), UpdateStatus.available);
      expect(await status(feed('0.10.0', 1)), UpdateStatus.available);
      expect(
        await status(feed('0.3.0', 3, signed: false)),
        UpdateStatus.invalid,
      );
      expect(await status(http.Response('<rss>', 200)), UpdateStatus.invalid);
      expect(await status(http.Response('', 503)), UpdateStatus.unavailable);
    },
  );

  const channel = MethodChannel('pulse/windows_updates');
  final calls = <String>[];
  Future<void> open(
    WidgetTester tester,
    PulseReleaseCheck releasesCheck,
  ) async {
    calls.clear();
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return call.method == 'initialize' ? '0.2.0+2' : null;
    });
    final service = AppUpdateService(releases: releasesCheck);
    await service.initialize('ru');
    addTearDown(service.dispose);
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
    await tester.tap(find.text('Проверить обновления'));
    await tester.pump();
  }

  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  testWidgets(
    'shows progress, retries a network failure and resolves the ZIP-only release',
    (tester) async {
      final response = Completer<http.Response>();
      var attempt = 0;
      await open(
        tester,
        checker((request) async {
          if (attempt++ == 0) return response.future;
          return request.url == latestPulseRelease
              ? tag('0.2.0')
              : http.Response('', 404);
        }),
      );
      expect(find.text('Проверяем обновления…'), findsOneWidget);
      response.completeError(http.ClientException('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Нет связи с GitHub'), findsOneWidget);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('У вас последняя версия'), findsOneWidget);
      expect(find.text('v0.2.0+2'), findsOneWidget);
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(calls, ['initialize']);
    },
    variant: windows,
  );

  testWidgets(
    'narrow window offers a signed download only after user action',
    (tester) async {
      tester.view.physicalSize = const Size(340, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, checker((_) async => feed('0.3.0', 3)));
      await tester.pumpAndSettle();
      expect(find.text('v0.3.0+3'), findsOneWidget);
      expect(calls, ['initialize']);
      await tester.ensureVisible(find.text('Скачать обновление'));
      await tester.tap(find.text('Скачать обновление'));
      await tester.pumpAndSettle();
      expect(calls, ['initialize', 'download']);
    },
    variant: windows,
  );
}
