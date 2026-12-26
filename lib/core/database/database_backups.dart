import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

enum BackupKind { migration, manual, recovery }

class MigrationFailure implements Exception {
  const MigrationFailure(this.cause, {required this.backupReady});
  final Object cause;
  final bool backupReady;
  @override
  String toString() => cause.toString();
}

class DatabaseBackup {
  const DatabaseBackup._(
    this.path,
    this.created,
    this.kind,
    this.version,
    this.size,
    this.digest,
  );
  final String path;
  final DateTime created;
  final BackupKind kind;
  final int version;
  final int size;
  final String digest;

  static final _pattern = RegExp(
    r'^(\d{16,18})-(manual|migration|recovery)-v(\d{1,9})-([a-f0-9]{64})\.sqlite$',
  );

  static bool isSnapshot(String path) => _pattern.hasMatch(p.basename(path));

  static Future<DatabaseBackup?> read(File file) async {
    final match = _pattern.firstMatch(p.basename(file.path));
    if (match == null) return null;
    final stamp = int.parse(match[1]!);
    return DatabaseBackup._(
      file.path,
      DateTime.fromMicrosecondsSinceEpoch(stamp),
      BackupKind.values.byName(match[2]!),
      int.parse(match[3]!),
      await file.length(),
      match[4]!,
    );
  }
}

/// One history per database, retained when switching to a restored working copy.
class DatabaseBackups {
  DatabaseBackups(
    this.source,
    this.documents, {
    this.preferences,
    String? history,
  }) : history = history ?? historyFor(source, documents);

  final String source;
  final Directory documents;
  final SharedPreferences? preferences;
  final String history;

  static String historyFor(String source, Directory documents) {
    final path = p.isWithin(documents.path, source)
        ? p.relative(source, from: documents.path)
        : source;
    return sha256.convert(utf8.encode(path)).toString().substring(0, 20);
  }

  String get _rootKey => 'sqlite.backup.roots.$history';
  List<String> get _roots => [
    for (final path in preferences?.getStringList(_rootKey) ?? const <String>[])
      path == '.' ? documents.path : path,
  ];
  String get root => _roots.firstOrNull ?? documents.path;
  String _folder(String root) =>
      p.join(root, 'Pulse', 'Backups', 'SQLite', history);
  String get directory => _folder(root);

  Future<void> useRoot(String value) async {
    if (!p.isAbsolute(value) || !await Directory(value).exists()) {
      throw FileSystemException('Backup folder unavailable', value);
    }
    final dir = await Directory(_folder(value)).create(recursive: true);
    final probe = await File(
      p.join(dir.path, const Uuid().v4()),
    ).create(exclusive: true);
    await probe.delete();
    if (!await preferences!.setStringList(
      _rootKey,
      {
        value,
        ..._roots,
      }.map((path) => p.equals(path, documents.path) ? '.' : path).toList(),
    )) {
      throw StateError('Backup location was not saved');
    }
  }

  Future<List<DatabaseBackup>> list() async {
    final entries = <DatabaseBackup>[];
    for (final folder in {documents.path, ..._roots}) {
      final dir = Directory(_folder(folder));
      try {
        if (!await dir.exists()) continue;
        await for (final file in dir.list(followLinks: false)) {
          if (file is! File) continue;
          final entry = await DatabaseBackup.read(file);
          if (entry != null) entries.add(entry);
        }
      } on FileSystemException {
        if (folder == root) rethrow;
      }
    }
    return entries..sort((a, b) => b.created.compareTo(a.created));
  }

  Future<DatabaseBackup> find(String path) async {
    final found = (await list()).where((e) => e.path == path).firstOrNull;
    if (found == null) throw FileSystemException('Snapshot not found', path);
    return found;
  }

  Future<void> delete(String path) async {
    await File((await find(path)).path).delete();
  }

