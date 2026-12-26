import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'database_backups.dart';
import 'database_storage.dart';

class ArchiveImportFailure implements Exception {
  const ArchiveImportFailure(this.cause);
  final Object cause;
  @override
  String toString() => cause.toString();
}

/// Portable backups contain committed data from one Pulse vault. All paths in
/// the archive are relative to the restored local vault, even for SAF sources.
class PulseArchive {
  static const _pending = 'pulse.archive.pending.v1';
  static const _rollback = 'pulse.archive.rollback.v1';
  static const _target = 'graph_storage_target_v1';
  static const _folders = {
    'Boards',
    'Notes',
    'Links',
    'Attachments',
    'Exports',
  };
  static const _prefs = {
    'app_locale',
    'has_blur_enabled',
    'library_show_obsidian_vault',
    'canvas_focus_zoom',
    'life_graph.last_sphere',
    'pulse_board_layouts_v1',
    'workspace.layout.v1',
    'sync.local.sections',
    'windows_updates_automatic',
    'macos_updates_automatic',
  };
  static bool _portable(String key) =>
      _prefs.contains(key) ||
      RegExp(r'^pulse_annual_focus_\d{4}$').hasMatch(key);

  static Map<String, dynamic> _settings(SharedPreferences prefs) => {
    for (final key in prefs.getKeys().where(_portable)) key: prefs.get(key),
  };

  static void _check(bool ok) {
    if (!ok) throw const FormatException('Invalid Pulse archive');
  }

  static void _safe(String path) {
    final parts = path.split('/');
    _check(
      path.length <= 2048 &&
          parts.length <= 64 &&
          parts.every(
            (name) =>
                name.isNotEmpty &&
                name.length <= 255 &&
                !name.endsWith('.') &&
                !name.endsWith(' ') &&
                !RegExp(r'[\\:\x00-\x1f*?"<>|]').hasMatch(name) &&
                !RegExp(
                  r'^(con|prn|aux|nul|com\d|lpt\d)(\.|$)',
                  caseSensitive: false,
                ).hasMatch(name),
          ),
    );
  }

  static Future<String> _digest(File file) async =>
      (await sha256.bind(file.openRead()).single).toString();

