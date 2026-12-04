import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lifegraph/data/graph_preferences_migration.dart';

/// Older Windows builds used a different CompanyName in Runner.rc.
/// Only missing graph-location settings are adopted; data is migrated later,
/// after the selected Canvas storage is available and can be verified.
Future<GraphPreferenceSource?> legacyWindowsGraphPreferences(
  SharedPreferences preferences,
) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) return null;
  final support = await getApplicationSupportDirectory();
  final old = p.join(
    p.dirname(p.dirname(support.path)),
    'com.example',
    'Pulse',
    'shared_preferences.json',
  );
  if (p.equals(old, p.join(support.path, 'shared_preferences.json'))) {
    return null;
  }
  const files = LocalVaultFiles();
  final raw = await files.read(old);
  if (raw == null) return null;
  final values = jsonDecode(raw) as Map<String, dynamic>;
  for (final key in [
    'graph_storage_target_v1',
    'graph_storage_folders_v1',
    'obsidian_folders_v1',
    'obsidian_vault_path',
  ]) {
    final value = values['flutter.$key'];
    if (!preferences.containsKey(key) && value is String) {
      if (!await preferences.setString(key, value)) {
        throw StateError('Не удалось восстановить расположение данных Pulse.');
      }
    }
  }
  return GraphPreferenceSource.file(files, old);
}
