import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_os/core/theme/app_palette_generator.dart';

/// Мгновенное применение цвета и последовательная запись последнего выбора.
class AccentColorStore {
  AccentColorStore({Future<bool> Function(int?)? persist})
    : _persist = persist ?? _writePreference;

  static const preferenceKey = 'app_accent_color';
  static const defaultColor = AppPaletteGenerator.defaultAccent;
  final Future<bool> Function(int?) _persist;
  final _color = ValueNotifier(defaultColor);
  ValueListenable<Color> get color => _color;
  Color _savedColor = defaultColor;
  Future<void>? _writes;
  int _revision = 0;

  Future<void> load() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.get(preferenceKey);
    _savedColor = stored is int && stored >= 0xFF000000 && stored <= 0xFFFFFFFF
        ? Color(stored)
        : defaultColor;
    _color.value = _savedColor;
  }

  Future<void> setColor(Color value) => _setColor(value);
  Future<void> reset() => _setColor(defaultColor, force: true);

  static Future<bool> _writePreference(int? value) async {
    final prefs = await SharedPreferences.getInstance();
    return value == null
        ? prefs.remove(preferenceKey)
        : prefs.setInt(preferenceKey, value);
  }

  Future<void> _setColor(Color value, {bool force = false}) {
    final normalized = Color(value.toARGB32() | 0xFF000000);
    if (!force && normalized == _color.value) return _writes ?? Future.value();
    final revision = ++_revision;
    _color.value = normalized;
    Future<void> persist() async {
      if (revision != _revision) return;
      try {
        final saved = await _persist(
          normalized == defaultColor ? null : normalized.toARGB32(),
        );
        if (!saved) throw StateError('Could not persist the app accent color.');
        _savedColor = normalized;
      } catch (_) {
        // Более новый выбор остаётся на экране и будет записан своей командой.
        if (revision == _revision) {
          _color.value = _savedColor;
          rethrow;
        }
      }
    }

    final pending = _writes;
    final request = pending == null
        ? persist()
        : pending.then((_) => persist());
    late final Future<void> tail;
    tail = request.catchError((Object _) {}).then((_) {
      if (identical(_writes, tail)) _writes = null;
    });
    _writes = tail;
    return request;
  }

  void dispose() => _color.dispose();
}
