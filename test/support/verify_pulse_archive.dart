// Run explicitly with flutter test test/support/verify_pulse_archive.dart
// and PULSE_VERIFY_ZIP pointing to a trusted local export.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

Map<String, int> counts(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    expect(db.select('PRAGMA integrity_check').single.values.first, 'ok');
    expect(db.select('PRAGMA foreign_key_check').length, 0);
    return {
      for (final row in db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      ))
        row['name'] as String:
            db
                    .select(
                      'SELECT COUNT(*) FROM "${(row['name'] as String).replaceAll('"', '""')}"',
                    )
                    .single
                    .values
                    .first
                as int,
    };
  } finally {
    db.close();
  }
}

// Compare the actual rows, not just their number. Resource paths and scope
// can change when a different local vault is selected during import.
void compareRows(String original, String restored) {
  final db = sqlite3.open(restored, mode: OpenMode.readOnly);
  try {
    db.execute('ATTACH DATABASE ? AS source', [original]);
    for (final table in const [
      'tasks',
      'projects',
      'goals',
      'spheres',
      'tags',
      'habits',
      'habit_entries',
      'work_logs',
    ]) {
      for (final (a, b) in [('main', 'source'), ('source', 'main')]) {
        expect(
          db
              .select(
                'SELECT * FROM $a.$table EXCEPT SELECT * FROM $b.$table LIMIT 1',
              )
              .length,
          0,
          reason: table,
        );
      }
    }
  } finally {
    db.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'restore a trusted Pulse export into an isolated profile and reopen it',
    () async {
      final zip = File(Platform.environment['PULSE_VERIFY_ZIP']!);
      final dir = await Directory.systemTemp.createTemp('pulse-restore-check-');
      addTearDown(() => dir.delete(recursive: true));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = await DatabaseStorage.prepare(defaultDirectory: dir);
      await PulseArchive.schedule(zip, storage, prefs);
      final stream = InputFileStream(zip.path);
      late final Map manifest;
      late final Map<String, int> before;
      final original = File(p.join(dir.path, 'original.sqlite'));
      final originalRefs = <(String, String)>{};
      try {
        final archive = ZipDecoder().decodeStream(stream);
        manifest =
            jsonDecode(
                  utf8.decode(archive.findFile('manifest.json')!.readBytes()!),
                )
                as Map;
        for (final board in archive.where(
          (f) => f.name.startsWith('Boards/') && f.name.endsWith('.canvas'),
        )) {
          final canvas = jsonDecode(utf8.decode(board.readBytes()!)) as Map;
          for (final node in canvas['nodes'] as List? ?? const []) {
            if (node['file'] case final String ref) {
              originalRefs.add((board.name, ref));
            }
          }
        }
        final out = OutputFileStream(original.path);
        try {
          archive.findFile('database.sqlite')!.writeContent(out);
        } finally {
          await out.close();
        }
        before = counts(original.path);
      } finally {
        await stream.close();
      }
      var paused = false;
      await PulseArchive.applyPending(prefs, storage, () async {
        paused = true;
      });
      expect(paused, isTrue);
      expect(PulseArchive.pending(prefs), isFalse);
      await SettingsService.init();
      final active = await DatabaseStorage.prepare(defaultDirectory: dir);
      expect(p.isWithin(dir.path, active.activePath), isTrue);
      final root = SettingsService.graphStorageTarget.value.localPath;
      expect(p.isWithin(dir.path, root), isTrue);
      final after = counts(active.activePath);
      expect(after, {
        ...before,
        if (before.containsKey('sync_cursors')) 'sync_cursors': 0,
      });
      compareRows(original.path, active.activePath);
      final files = <String, int>{};
      var changed = 0;
      var missing = 0;
      var external = 0;
      var references = 0;
      for (final entry in (manifest['sha256'] as Map).entries) {
        final name = entry.key as String;
        if (name == 'database.sqlite') continue;
        final file = File(p.joinAll([root, ...name.split('/')]));
        expect(await file.exists(), isTrue);
        final folder = name.split('/').first;
        files[folder] = (files[folder] ?? 0) + 1;
        if ((await sha256.bind(file.openRead()).single).toString() !=
            entry.value) {
          expect(
            name.endsWith('.canvas') || name.contains('/.resource-views/'),
            isTrue,
          );
          changed++;
        }
        if (name.endsWith('.canvas')) {
          final canvas = jsonDecode(await file.readAsString()) as Map;
          for (final node in canvas['nodes'] as List? ?? const []) {
            final ref = node['file'];
            if (ref is! String) continue;
            references++;
            final parts = ref.replaceAll('\\', '/').split('/');
            final target = p.normalize(p.joinAll([root, ...parts]));
            if (!p.isWithin(root, target) ||
                !const {
                  'Notes',
                  'Attachments',
                  'Links',
                  'Boards',
                  'Exports',
                }.contains(parts.first)) {
              external++;
            } else if (!await File(target).exists()) {
              // Report source gaps separately. A broken reference introduced
              // by the importer or a missing archived file must fail the test.
              expect(originalRefs.contains((name, ref)), isTrue);
              expect((manifest['sha256'] as Map).containsKey(ref), isFalse);
              missing++;
            }
          }
        }
      }
      stdout.writeln(
        'schema=${manifest['schema']}, tables=${after.length}, rows=${after.values.fold(0, (a, b) => a + b)}',
      );
      for (final table in [
        'tasks',
        'projects',
        'goals',
        'habits',
        'spheres',
        'tags',
        'habit_entries',
        'resource_files',
      ]) {
        stdout.writeln('$table=${after[table]}');
      }
      stdout.writeln(
        'files=$files, rebased=$changed, references=$references, outside=$external, missing=$missing',
      );
      for (var launch = 1; launch <= 2; launch++) {
        final reopened = await DatabaseStorage.prepare(defaultDirectory: dir);
        expect(reopened.activePath, active.activePath);
        final app = DependencyContainer(
          databaseStorage: reopened,
          defaultGraphRoot: () async => p.join(dir.path, 'Pulse'),
          enableSync: false,
          enableTelegram: false,
          enableObsidian: false,
          enableMcp: false,
          enableAssistant: false,
        );
        try {
          await app.init();
          expect(app.graphStorageRepository.state.vaultPath, root);
          expect(app.graphStorageRepository.state.error == null, isTrue);
          await app.database.checkIntegrity();
          stdout.writeln(
            'launch=$launch, indexed notes=${app.graphStorageRepository.state.notes.length}',
          );
        } finally {
          await app.dispose();
        }
        final current = counts(active.activePath);
        compareRows(original.path, active.activePath);
        for (final key in [
          'tasks',
          'projects',
          'goals',
          'spheres',
          'habits',
          'habit_entries',
        ]) {
          expect(current[key], before[key]);
        }
      }
      if (missing + external > 0) {
        stdout.writeln(
          'WARNING: source archive has $missing unresolved local references and $external external references. Review before migration.',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
