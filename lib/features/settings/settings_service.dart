import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:notes_api/notes_api.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';

class SettingsService {
  static const String _blurKey = 'has_blur_enabled';
  static const String _localeKey = 'app_locale';
  static const String _libraryObsidianPanelKey = 'library_show_obsidian_vault';
  static const String _canvasFocusZoomKey = 'canvas_focus_zoom';
  static const String _annualFocusKeyPrefix = 'pulse_annual_focus_';
  static const int annualFocusLimit = 3;
  static final _annualFocus = ValueNotifier<Map<int, List<String>>>(const {});
  static ValueListenable<Map<int, List<String>>> get annualFocus =>
      _annualFocus;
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
    final prefs = await SharedPreferences.getInstance();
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
    final annualFocus = <int, List<String>>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_annualFocusKeyPrefix)) continue;
      final year = int.tryParse(key.substring(_annualFocusKeyPrefix.length));
      final value = prefs.get(key);
      if (year == null || value is! List) continue;
      final ids = value
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet();
      if (ids.isNotEmpty) {
        annualFocus[year] = List.unmodifiable(ids.take(annualFocusLimit));
      }
    }
    _annualFocus.value = Map.unmodifiable(annualFocus);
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

  static Future<void> setAnnualFocus(int year, List<String> goalIds) async {
    if (goalIds.length > annualFocusLimit ||
        goalIds.toSet().length != goalIds.length ||
        goalIds.any((id) => id.isEmpty)) {
      throw ArgumentError.value(
        goalIds,
        'goalIds',
        'Expected up to three goal IDs.',
      );
    }
    final ids = List<String>.unmodifiable(goalIds);
    final prefs = await SharedPreferences.getInstance();
    final key = '$_annualFocusKeyPrefix$year';
    final saved = ids.isEmpty
        ? await prefs.remove(key)
        : await prefs.setStringList(key, ids);
    if (!saved) throw StateError('Could not persist annual focus.');

    final updated = {..._annualFocus.value};
    if (ids.isEmpty) {
      updated.remove(year);
    } else {
      updated[year] = ids;
    }
    _annualFocus.value = Map.unmodifiable(updated);
  }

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
