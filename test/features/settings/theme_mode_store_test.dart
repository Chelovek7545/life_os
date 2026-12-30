import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/settings/theme_mode_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dark is the default and light survives a new store instance', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ThemeModeStore();
    final restored = ThemeModeStore();
    addTearDown(store.dispose);
    addTearDown(restored.dispose);
    await store.load();
    expect(store.mode.value, ThemeMode.dark);
    final save = store.setMode(ThemeMode.light);
    expect(store.mode.value, ThemeMode.light);
    await save;
    await restored.load();
    expect(restored.mode.value, ThemeMode.light);
    await restored.reset();
    expect(
      (await SharedPreferences.getInstance()).get(ThemeModeStore.preferenceKey),
      isNull,
    );
  });

  test(
    'invalid stored modes fall back and supported modes round trip',
    () async {
      for (final invalid in ['unknown', true, 1]) {
        SharedPreferences.setMockInitialValues({
          ThemeModeStore.preferenceKey: invalid,
        });
        final store = ThemeModeStore();
        await store.load();
        expect(store.mode.value, ThemeMode.dark);
        for (final mode in ThemeMode.values) {
          await store.setMode(mode);
          await store.load();
          expect(store.mode.value, mode);
        }
        store.dispose();
      }
    },
  );

  test('fast mode changes retain the last requested value', () async {
    final pending = Completer<bool>();
    final writes = <String?>[];
    final store = ThemeModeStore(
      persist: (value) {
        writes.add(value);
        return writes.length == 1 ? pending.future : Future.value(true);
      },
    );
    addTearDown(store.dispose);
    final first = store.setMode(ThemeMode.light);
    final skipped = store.setMode(ThemeMode.system);
    final latest = store.setMode(ThemeMode.dark);
    pending.complete(true);
    await Future.wait([first, skipped, latest]);
    expect(store.mode.value, ThemeMode.dark);
    expect(writes, ['light', null]);
  });

  test(
    'system survives a new instance and a failed manual selection',
    () async {
      SharedPreferences.setMockInitialValues({});
      final saved = ThemeModeStore();
      final restored = ThemeModeStore(persist: (_) async => false);
      addTearDown(saved.dispose);
      addTearDown(restored.dispose);
      await saved.setMode(ThemeMode.system);
      await restored.load();
      expect(restored.mode.value, ThemeMode.system);
      await expectLater(restored.setMode(ThemeMode.light), throwsStateError);
      expect(restored.mode.value, ThemeMode.system);
      expect(
        (await SharedPreferences.getInstance()).getString(
          ThemeModeStore.preferenceKey,
        ),
        'system',
      );
    },
  );

  test('failed latest write restores saved mode and allows retry', () async {
    var succeeds = true;
    final store = ThemeModeStore(persist: (_) async => succeeds);
    addTearDown(store.dispose);
    await store.setMode(ThemeMode.light);
    succeeds = false;
    await expectLater(store.setMode(ThemeMode.dark), throwsStateError);
    expect(store.mode.value, ThemeMode.light);
    succeeds = true;
    await store.setMode(ThemeMode.dark);
    expect(store.mode.value, ThemeMode.dark);
  });
}
