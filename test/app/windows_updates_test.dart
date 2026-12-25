import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/settings/settings_service.dart';
import '../support/test_app.dart';
import 'today_composition_test.dart' show pumpStorage;

void main() {
  const channel = MethodChannel('pulse/windows_updates');
  const codec = StandardMethodCodec();
  Future<Object?> native(WidgetTester tester, String method) {
    final result = Completer<Object?>();
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(MethodCall(method)),
      (reply) => result.complete(codec.decodeEnvelope(reply!)),
    );
    return result.future;
  }

  testWidgets(
    'update preparation respects task drafts and cancellation, and flushes before allowing installation',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'initialize' ? '0.2.0+2' : null,
      );
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      try {
        await SettingsService.setLocale(const Locale('en'));
        await tester.pumpWidget(MyApp(diContainer: app));
        await pumpStorage(tester);

        final cancelled = native(tester, 'prepareForUpdate');
        await tester.pumpAndSettle();
        expect(find.text('Install update'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(await cancelled, false);

        app.tasksPlugin.viewModel.showForm();
        await tester.pumpAndSettle();
        final blocked = native(tester, 'prepareForUpdate');
        await tester.pumpAndSettle();
        expect(find.text('Install update'), findsNothing);
        expect(
          find.text(
            'Save your changes and close open dialogs and editors, then try installing again.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(await blocked, false);
        expect(app.tasksPlugin.viewModel.currentUiFlags.isFormVisible, true);
        app.tasksPlugin.viewModel.hideForm();
        app.tasksPlugin.viewModel.disableForm();
        await tester.pumpAndSettle();

        final install = native(tester, 'prepareForUpdate');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Install update'));
        await pumpStorage(tester);
        expect(await tester.runAsync(() => install), true);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await native(tester, 'updateError');
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);
      } finally {
        await SettingsService.setLocale(null);
        await disposeTestApp(tester, app);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        );
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
