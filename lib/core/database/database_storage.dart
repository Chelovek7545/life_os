import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';

enum DatabaseFileFailure {
  inaccessible,
  invalidPath,
  newerVersion,
  invalidFile,
  openFailed,
}

class DatabaseFileUnavailable extends FileSystemException {
  const DatabaseFileUnavailable(
    String message,
    String path, {
    this.reason = DatabaseFileFailure.inaccessible,
    this.details,
  }) : super(message, path);

  final DatabaseFileFailure reason;
  final String? details;
}

enum DatabaseFolderAction { replace, copy, useExisting }

class DatabaseFolderConflict {
  const DatabaseFolderConflict._(
    this.directory,
    this.copyFileName,
    this.canImport,
    this._version,
  );

  final String directory;
  final String copyFileName;
  final bool canImport;
  final String? _version;
  bool get canReplace => _version != null;
}

class DatabaseStorage {
  DatabaseStorage._(this._preferences, this.defaultDirectory) {
    final saved = _preferences.getString(_key);
    if (saved == null) return;
    final state = jsonDecode(saved) as Map<String, dynamic>;
    _configuredPath = state['active'] as String?;
    _pendingDirectory = state['pending'] as String?;
    _pendingFileName = state['pendingFile'] as String?;
    _replaceVersion = state['replaceVersion'] as String?;
    _useExisting = state['import'] == true;
  }

  static const _key = 'database_storage_v1';
  final SharedPreferences _preferences;
  final Directory defaultDirectory;
  String? _configuredPath;
  String? _pendingDirectory;
  String? _pendingFileName;
  String? _replaceVersion;
  bool _useExisting = false;
  String? _moveError;
  bool _recovering = false;

  String get activePath =>
      _configuredPath ?? p.join(defaultDirectory.path, databaseFileName);
  String? get pendingDirectory => _pendingDirectory;
  String? get pendingPath {
    final directory = _pendingDirectory;
    final fileName = _pendingFileName;
    return directory == null || fileName == null
        ? directory
        : p.join(directory, fileName);
  }

  String? get moveError => _moveError;

  static Future<DatabaseStorage> prepare({
    Directory? defaultDirectory,
    String? existingPath,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.containsKey(_key)) await preferences.reload();
    final storage = DatabaseStorage._(
      preferences,
      defaultDirectory ?? await defaultDatabaseDirectory(),
    );
    if (existingPath != null) {
      if (!p.isAbsolute(existingPath)) {
        throw DatabaseFileUnavailable(
          'Выберите локальный файл SQLite',
          existingPath,
          reason: DatabaseFileFailure.invalidPath,
        );
      }
      storage
        .._configuredPath = p.normalize(existingPath)
        .._pendingDirectory = null
        .._pendingFileName = null
        .._replaceVersion = null
        .._useExisting = false
        .._recovering = true;
    }
    if (storage._configuredPath != null) {
      await _requireDatabase(storage.activePath);
    }
    if (storage._pendingDirectory case final directory?) {
      try {
        await storage._relocate(directory);
      } catch (error) {
        storage._moveError = error.toString();
      }
    }
    return storage;
  }

  AppDatabase open() {
    return _openAt(
      activePath,
      mustExist: _configuredPath != null,
      validate: _recovering,
    );
  }

  static AppDatabase _openAt(
    String path, {
    required bool mustExist,
    bool validate = false,
  }) {
    final setup = validate ? _recoverySetup(path) : null;
    return AppDatabase(
      LazyDatabase(() async {
        if (mustExist) await _requireDatabase(path);
        return NativeDatabase.createInBackground(File(path), setup: setup);
      }),
    );
  }

  static DatabaseSetup _recoverySetup(String path) => (database) {
    final version =
        database.select('PRAGMA user_version').single['user_version'] as int;
    if (version > databaseSchemaVersion) {
      throw DatabaseFileUnavailable(
        'Для этой базы нужна более новая версия Pulse',
        path,
        reason: DatabaseFileFailure.newerVersion,
      );
    }
    final tables = database.select(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name IN ('tasks', 'projects', 'tags')",
    );
    if (version < 1 || tables.length != 3) {
      throw DatabaseFileUnavailable(
        'Выбранный файл не содержит базу данных Pulse',
        path,
        reason: DatabaseFileFailure.invalidFile,
      );
    }
    database.execute('BEGIN IMMEDIATE');
    database.execute('ROLLBACK');
  };

