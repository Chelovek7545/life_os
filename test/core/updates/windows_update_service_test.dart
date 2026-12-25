import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:life_os/core/updates/windows_release.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/core/updates/windows_update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pulse/windows_updates');
  const codec = StandardMethodCodec();
  final calls = <MethodCall>[];

  Future<Object?> native(String method) {
    final result = Completer<Object?>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall(method)),
          (ByteData? reply) {
            try {
              result.complete(codec.decodeEnvelope(reply!));
            } catch (error, stack) {
              result.completeError(error, stack);
            }
          },
        );
    return result.future;
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'initialize' ? '0.2.0+2' : null;
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'automatic checking preference survives restart, manual check stays available',
    () async {
      final first = WindowsUpdateService();
      await first.initialize('ru');
      expect(calls.first.arguments, {'automatic': true, 'language': 'ru'});
      await first.setAutomatic(false);
      first.dispose();
      final second = WindowsUpdateService(
        releases: WindowsReleaseCheck(
          client: () => MockClient(
            (request) async => request.url == latestPulseRelease
                ? http.Response(
                    '',
                    302,
                    headers: {
                      'location': '/Chelovek7545/life_os/releases/tag/v0.2.0',
                    },
                  )
                : http.Response('', 404),
          ),
        ),
      );
      await second.initialize('en');
      expect(calls.last.arguments, {'automatic': false, 'language': 'en'});
      expect((await second.check()).status, UpdateStatus.current);
      expect(calls.last.method, 'initialize');
      second.dispose();
    },
  );

  test('cancelled preparation never shuts down the app', () async {
    final service = WindowsUpdateService();
    await service.initialize('ru');
    var stopped = false;
    service.prepareForUpdate = () async => false;
    service.shutdownForUpdate = () async {
      stopped = true;
    };
    expect(await native('prepareForUpdate'), false);
    expect(service.busy, false);
    expect(service.locked, false);
    expect(stopped, false);
    service.dispose();
  });

  test(
    'shutdown waits for resource disposal and an installer error unlocks the UI',
    () async {
      final service = WindowsUpdateService();
      await service.initialize('ru');
      service.prepareForUpdate = () async {
        service.lockInteraction();
        return true;
      };
      expect(await native('prepareForUpdate'), true);
      expect(service.locked, true);
      await native('updateError');
      expect(service.busy, false);
      expect(service.locked, false);
      final stopped = Completer<void>();
      service.shutdownForUpdate = () => stopped.future;
      var replied = false;
      final reply = native('shutdownForUpdate').then((_) {
        replied = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(replied, false);
      stopped.complete();
      await reply;
      expect(replied, true);
      service.dispose();
    },
  );

  test(
    'failed preparation releases the UI and never grants installation',
    () async {
      final service = WindowsUpdateService();
      await service.initialize('ru');
      service.prepareForUpdate = () async {
        service.lockInteraction();
        throw StateError('write failed');
      };
      await expectLater(
        native('prepareForUpdate'),
        throwsA(isA<PlatformException>()),
      );
      expect(service.busy, false);
      expect(service.locked, false);
      service.dispose();
    },
  );

  testWidgets('draft blockers follow editor state and unregister on disposal', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = null;
    final service = WindowsUpdateService();
    Widget tree(bool blocked) => UpdateScope(
      service: service,
      child: UpdateBlocker(blocked: blocked, child: const SizedBox()),
    );
    await tester.pumpWidget(tree(true));
    expect(service.canInstall, false);
    await tester.pumpWidget(tree(false));
    expect(service.canInstall, true);
    await tester.pumpWidget(const SizedBox());
    expect(service.guards, isEmpty);
    service.dispose();
  });

  test(
    'failed shutdown reports an error instead of granting window closure',
    () async {
      final service = WindowsUpdateService();
      await service.initialize('en');
      service.lockInteraction();
      service.shutdownForUpdate = () async {
        throw StateError('stop failed');
      };
      await expectLater(
        native('shutdownForUpdate'),
        throwsA(isA<PlatformException>()),
      );
      expect(service.locked, false);
      expect(service.busy, false);
      service.dispose();
    },
  );
}