  static Future<File> export({
    required DatabaseStorage storage,
    required Directory temporary,
    required VaultFiles files,
    required String root,
    required VaultFolders folders,
    required SharedPreferences prefs,
    Future<void> Function(String, File)? copyShared,
  }) async {
    _check(
      root.isNotEmpty &&
          await files.type(root) == FileSystemEntityType.directory,
    );
    final canonical = await files.canonicalPath(root);
    final base = p.posix.dirname(folders.boards);
    final paths = {
      'Boards': folders.boards,
      'Notes': folders.notes,
      'Exports': folders.exports,
      'Links': p.posix.normalize(p.posix.join(base, 'Links')),
      'Attachments': p.posix.normalize(p.posix.join(base, 'Attachments')),
    };
    final portable = _settings(prefs);
    final snapshot = await DatabaseBackups(
      storage.activePath,
      temporary,
    ).create(BackupKind.manual, expectedVersion: databaseSchemaVersion);
    final inputs = <String, String>{'database.sqlite': snapshot.path};
    final empty = <String>[];
    Future<void> visit(String source, String name) async {
      _safe(name);
      final original = await files.canonicalPath(source);
      if (!p.isWithin(canonical, original)) {
        throw FileSystemException('Outside Pulse', source);
      }
      final children = await files.list(source);
      if (children.isEmpty) empty.add(name);
      for (final entry in children) {
        _safe(entry.name);
        _check(!entry.name.contains('/'));
        final path = p.join(source, entry.name);
        final relative = '$name/${entry.name}';
        if (entry.type == FileSystemEntityType.directory) {
          await visit(path, relative);
        } else if (entry.type == FileSystemEntityType.file) {
          _safe(relative);
          _check(p.isWithin(canonical, await files.canonicalPath(path)));
          if (path.startsWith('/.pulse-android-folder/')) {
            final local = File(p.join(temporary.path, const Uuid().v4()));
            if (copyShared == null) {
              throw StateError('Android file provider unavailable');
            }
            await copyShared(path, local);
            inputs[relative] = local.path;
          } else {
            inputs[relative] = path;
          }
        } else {
          throw FileSystemException('Unsupported link in backup', path);
        }
      }
    }

    for (final item in paths.entries) {
      _safe(item.value);
      final dir = p.joinAll([root, ...item.value.split('/')]);
      final type = await files.type(dir, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      _check(type == FileSystemEntityType.directory);
      await visit(dir, item.key);
    }
    final output = File(p.join(temporary.path, 'Pulse.zip'));
    await _pack(output, inputs, {
      'format': 'Pulse/1',
      'schema': snapshot.version,
      'root': p.normalize(root),
      'folders': paths,
      'settings': portable,
      'empty': empty,
      'created': DateTime.now().toUtc().toIso8601String(),
    });
    await _read(output, null);
    return output;
  }

  static Future<void> _pack(
    File output,
    Map<String, String> inputs,
    Map<String, dynamic> meta,
  ) => Isolate.run(() async {
    final encoder = ZipFileEncoder()
      ..create(output.path, level: ZipFileEncoder.store);
    final checks = <String, String>{};
    try {
      for (final item in inputs.entries) {
        final file = File(item.value);
        final before = await file.stat();
        checks[item.key] = await _digest(file);
        await encoder.addFile(file, item.key, ZipFileEncoder.store);
        final after = await file.stat();
        if (before.size != after.size || before.modified != after.modified) {
          throw FileSystemException('Changed during export', file.path);
        }
      }
      final manifest = File(p.join(output.parent.path, 'manifest.json'));
      await manifest.writeAsString(jsonEncode({...meta, 'sha256': checks}));
      await encoder.addFile(manifest, 'manifest.json', ZipFileEncoder.store);
    } finally {
      await encoder.close();
    }
  });

  static bool pending(SharedPreferences prefs) => prefs.containsKey(_pending);
  static bool needsStartup(SharedPreferences prefs) =>
      pending(prefs) || prefs.containsKey(_rollback) || Platform.isIOS;
  static Future<void> cancel(
    SharedPreferences prefs,
    Directory documents,
  ) async {
    final id = prefs.getString(_pending);
    if (id == null) return;
    final path = _incoming(documents, id);
    if (!await prefs.remove(_pending)) throw StateError('Cannot cancel import');
    if (await path.exists()) await path.delete();
  }

  static File _incoming(Directory documents, String id) {
    _check(RegExp(r'^[0-9a-f-]{36}$').hasMatch(id));
    return File(p.join(documents.path, '.pulse-import-$id.zip'));
  }

  static Future<void> schedule(
    File file,
    DatabaseStorage storage,
    SharedPreferences prefs,
  ) async {
    if (pending(prefs) ||
        storage.pendingPath != null ||
        storage.pendingRestore != null) {
      throw StateError('Another restore is pending');
    }
    final id = const Uuid().v4();
    final target = _incoming(storage.defaultDirectory, id);
    await target.create(exclusive: true);
    try {
      await file.openRead().pipe(target.openWrite());
      await _read(target, null);
      if (!await prefs.setString(_pending, id)) {
        throw StateError('Cannot schedule import');
      }
    } catch (_) {
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  // Accept only our stored (uncompressed) ZIP layout. Do not follow links,
  // use absolute names, extract unlisted items, or overwrite existing files.
  static Future<Map<String, dynamic>> _read(File zip, Directory? dest) =>
      Isolate.run(() async {
        final input = InputFileStream(zip.path);
        final total = input.length;
        try {
          final seen = <String>{};
          var size = 0;
          final archive = ZipDecoder().decodeStream(
            input,
            verify: true,
            callback: (entry) {
              _safe(entry.name);
              _check(
                entry.isFile &&
                    !entry.isSymbolicLink &&
                    entry.compression == CompressionType.none &&
                    seen.add(entry.name.toLowerCase()) &&
                    seen.length <= 100000,
              );
              size += entry.size;
              _check(size <= total && entry.size >= 0);
            },
          );
          final manifest = archive.findFile('manifest.json');
          _check(manifest != null && manifest.size < 16 * 1024 * 1024);
          final meta =
              jsonDecode(utf8.decode(manifest!.readBytes()!))
                  as Map<String, dynamic>;
          final hashes = meta['sha256'] as Map<String, dynamic>;
          final paths = meta['folders'] as Map<String, dynamic>;
          _check(
            meta['format'] == 'Pulse/1' &&
                meta['schema'] is int &&
                meta['schema'] > 0 &&
                meta['schema'] <= databaseSchemaVersion &&
                meta['root'] is String &&
                hashes.length + 1 == archive.length &&
                hashes.containsKey('database.sqlite') &&
                paths.length == _folders.length,
          );
          for (final key in _folders) {
            _safe(paths[key] as String);
          }
          _validateSettings(meta['settings'] as Map<String, dynamic>);
          for (final name in (meta['empty'] as List).cast<String>()) {
            _safe(name);
            _check(_folders.contains(name.split('/').first));
            if (dest != null) {
              await Directory(
                p.joinAll([dest.path, 'vault', ...name.split('/')]),
              ).create(recursive: true);
            }
          }
          for (final entry in archive) {
            final name = entry.name;
            if (name == 'manifest.json') continue;
            final db = name == 'database.sqlite';
            _check(
              hashes[name] is String &&
                  (db ||
                      _folders.contains(name.split('/').first) &&
                          name.contains('/')),
            );
            if (dest == null) {
              // The format stores each entry without compression, so its
              // contents can be checked in chunks without a second extraction.
              final raw = entry.rawContent!.getStream(decompress: false);
              _check(raw.length == entry.size);
              Stream<List<int>> chunks() async* {
                while (!raw.isEOS) {
                  yield raw
                      .readBytes(raw.length.clamp(1, 262144))
                      .toUint8List();
                }
              }

              _check(
                (await sha256.bind(chunks()).single).toString() == hashes[name],
              );
              continue;
            }
            final file = File(
              p.joinAll([dest.path, if (!db) 'vault', ...name.split('/')]),
            );
            await file.parent.create(recursive: true);
            await file.create(exclusive: true);
            final stream = OutputFileStream(file.path);
            try {
              entry.writeContent(stream);
            } finally {
              await stream.close();
            }
            _check(
              await file.length() == entry.size &&
                  await _digest(file) == hashes[name],
            );
          }
          return meta;
        } finally {
          await input.close();
        }
      });

  static void _validateSettings(Map<String, dynamic> values) {
    for (final entry in values.entries) {
      final v = entry.value;
      _check(_portable(entry.key));
      switch (entry.key) {
        case 'canvas_focus_zoom':
          _check(v is num && v.isFinite);
        case 'has_blur_enabled':
        case 'library_show_obsidian_vault':
        case 'windows_updates_automatic':
        case 'macos_updates_automatic':
          _check(v is bool);
        case 'app_locale':
          _check(v == 'ru' || v == 'en');
        case 'life_graph.last_sphere':
          _check(v is String);
        case 'workspace.layout.v1':
        case 'pulse_board_layouts_v1':
          _check(v is String && jsonDecode(v) is Map);
        default:
          _check(v is List && v.every((item) => item is String));
      }
    }
  }

  static Future<void> _write(
    SharedPreferences prefs,
    Map<String, dynamic> values,
  ) async {
    for (final key in {
      ...prefs.getKeys().where(_portable),
      _target,
      ...values.keys,
    }) {
      _check(key == _target || _portable(key));
      final ok = await switch (values[key]) {
        null => prefs.remove(key),
        String s => prefs.setString(key, s),
        bool b => prefs.setBool(key, b),
        num n => prefs.setDouble(key, n.toDouble()),
        List l => prefs.setStringList(key, l.cast<String>()),
        _ => throw const FormatException('Unknown preference'),
      };
      if (!ok) throw StateError('Cannot save $key');
    }
  }

  /// Process one import before initializing settings, opening Drift or starting
  /// network services. The active database pointer is the commit marker.
  static Future<void> applyPending(
    SharedPreferences prefs,
    DatabaseStorage storage,
    Future<void> Function() pauseSync,
  ) async {
    if (Platform.isIOS) {
      final target = prefs.getString(_target);
      if (target != null) {
        final value = jsonDecode(target) as Map<String, dynamic>;
        final path = value['localPath'] as String?;
        if (value['mode'] == 'local' &&
            path != null &&
            p.basename(path) == 'vault' &&
            p.basename(p.dirname(path)).startsWith('PulseImport-')) {
          final corrected = p.join(
            storage.defaultDirectory.path,
            p.basename(p.dirname(path)),
            'vault',
          );
          if (corrected != path && await Directory(corrected).exists()) {
            await prefs.setString(
              _target,
              jsonEncode({...value, 'localPath': corrected}),
            );
          }
        }
      }
    }
    final journal = prefs.getString(_rollback);
    if (journal != null) {
      final data = jsonDecode(journal);
      if (storage.activePath != data['next']) {
        await _write(prefs, data['previous']);
      }
      if (!await prefs.remove(_rollback)) {
        throw StateError('Cannot finish recovery');
      }
    }
    final id = prefs.getString(_pending);
    if (id == null) return;
    final docs = storage.defaultDirectory;
    final zip = _incoming(docs, id);
    if (!await prefs.remove(_pending)) {
      throw StateError('Cannot consume import request');
    }
    final dest = await docs.createTemp('PulseImport-');
    final database = File(p.join(dest.path, 'database.sqlite'));
    final vault = Directory(p.join(dest.path, 'vault'));
    var committed = false;
    try {
      final data = await _read(zip, dest);
      await vault.create(recursive: true);
      await _rebase(database.path, vault.path, data);
      final previous = {..._settings(prefs), _target: prefs.getString(_target)};
      await storage.validateImport(database);
      await storage.backups.preserveCurrent();
      await pauseSync();
      if (!await prefs.setString(
        _rollback,
        jsonEncode({'previous': previous, 'next': database.path}),
      )) {
        throw StateError('Cannot save import journal');
      }
      try {
        await _write(prefs, {
          ...data['settings'] as Map<String, dynamic>,
          _target: jsonEncode({'mode': 'local', 'localPath': vault.path}),
        });
        await storage.activateImport(database);
        committed = true;
      } catch (_) {
        await _write(prefs, previous);
        rethrow;
      }
      await prefs.remove(_rollback);
    } finally {
      if (!committed && await dest.exists()) await dest.delete(recursive: true);
      if (await zip.exists()) await zip.delete();
    }
  }

  static Future<void> _rebase(
    String path,
    String vault,
    Map<String, dynamic> data,
  ) => Isolate.run(() async {
    final source = (data['root'] as String).replaceAll('\\', '/');
    final folders = (data['folders'] as Map).cast<String, String>();
    String relative(String value) {
      final normalized = value.replaceAll('\\', '/');
      final local = normalized.startsWith('$source/')
          ? normalized.substring(source.length + 1)
          : normalized;
      for (final folder in folders.entries) {
        final prefix = folder.value;
        if (local.startsWith('$prefix/')) {
          return folder.key + local.substring(prefix.length);
        }
      }
      return value;
    }

    final db = sqlite3.open(path, mode: OpenMode.readWrite);
    try {
      db.execute('PRAGMA trusted_schema = OFF');
      _check(
        db.userVersion == data['schema'] &&
            db.select('PRAGMA integrity_check').single.values.first == 'ok',
      );
      if (db.userVersion >= 19) {
        db.execute('BEGIN');
        for (final row in db.select(
          'SELECT id,local_path FROM resource_files WHERE scope=?',
          [data['root']],
        )) {
          final previous = row['local_path'] as String;
          final next = relative(previous);
          if (previous != next) {
            db.execute('UPDATE resources SET file_path=? WHERE file_path=?', [
              next,
              previous,
            ]);
          }
          db.execute(
            'UPDATE resource_files SET scope=?,local_path=? WHERE scope=? AND id=?',
            [vault, next, data['root'], row['id']],
          );
        }
        db.execute('COMMIT');
      }
    } finally {
      db.close();
    }
    final boards = Directory(p.join(vault, 'Boards'));
    if (!await boards.exists()) return;
    await for (final file in boards.list(recursive: true, followLinks: false)) {
      if (file is! File) continue;
      if (p.basename(file.parent.path) == '.resource-views' &&
          file.path.endsWith('.json')) {
        final view = jsonDecode(await file.readAsString()) as Map;
        if (view['pinned'] case final List pins) {
          view['pinned'] = [
            for (final pin in pins)
              if (pin is String && pin.startsWith('note:'))
                'note:${relative(pin.substring(5))}'
              else
                pin,
          ];
          await file.writeAsString(jsonEncode(view), flush: true);
        }
      }
      if (!file.path.endsWith('.canvas')) continue;
      final board = jsonDecode(await file.readAsString()) as Map;
      var changed = false;
      for (final node in board['nodes'] as List? ?? const []) {
        for (final key in ['file', 'background']) {
          final value = node[key];
          if (value is String && value != relative(value)) {
            node[key] = relative(value);
            changed = true;
          }
        }
      }
      if (changed) await file.writeAsString(jsonEncode(board), flush: true);
    }
  });
}