  Future<void> rememberOpenedPath() async {
    if (!_recovering && _configuredPath != null) return;
    await _save(
      active: activePath,
      pending: _pendingDirectory,
      fileName: _pendingFileName,
      replaceVersion: _replaceVersion,
      useExisting: _useExisting,
    );
    _recovering = false;
  }

  Future<DatabaseFolderConflict?> folderConflict(String directory) async {
    final resolved = await _resolveDirectory(directory);
    final base = p.join(resolved, databaseFileName);
    if (await _isActivePath(base) || !await _occupied(base)) return null;
    var number = 2;
    while (true) {
      final name = 'tasks-$number.sqlite';
      if (!await _occupied(p.join(resolved, name))) {
        return DatabaseFolderConflict._(
          resolved,
          name,
          await _isRegularFile(base),
          await _replaceableVersion(base),
        );
      }
      number++;
    }
  }

  Future<void> schedule(
    String? directory, {
    DatabaseFolderConflict? conflict,
    DatabaseFolderAction? action,
  }) async {
    if (directory == null) {
      await _save(active: _configuredPath, pending: null);
      _moveError = null;
      return;
    }
    final resolved = await _resolveDirectory(directory);
    final base = p.join(resolved, databaseFileName);
    if (await _isActivePath(base)) {
      await _save(active: _configuredPath, pending: null);
      _moveError = null;
      return;
    }
    if (action != null &&
        (conflict == null || !p.equals(conflict.directory, resolved))) {
      throw FileSystemException('Выберите действие для этой папки', resolved);
    }
    final fileName = action == DatabaseFolderAction.copy
        ? conflict!.copyFileName
        : databaseFileName;
    final path = p.join(resolved, fileName);
    final useExisting = action == DatabaseFolderAction.useExisting;
    final version = action == DatabaseFolderAction.replace
        ? conflict!._version
        : null;
    if (useExisting) {
      if (!await _isRegularFile(path)) {
        throw DatabaseFileUnavailable('Файл базы данных недоступен', path);
      }
      await _requireDatabase(path);
    } else if (action == DatabaseFolderAction.replace) {
      await _checkReplacement(path, version);
    } else {
      await _requireAvailable(path);
    }

    if (!useExisting) await _requireDatabase(activePath);
    final probe = await Directory(resolved).createTemp('.pulse-write-');
    await probe.delete();
    await _save(
      active: activePath,
      pending: resolved,
      fileName: fileName,
      replaceVersion: version,
      useExisting: useExisting,
    );
    _moveError = null;
  }

  Future<void> _relocate(String directory) async {
    final source = activePath;
    final resolved = await _resolveDirectory(directory);
    final fileName = _pendingFileName ?? databaseFileName;
    final base = p.join(resolved, fileName);
    if (await _isActivePath(base) ||
        (_pendingFileName == null &&
            p.equals(resolved, await _resolveDirectory(p.dirname(source))))) {
      await _save(active: _configuredPath, pending: null);
      return;
    }
    final path = _pendingFileName == null && await _occupied(base)
        ? p.join(resolved, 'tasks-${const Uuid().v4()}.sqlite')
        : base;
    if (_useExisting) {
      if (!await _isRegularFile(path)) {
        throw DatabaseFileUnavailable('Файл базы данных недоступен', path);
      }
      final database = _openAt(path, mustExist: true, validate: true);
      try {
        await database.customSelect('SELECT 1').get();
      } finally {
        await database.close();
      }
    } else if (_replaceVersion case final version?) {
      await _replaceDatabase(source, path, version);
    } else {
      await _requireAvailable(path);
      await _copyDatabase(source, path);
    }
    await _save(active: path, pending: null);
  }

