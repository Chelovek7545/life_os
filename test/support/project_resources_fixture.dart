import 'package:drift/native.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:notes_api/notes_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<DependencyContainer> createResourceTestApp(
  String root, {
  String? dataset,
}) async {
  SharedPreferences.setMockInitialValues({});
  SettingsService.graphStorageTarget.value = const GraphStorageTarget();
  SettingsService.graphFolders.value = const VaultFolders();
  final app = DependencyContainer(
    database: AppDatabase(NativeDatabase.memory()),
    defaultGraphRoot: () async => root,
    enableObsidian: false,
    enableSync: false,
    experimentalSyncDatasetId: dataset,
  );
  try {
    await app.init();
  } catch (_) {
    await app.dispose();
    rethrow;
  }
  return app;
}
