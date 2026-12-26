import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir, vault;
  late SharedPreferences prefs;
  late DatabaseStorage storage;
  Future<File> export() async => PulseArchive.export(
    storage: storage,
    temporary: await dir.createTemp('packed-'),
    files: const LocalVaultFiles(),
    root: vault.path,
    folders: const VaultFolders(),
    prefs: prefs,
  );
  Future<void> put(String name, String value) async {
    final f = File(p.join(vault.path, name));
    await f.parent.create(recursive: true);
    await f.writeAsString(value);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'tg_token': 'secret',
      'has_blur_enabled': true,
      'app_locale': 'ru',
      'pulse_annual_focus_2026': <String>['one'],
      'workspace.layout.v1': '{}',
    });
    prefs = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('pulse-transfer-');
    vault = await dir.createTemp('old-');
    storage = await DatabaseStorage.prepare(defaultDirectory: dir);
    final db = storage.open();
    try {
      await db.customStatement(
        "INSERT INTO resource_files(id,scope,local_path,file_type) VALUES('file',?,'Pulse/Attachments/one.bin','other')",
        [vault.path],
      );
      await db.customStatement(
        "INSERT INTO resources(entity_id,entity_type,file_type,file_path) VALUES('p','project','other','Pulse/Attachments/one.bin')",
      );
    } finally {
      await db.close();
    }
    await storage.rememberOpenedPath();
    await put('Pulse/Notes/Тест.md', 'note');
    await put(
      'Pulse/Boards/a.canvas',
      jsonEncode({
        'nodes': [
          {'file': 'Pulse/Notes/Тест.md'},
        ],
      }),
    );
    await put(
      'Pulse/Boards/.resource-views/p.json',
      '{"pinned":["note:Pulse/Notes/Тест.md"]}',
    );
    await put('Pulse/Links/nested/x.link', 'site');
    await put('Pulse/Attachments/one.bin', 'binary');
    await put('Pulse/Canvases/a.canvas', 'export');
    await put('Pulse/Backups/private.txt', 'hidden');
    await put('external.md', 'external');
    await Directory(p.join(vault.path, 'Pulse/Attachments/empty')).create();
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  test(
    'full archive restores a new database, managed folders, file paths and portable settings',
    () async {
      final zip = await export();
      final content = ZipDecoder().decodeBytes(await zip.readAsBytes());
      expect(content.files.map((e) => e.name), isNot(contains('external.md')));
      expect(
        content.files.map((e) => e.name),
        isNot(contains('Backups/private.txt')),
      );
      expect(
        utf8.decode(content.findFile('manifest.json')!.readBytes()!),
        isNot(contains('tg_token')),
      );
      await prefs.setString('tg_token', 'other');
      await prefs.setBool('has_blur_enabled', false);
      await put('Pulse/Notes/Тест.md', 'changed');
      await PulseArchive.schedule(zip, storage, prefs);
      var paused = false;
      final previous = storage.activePath;
      await PulseArchive.applyPending(prefs, storage, () async {
        paused = true;
      });
      expect(paused, true);
      expect(PulseArchive.pending(prefs), false);
      expect(prefs.getBool('has_blur_enabled'), true);
      expect(prefs.getString('tg_token'), 'other');
      expect(prefs.getStringList('pulse_annual_focus_2026'), ['one']);
      final active = await DatabaseStorage.prepare(defaultDirectory: dir);
      expect(active.activePath, isNot(previous));
      expect(await File(previous).exists(), true);
      final root =
          jsonDecode(prefs.getString('graph_storage_target_v1')!)['localPath']
              as String;
      expect(await File(p.join(root, 'Notes/Тест.md')).readAsString(), 'note');
      expect(
        await File(p.join(vault.path, 'Pulse/Notes/Тест.md')).readAsString(),
        'changed',
      );
      expect(await Directory(p.join(root, 'Attachments/empty')).exists(), true);
      expect(
        await File(p.join(root, 'Boards/a.canvas')).readAsString(),
        contains('Notes/Тест.md'),
      );
      expect(
        await File(p.join(root, 'Links/nested/x.link')).readAsString(),
        'site',
      );
      expect(
        await File(
          p.join(root, 'Boards/.resource-views/p.json'),
        ).readAsString(),
        contains('note:Notes/Тест.md'),
      );
      final db = active.open();
      try {
        final row = await db.select(db.resourceFiles).getSingle();
        expect(row.scope, root);
        expect(row.localPath, 'Attachments/one.bin');
        expect(
          (await db.select(db.resources).getSingle()).filePath,
          row.localPath,
        );
      } finally {
        await db.close();
      }
    },
  );
  test(
    'cancel and failed import preserve existing settings and data',
    () async {
      final file = await export();
      await PulseArchive.schedule(file, storage, prefs);
      await PulseArchive.cancel(prefs, dir);
      expect(storage.importPending, false);
      await PulseArchive.schedule(file, storage, prefs);
      await prefs.setString('app_locale', 'en');
      final original = storage.activePath;
      await expectLater(
        PulseArchive.applyPending(prefs, storage, () async {
          throw StateError('sync');
        }),
        throwsStateError,
      );
      expect(prefs.getString('app_locale'), 'en');
      expect(storage.activePath, original);
      expect(storage.importPending, false);
    },
  );
  test(
    'corrupt payload and traversal entries are rejected before restart',
    () async {
      final file = await export();
      final bytes = await file.readAsBytes();
      final index = latin1.decode(bytes).indexOf('binary');
      expect(index, greaterThan(0));
      bytes[index] ^= 1;
      await file.writeAsBytes(bytes);
      await expectLater(
        PulseArchive.schedule(file, storage, prefs),
        throwsA(anything),
      );
      expect(storage.importPending, false);
      final bad = File(p.join(dir.path, 'unsafe.zip'));
      final encoder = ZipFileEncoder()
        ..create(bad.path, level: ZipFileEncoder.store);
      encoder.addArchiveFile(ArchiveFile.string('../escape.txt', 'invalid'));
      await encoder.close();
      await expectLater(
        PulseArchive.schedule(bad, storage, prefs),
        throwsA(anything),
      );
      expect(storage.importPending, false);
      expect(await File(p.join(dir.path, 'escape.txt')).exists(), false);
    },
  );
  test('malformed archive cannot schedule or change state', () async {
    final bad = File(p.join(dir.path, 'bad.zip'));
    await bad.writeAsString('not a zip');
    await expectLater(
      PulseArchive.schedule(bad, storage, prefs),
      throwsA(anything),
    );
    expect(storage.importPending, false);
  });
}