  /// A missing/corrupt database cannot be vacuumed. It is still kept at its
  /// original path. Disk, permission and locking errors must stop recovery.
  Future<void> preserveCurrent() async {
    final path = source;
    final file = File(path);
    if (!await file.exists() || await file.length() < 100) return;
    final readable = await Isolate.run(() {
      try {
        final db = sqlite3.open(path, mode: OpenMode.readOnly);
        try {
          final check = db.select('PRAGMA integrity_check');
          return db.userVersion > 0 &&
              check.length == 1 &&
              check.single.values.first == 'ok';
        } finally {
          db.close();
        }
      } on SqliteException catch (error) {
        // SQLITE_CORRUPT / SQLITE_NOTADB
        if (error.resultCode == 11 || error.resultCode == 26) return false;
        rethrow;
      }
    });
    if (readable) await create(BackupKind.recovery);
  }

  Future<DatabaseBackup> create(BackupKind kind, {int? expectedVersion}) async {
    final dir = directory;
    final from = source;
    if (!await Directory(root).exists()) {
      throw FileSystemException('Backup folder unavailable', root);
    }
    await Directory(dir).create(recursive: true);
    final result = await Isolate.run(
      () => _snapshot(from, dir, kind, expectedVersion),
    );
    if (kind == BackupKind.recovery) await rotate(result);
    return result;
  }

  Future<void> rotate(DatabaseBackup result) async {
    final dir = directory;
    // Only rotate completed automatic snapshots in the current folder.
    try {
      final automatic = (await list()).where(
        (e) =>
            e.kind != BackupKind.manual &&
            e.path != result.path &&
            p.dirname(e.path) == dir,
      );
      for (final entry in automatic.skip(4)) {
        await File(entry.path).delete();
      }
    } on FileSystemException {
      // Retry on the next automatic snapshot.
    }
  }

  static Future<DatabaseBackup> _snapshot(
    String source,
    String dir,
    BackupKind kind,
    int? expectedVersion,
  ) async {
    final id = const Uuid().v4();
    final temp = File(p.join(dir, '.$id.partial'));
    try {
      final input = sqlite3.open(source, mode: OpenMode.readOnly);
      final int version;
      try {
        version = input.userVersion;
        if (version < 1 ||
            (expectedVersion != null && version != expectedVersion)) {
          throw StateError('Unexpected SQLite version: $version');
        }
        // Includes committed WAL pages. Never copy a live SQLite file directly.
        input.execute('VACUUM INTO ?', [temp.path]);
      } finally {
        input.close();
      }
      _verify(temp.path, version);
      final digest = await _digest(temp);
      if (kind == BackupKind.migration) {
        // A failed migration can be retried on every launch. Keep the good
        // snapshot without filling the disk or evicting other recovery points.
        await for (final file in Directory(dir).list(followLinks: false)) {
          if (file is! File || !file.path.endsWith('-$digest.sqlite')) continue;
          final previous = await DatabaseBackup.read(file);
          if (previous != null &&
              previous.kind == kind &&
              previous.version == version &&
              await _digest(file) == digest) {
            return previous;
          }
        }
      }
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final type = kind.name;
      final file = await temp.rename(
        p.join(dir, '$stamp-$type-v$version-$digest.sqlite'),
      );
      return (await DatabaseBackup.read(file))!;
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  Future<void> stage(String path, File candidate, int supported) async {
    final entry = await find(path);
    if (entry.version > supported) {
      throw StateError('Snapshot requires a newer Pulse');
    }
    await candidate.create(exclusive: true);
    try {
      await File(entry.path).openRead().pipe(candidate.openWrite());
      await Isolate.run(() async {
        if (await _digest(candidate) != entry.digest) {
          throw const FormatException('Snapshot checksum mismatch');
        }
        _verify(candidate.path, entry.version);
      });
    } catch (_) {
      await candidate.delete();
      rethrow;
    }
  }

  static Future<String> _digest(File file) async =>
      (await sha256.bind(file.openRead()).single).toString();

  static void _verify(String path, int version) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      if (db.userVersion != version ||
          db.select('PRAGMA integrity_check').single.values.first != 'ok' ||
          db
                  .select(
                    "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('tasks','projects','tags')",
                  )
                  .length !=
              3) {
        throw const FormatException('Invalid Pulse SQLite snapshot');
      }
    } finally {
      db.close();
    }
  }
}
