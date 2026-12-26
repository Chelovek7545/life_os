import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'package:life_os/features/settings/database_backup_settings.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _Context extends Fake implements BuildContext {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'settings export the live default vault and startup selects the imported copy',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final dir = await Directory.systemTemp.createTemp('pulse-live-export-');
      addTearDown(() => dir.delete(recursive: true));
      final root = p.join(dir.path, 'Pulse');
      final note = File(p.join(root, 'Notes', 'one.md'));
      await note.parent.create(recursive: true);
      await note.writeAsString('original');
      Future<DependencyContainer> start(DatabaseStorage storage) async {
        await SettingsService.init();
        final app = DependencyContainer(
          databaseStorage: storage,
          defaultGraphRoot: () async => root,
          enableSync: false,
          enableTelegram: false,
          enableObsidian: false,
        );
        await app.init();
        await storage.rememberOpenedPath();
        return app;
      }

      final storage = await DatabaseStorage.prepare(defaultDirectory: dir);
      final app = await start(storage);
      try {
        final settings = app.ui.settings.singleWhere(
          (s) => s.id == 'database.backups.settings',
        );
        final widget = settings.builder(_Context()) as DatabaseBackupSettings;
        final zip = await widget.exportArchive!(await dir.createTemp('temp-'));
        await PulseArchive.schedule(zip, storage, prefs);
      } finally {
        await app.dispose();
      }
      await note.writeAsString('later');
      await PulseArchive.applyPending(prefs, storage, () async {});
      final next = await start(
        await DatabaseStorage.prepare(defaultDirectory: dir),
      );
      try {
        final imported = next.graphStorageRepository.state.vaultPath;
        expect(imported, isNot(root));
        expect(
          await File(p.join(imported, 'Notes', 'one.md')).readAsString(),
          'original',
        );
        expect(await note.readAsString(), 'later');
      } finally {
        await next.dispose();
      }
    },
  );
}
