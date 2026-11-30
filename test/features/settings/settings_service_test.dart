import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsService', () {
    testWidgets('loads a saved language and clears it for system mode', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'app_locale': 'en'});
      await SettingsService.init();
      expect(SettingsService.locale.value, const Locale('en'));

      await SettingsService.setLocale(const Locale('ru'));
      await SettingsService.init();
      expect(SettingsService.locale.value, const Locale('ru'));

      await SettingsService.setLocale(null);
      await SettingsService.init();
      expect(SettingsService.locale.value, isNull);
      expect(
        (await SharedPreferences.getInstance()).getString('app_locale'),
        isNull,
      );
    });

    testWidgets('uses system language for unsupported saved codes', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'app_locale': 'fr'});
      await SettingsService.init();
      expect(SettingsService.locale.value, isNull);
    });

    testWidgets('hasBlur defaults to true', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.init();

      expect(SettingsService.hasBlur.value, isTrue);
    });

    testWidgets('setHasBlur updates the notifier value', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.init();

      await SettingsService.setHasBlur(false);
      expect(SettingsService.hasBlur.value, isFalse);

      await SettingsService.setHasBlur(true);
      expect(SettingsService.hasBlur.value, isTrue);
    });
  });
}
