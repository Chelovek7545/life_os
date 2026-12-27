import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database.dart';
import 'package:path/path.dart' as p;
import 'resource_links_store_test.dart' show addProject;

void main() {
  test(
    'v18 migration preserves existing projects and introduces empty resource storage',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'pulse-resource-migration-',
      );
      addTearDown(() async {
        expect(p.isWithin(Directory.systemTemp.path, directory.path), isTrue);
        await directory.delete(recursive: true);
      });
      final file = File(p.join(directory.path, 'tasks.sqlite'));
      final old = AppDatabase(NativeDatabase(file));
      await addProject(old, 'existing');
      await old.customStatement('DROP TRIGGER resources_after_project_delete');
      await old.customStatement('DROP TABLE resources');
      await old.customStatement('DROP TABLE resource_files');
      await old.customStatement('DROP TABLE resource_cleanup_jobs');
      await old.customStatement('PRAGMA user_version = 18');
      await old.close();
      final current = AppDatabase(NativeDatabase(file));
      addTearDown(current.close);
      expect(
        (await current.select(current.projects).get()).single.id,
        'existing',
      );
      expect(await current.select(current.resources).get(), isEmpty);
      expect(await current.select(current.resourceFiles).get(), isEmpty);
      expect(
        (await current.customSelect('PRAGMA user_version').get()).single
            .read<int>('user_version'),
        databaseSchemaVersion,
      );
    },
  );
}