  static Future<void> _copyDatabase(String source, String path) async {
    await _requireDatabase(source);
    final destination = await File(path).create(exclusive: true);
    try {
      final database = AppDatabase(
        NativeDatabase.createInBackground(File(source)),
      );
      try {
        // SQLite includes committed WAL pages in the snapshot.
        await database.customStatement('VACUUM INTO ?', [destination.path]);
      } finally {
        await database.close();
      }
      await _requireDatabase(destination.path);
    } catch (_) {
      try {
        await destination.delete();
      } on FileSystemException catch (error) {
        debugPrint('Could not remove the failed SQLite copy: $error');
      }
      rethrow;
    }
  }

  static Future<void> _replaceDatabase(
    String source,
    String path,
    String version,
  ) async {
    await _checkReplacement(path, version);
    final staged = p.join(
      p.dirname(path),
      '.pulse-${const Uuid().v4()}.sqlite',
    );
    await _copyDatabase(source, staged);
    try {
      await _checkReplacement(path, version);
      await File(staged).rename(path);
    } catch (_) {
      try {
        await File(staged).delete();
      } on FileSystemException catch (error) {
        debugPrint('Could not remove the temporary SQLite copy: $error');
      }
      rethrow;
    }
  }

  static Future<void> _checkReplacement(String path, String? version) async {
    if (version == null || await _replaceableVersion(path) != version) {
      throw FileSystemException(
        'Файл изменился или используется. Выберите действие заново',
        path,
      );
    }
  }

  static Future<bool> _isRegularFile(String path) async =>
      await FileSystemEntity.type(path, followLinks: false) ==
      FileSystemEntityType.file;

  static Future<String?> _replaceableVersion(String path) async {
    if (!await _isRegularFile(path) ||
        await _occupied(path, sidecarsOnly: true)) {
      return null;
    }
    final stat = await FileStat.stat(path);
    if (stat.type != FileSystemEntityType.file) return null;
    return '${stat.size}/${stat.modified.microsecondsSinceEpoch}/${stat.changed.microsecondsSinceEpoch}';
  }

  static Future<void> _requireAvailable(String path) async {
    if (await _occupied(path)) {
      throw FileSystemException(
        'Файл уже существует. Выберите действие для этой папки',
        path,
      );
    }
  }

  Future<bool> _isActivePath(String path) async =>
      p.equals(p.basename(path), p.basename(activePath)) &&
      p.equals(p.dirname(path), await _resolveDirectory(p.dirname(activePath)));

  Future<void> _save({
    required String? active,
    required String? pending,
    String? fileName,
    String? replaceVersion,
    bool useExisting = false,
  }) async {
    final saved = await _preferences.setString(
      _key,
      jsonEncode({
        'active': active,
        'pending': pending,
        if (fileName != null) 'pendingFile': fileName,
        if (replaceVersion != null) 'replaceVersion': replaceVersion,
        if (useExisting) 'import': true,
      }),
    );
    if (!saved) throw StateError('Не удалось сохранить расположение SQLite.');
    _configuredPath = active;
    _pendingDirectory = pending;
    _pendingFileName = fileName;
    _replaceVersion = replaceVersion;
    _useExisting = useExisting;
  }

  static Future<bool> _occupied(
    String path, {
    bool sidecarsOnly = false,
  }) async {
    for (final suffix in [if (!sidecarsOnly) '', '-wal', '-shm', '-journal']) {
      if (await FileSystemEntity.type('$path$suffix', followLinks: false) !=
          FileSystemEntityType.notFound) {
        return true;
      }
    }
    return false;
  }

  static Future<String> _resolveDirectory(String path) async {
    if (!p.isAbsolute(path)) {
      throw FileSystemException(
        'Выберите локальную папку с доступом на запись',
        path,
      );
    }
    final directory = Directory(p.normalize(path));
    if (!await directory.exists()) {
      throw FileSystemException('Папка недоступна', path);
    }
    return directory.resolveSymbolicLinks();
  }

  static Future<void> _requireDatabase(String path) async {
    final stat = await FileStat.stat(path);
    if (stat.type != FileSystemEntityType.file || stat.size < 100) {
      throw DatabaseFileUnavailable('Файл базы данных недоступен', path);
    }
  }
}
