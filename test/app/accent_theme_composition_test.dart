import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/features/settings/accent_color_store.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  testWidgets(
    'root restores the accent and preserves routes and drafts on change',
    (tester) async {
      final app = (await tester.runAsync(
        () => createTestApp(enableObsidian: false),
      ))!;
      await tester.runAsync(() async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(AccentColorStore.preferenceKey, 0xFF3B82F6);
        await SettingsService.init();
      });
      await tester.pumpWidget(MyApp(diContainer: app));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widget<MaterialApp>(find.byType(MaterialApp))
            .darkTheme!
            .primaryColor,
        AppPaletteGenerator.dark(const Color(0xFF3B82F6)).primary,
      );
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              body: TextField(
                key: const ValueKey('accent-draft'),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('accent-draft')),
        'Unsaved text',
      );
      controller.selection = const TextSelection.collapsed(offset: 4);
      await tester.pump();
      final input = tester.state<EditableTextState>(find.byType(EditableText));
      await SettingsService.setAccentColor(const Color(0xFFF43F5E));
      await tester.pumpAndSettle();
      expect(
        tester.state<NavigatorState>(find.byType(Navigator).first),
        same(navigator),
      );
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(input),
      );
      expect(controller.text, 'Unsaved text');
      expect(controller.selection.baseOffset, 4);
      expect(
        tester
            .widget<MaterialApp>(find.byType(MaterialApp))
            .darkTheme!
            .primaryColor,
        AppPaletteGenerator.dark(const Color(0xFFF43F5E)).primary,
      );
      expect(tester.takeException(), isNull);
      await SettingsService.resetAccentColor();
      await disposeTestApp(tester, app);
    },
  );
}
