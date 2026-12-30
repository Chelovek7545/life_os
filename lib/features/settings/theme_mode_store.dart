import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:shared_preferences/shared_preferences.dart';

/// Сохранённый режим оформления с мгновенным применением и откатом при сбое.
class ThemeModeStore {
  ThemeModeStore({Future<bool> Function(String?)? persist})
    : _persist = persist ?? _writePreference;

  static const preferenceKey = 'app_theme_mode';
  static const defaultMode = ThemeMode.dark;
  final Future<bool> Function(String?) _persist;
  final _mode = ValueNotifier(defaultMode);
  ValueListenable<ThemeMode> get mode => _mode;
  ThemeMode _savedMode = defaultMode;
  Future<void>? _writes;
  int _revision = 0;

  Future<void> load() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.get(preferenceKey);
    _savedMode = switch (stored) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => defaultMode,
    };
    _mode.value = _savedMode;
  }

  Future<void> setMode(ThemeMode value) => _setMode(value);
  Future<void> reset() => _setMode(defaultMode, force: true);

  static Future<bool> _writePreference(String? value) async {
    final prefs = await SharedPreferences.getInstance();
    return value == null
        ? prefs.remove(preferenceKey)
        : prefs.setString(preferenceKey, value);
  }

  Future<void> _setMode(ThemeMode value, {bool force = false}) {
    if (!force && value == _mode.value) return _writes ?? Future.value();
    final revision = ++_revision;
    _mode.value = value;
    Future<void> persist() async {
      if (revision != _revision) return;
      try {
        final saved = await _persist(value == defaultMode ? null : value.name);
        if (!saved) throw StateError('Could not persist the app theme mode.');
        _savedMode = value;
      } catch (_) {
        // Более новый выбор остаётся на экране и будет записан своей командой.
        if (revision == _revision) {
          _mode.value = _savedMode;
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

  void dispose() => _mode.dispose();
}
