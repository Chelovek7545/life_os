import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/settings/accent_color_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'selection survives reload and reset removes the stored override',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = AccentColorStore();
      addTearDown(store.dispose);
      await store.load();
      expect(store.color.value, AccentColorStore.defaultColor);
      final save = store.setColor(Colors.blue);
      expect(store.color.value.toARGB32(), Colors.blue.toARGB32());
      await save;
      final restored = AccentColorStore();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.color.value.toARGB32(), Colors.blue.toARGB32());
      await restored.reset();
      expect(
        (await SharedPreferences.getInstance()).get(
          AccentColorStore.preferenceKey,
        ),
        isNull,
      );
    },
  );

  test(
    'invalid stored values fall back to orange and input is opaque',
    () async {
      for (final invalid in ['#ffffff', -1, 0x00FFFFFF, 0x1FFFFFFFF]) {
        SharedPreferences.setMockInitialValues({
          AccentColorStore.preferenceKey: invalid,
        });
        final store = AccentColorStore();
        await store.load();
        expect(store.color.value, AccentColorStore.defaultColor);
        await store.setColor(const Color(0x003B82F6));
        expect(store.color.value, const Color(0xFF3B82F6));
        store.dispose();
      }
    },
  );

  test(
    'rapid changes coalesce and cannot overwrite the latest selection',
    () async {
      final firstWrite = Completer<bool>();
      final writes = <int?>[];
      final store = AccentColorStore(
        persist: (value) {
          writes.add(value);
          return writes.length == 1 ? firstWrite.future : Future.value(true);
        },
      );
      addTearDown(store.dispose);
      final first = store.setColor(Colors.blue);
      await Future<void>.delayed(Duration.zero);
      final middle = store.setColor(Colors.green);
      final last = store.setColor(Colors.purple);
      expect(store.color.value.toARGB32(), Colors.purple.toARGB32());
      firstWrite.complete(true);
      await Future.wait([first, middle, last]);
      expect(writes, [Colors.blue.toARGB32(), Colors.purple.toARGB32()]);
    },
  );

  test(
    'failed latest write restores the last saved value and permits retry',
    () async {
      var succeeds = true;
      final store = AccentColorStore(persist: (_) async => succeeds);
      addTearDown(store.dispose);
      await store.setColor(Colors.blue);
      succeeds = false;
      await expectLater(store.setColor(Colors.green), throwsStateError);
      expect(store.color.value.toARGB32(), Colors.blue.toARGB32());
      succeeds = true;
      await store.setColor(Colors.purple);
      expect(store.color.value.toARGB32(), Colors.purple.toARGB32());
    },
  );

  test(
    'failed superseded write does not roll back a newer color or reset',
    () async {
      final firstWrite = Completer<bool>();
      final writes = <int?>[];
      final store = AccentColorStore(
        persist: (value) {
          writes.add(value);
          return writes.length == 1 ? firstWrite.future : Future.value(true);
        },
      );
      addTearDown(store.dispose);
      final first = store.setColor(Colors.blue);
      await Future<void>.delayed(Duration.zero);
      final latest = store.reset();
      firstWrite.complete(false);
      await Future.wait([first, latest]);
      expect(store.color.value, AccentColorStore.defaultColor);
      expect(writes.last, isNull);
    },
  );
}
