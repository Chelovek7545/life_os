import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:notes_api/notes_api.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';

import 'annual_focus_store.dart';
import 'accent_color_store.dart';
import 'theme_mode_store.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/painting.dart' show Color;

class SettingsService {
  static final themeModeStore = ThemeModeStore();
  static ValueListenable<ThemeMode> get themeMode => themeModeStore.mode;
  static Future<void> setThemeMode(ThemeMode mode) =>
      themeModeStore.setMode(mode);
  static final accentColorStore = AccentColorStore();
  static ValueListenable<Color> get accentColor => accentColorStore.color;
  static Future<void> setAccentColor(Color value) =>
      accentColorStore.setColor(value);
  static Future<void> resetAccentColor() => accentColorStore.reset();
  static const String _blurKey = 'has_blur_enabled';
  static const String _localeKey = 'app_locale';
  // An empty value means the user skipped setup or cleared their name.
  static const displayNameKey = 'pulse_display_name';
  static final _displayName = ValueNotifier('');
  static ValueListenable<String> get displayName => _displayName;
  static bool _needsWelcome = false;
  static bool get needsWelcome => _needsWelcome;
  static const String _libraryObsidianPanelKey = 'library_show_obsidian_vault';
  static const String _canvasFocusZoomKey = 'canvas_focus_zoom';
  static final annualFocusStore = AnnualFocusStore();
  static const int annualFocusLimit = AnnualFocusStore.limit;
  static ValueListenable<Map<int, List<String>>> get annualFocus =>
      annualFocusStore.selection;
  static const double defaultCanvasFocusZoom = .85;
  static final ValueNotifier<double> canvasFocusZoom = ValueNotifier(
    defaultCanvasFocusZoom,
  );
  static final ValueNotifier<Locale?> _locale = ValueNotifier(null);
  static ValueListenable<Locale?> get locale => _locale;
  static const String _obsidianPathKey = 'obsidian_vault_path';
  static const String _graphFoldersKey = 'graph_storage_folders_v1';
  static const String _graphTargetKey = 'graph_storage_target_v1';
  static final ValueNotifier<GraphStorageTarget> graphStorageTarget =
      ValueNotifier(const GraphStorageTarget());
  static final ValueNotifier<VaultFolders> graphFolders = ValueNotifier(
    const VaultFolders(),
  );
  static const String _tgTokenKey = 'tg_token';
  static const String _tgAllowedUsersKey = 'tg_allowed_users';

  static final ValueNotifier<bool> hasBlur = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> showLibraryObsidianVault = ValueNotifier(
    true,
  );
  static final ValueNotifier<String> obsidianVaultPath = ValueNotifier<String>(
    '',
  );
  static final ValueNotifier<String> tgToken = ValueNotifier<String>('');
  static final ValueNotifier<String> tgAllowedUsers = ValueNotifier<String>('');

  static Future<void> init() async {
    await themeModeStore.load();
    await accentColorStore.load();
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.get(displayNameKey);
    _needsWelcome = name is! String;
    _displayName.value = name is String ? name.trim() : '';
    _locale.value = switch (prefs.getString(_localeKey)) {
      'ru' => const Locale('ru'),
      'en' => const Locale('en'),
      _ => null,
    };
    hasBlur.value = prefs.getBool(_blurKey) ?? true;
    showLibraryObsidianVault.value =
        prefs.getBool(_libraryObsidianPanelKey) ?? true;
    final focusZoom = prefs.getDouble(_canvasFocusZoomKey);
    canvasFocusZoom.value = focusZoom != null && focusZoom.isFinite
        ? focusZoom.clamp(.5, 1.5)
        : defaultCanvasFocusZoom;
    await annualFocusStore.load();
    obsidianVaultPath.value = prefs.getString(_obsidianPathKey) ?? '';
    final folders =
        prefs.getString(_graphFoldersKey) ??
        prefs.getString('obsidian_folders_v1');
    graphFolders.value = folders == null
        ? const VaultFolders()
        : VaultFolders.fromJson(jsonDecode(folders) as Map<String, dynamic>);
    final target = prefs.getString(_graphTargetKey);
    graphStorageTarget.value = target == null
        ? const GraphStorageTarget()
        : GraphStorageTarget.fromJson(
            jsonDecode(target) as Map<String, dynamic>,
          );
    tgToken.value = prefs.getString(_tgTokenKey) ?? '';
    tgAllowedUsers.value = prefs.getString(_tgAllowedUsersKey) ?? '';
  }

  static Future<void> setDisplayName(String value) async {
    final name = value.trim();
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(displayNameKey, name)) {
      throw StateError('Could not persist the display name.');
    }
    _needsWelcome = false;
    _displayName.value = name;
  }

  static Future<void> setLocale(Locale? value) async {
    if (_locale.value == value) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = value == null
        ? await prefs.remove(_localeKey)
        : await prefs.setString(_localeKey, value.languageCode);
    if (!saved) throw StateError('Could not persist the app locale.');
    _locale.value = value;
  }

  static Future<void> setHasBlur(bool value) async {
    hasBlur.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_blurKey, value);
  }

  static Future<void> setCanvasFocusZoom(double value) async {
    if (!value.isFinite || value < .5 || value > 1.5) {
      throw ArgumentError.value(
        value,
        'value',
        'Focus zoom must be between 50% and 150%.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setDouble(_canvasFocusZoomKey, value)) {
      throw StateError('Could not persist canvas focus zoom.');
    }
    canvasFocusZoom.value = value;
  }

  static Future<void> setAnnualFocus(int year, List<String> goalIds) =>
      annualFocusStore.save(year, goalIds);

  static Future<void> setShowLibraryObsidianVault(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_libraryObsidianPanelKey, value)) {
      throw StateError('Could not persist library panel visibility.');
    }
    showLibraryObsidianVault.value = value;
  }

  static Future<void> setObsidianVaultPath(String path) async {
    obsidianVaultPath.value = path;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_obsidianPathKey, path);
  }

  static Future<void> setGraphFolders(VaultFolders value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_graphFoldersKey, jsonEncode(value.toJson()))) {
      throw StateError('Не удалось сохранить папки графа.');
    }
    graphFolders.value = value;
  }

  static Future<void> setGraphStorageTarget(GraphStorageTarget target) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_graphTargetKey, jsonEncode(target.toJson()))) {
      throw StateError('Не удалось сохранить режим хранения графа.');
    }
    graphStorageTarget.value = target;
  }

  static Future<void> setTgToken(String token) async {
    tgToken.value = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tgTokenKey, token);
  }

  static Future<void> setTgAllowedUsers(String ids) async {
    tgAllowedUsers.value = ids;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tgAllowedUsersKey, ids);
  }
}
