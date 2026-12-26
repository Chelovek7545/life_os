import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'database_backups.dart';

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
  static Object causeOf(Object error) {
    while (error is DriftRemoteException) {
      error = error.remoteCause;
    }
    return error;
  }

  DatabaseStorage._(this._preferences, this.defaultDirectory) {
    final saved = _preferences.getString(_key);
    if (saved == null) return;
    final state = jsonDecode(saved) as Map<String, dynamic>;
    _configuredPath = state['active'] as String?;
    // The app container may move after an iOS update.
    final name = state['documentsFile'] as String?;
    if (name != null && p.isRelative(name) && name.endsWith('.sqlite')) {
      final path = p.normalize(p.join(defaultDirectory.path, name));
      if (p.isWithin(defaultDirectory.path, path)) _configuredPath = path;
    }
    _history = state['history'] as String?;
    _syncProfile = state['syncProfile'] as String?;
    _pendingDirectory = state['pending'] as String?;
    _pendingFileName = state['pendingFile'] as String?;
    _replaceVersion = state['replaceVersion'] as String?;
    _useExisting = state['import'] == true;
  }

  static const _key = 'database_storage_v1';
  final SharedPreferences _preferences;
  final Directory defaultDirectory;
  String? _configuredPath;
  String? _history;
  String? _syncProfile;
  String? get syncProfile => _syncProfile;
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

  DatabaseBackups get backups => _backupsAt(activePath);
  DatabaseBackups _backupsAt(String path) => DatabaseBackups(
    path,
    defaultDirectory,
    preferences: _preferences,
    history: path == activePath ? _history : null,
  );

  String get _restoreKey => 'sqlite.restore.${backups.history}';
  String? get pendingRestore => _preferences.getString(_restoreKey);

  bool get importPending =>
      _preferences.containsKey('pulse.archive.pending.v1');

  Future<void> validateImport(File file) async {
    if (pendingRestore != null || pendingPath != null) {
      throw StateError('Another restore is pending');
    }
    final db = _openAt(file.path, mustExist: true, validate: true);
    try {
      await db.checkIntegrity();
      await (db.select(db.tasks)..limit(1)).get();
      await (db.select(db.projects)..limit(1)).get();
      await (db.select(db.tags)..limit(1)).get();
    } finally {
      await db.close();
    }
  }

  Future<void> activateImport(File file) async {
    await _requireDatabase(file.path);
    final profile = const Uuid().v4();
    final db = _openAt(file.path, mustExist: true, validate: true);
    try {
      // The archive carries history, never the source installation's keys.
      // Keep revision authors intact and replay feeds under a fresh device ID.
      await db.transaction(() async {
        await db
            .update(db.syncIdentities)
            .write(SyncIdentitiesCompanion(deviceId: Value(profile)));
        await db.delete(db.syncCursors).go();
      });
    } finally {
      await db.close();
    }
    await _save(active: file.path, pending: null, syncProfile: profile);
  }

  /// Older ZIP imports inherited the sender's device ID. Only migrate the
  /// managed import directory, never a manually selected database.
  Future<void> repairLegacyImport({
    required Future<String?> Function() readDeviceId,
    required Future<void> Function() pauseSync,
  }) async {
    final file = File(activePath);
    if (_syncProfile != null ||
        _recovering ||
        pendingPath != null ||
        p.basename(file.path) != 'database.sqlite' ||
        !p.equals(file.parent.parent.path, defaultDirectory.path) ||
        !p.basename(file.parent.path).startsWith('PulseImport-')) {
      return;
    }
    final db = open();
    try {
      final identity = await db.select(db.syncIdentities).getSingleOrNull();
      if (identity == null) return;
      try {
        if (identity.deviceId ==
            await readDeviceId().timeout(const Duration(seconds: 5))) {
          return;
        }
      } catch (_) {
        // A locked key store must neither rotate keys nor block offline use.
        // The sync service reports unavailable credentials separately.
        return;
      }
    } finally {
      await db.close();
    }
    await pauseSync();
    await activateImport(file);
  }

  Future<void> scheduleRestore(String? path) async {
    if (path != null) {
      if (pendingPath != null || importPending) {
        throw StateError('Database move or import pending');
      }
      await backups.find(path);
    }
    final saved = path == null
        ? await _preferences.remove(_restoreKey)
        : await _preferences.setString(_restoreKey, path);
    if (!saved) throw StateError('Restore request was not saved');
  }

  /// Also works when opening the active database failed. No migration, pending
  /// move or file creation is performed while presenting recovery choices.
  static Future<DatabaseStorage> forRecovery({
    Directory? defaultDirectory,
  }) async {
    return DatabaseStorage._(
      await SharedPreferences.getInstance(),
      defaultDirectory ?? await defaultDatabaseDirectory(),
    );
  }

  /// Called only during startup before plugins or the live database are opened.
  Future<void> restore(
    String path, {
    required Future<void> Function() pauseSync,
  }) async {
    final archive = backups;
    final source = File(activePath);
    final parent = await source.parent.exists()
        ? source.parent
        : defaultDirectory;
    final candidate = File(
      p.join(parent.path, 'tasks-restored-${const Uuid().v4()}.sqlite'),
    );
    await archive.stage(path, candidate, databaseSchemaVersion);
    try {
      final db = AppDatabase(
        NativeDatabase.createInBackground(candidate),
        DatabaseBackups(
          candidate.path,
          defaultDirectory,
          preferences: _preferences,
          history: archive.history,
        ),
      );
      try {
        await db.checkIntegrity();
        await (db.select(db.tasks)..limit(1)).get();
      } finally {
        await db.close();
      }
      await archive.preserveCurrent();
      await pauseSync();
      await _save(
        active: candidate.path,
        pending: null,
        history: archive.history,
      );
    } catch (error, stack) {
      if (await candidate.exists()) await candidate.delete();
      Error.throwWithStackTrace(causeOf(error), stack);
    }
  }

  static Future<DatabaseStorage> prepare({
    Directory? defaultDirectory,
    String? existingPath,
    Future<void> Function()? pauseSync,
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
        .._history = null
        .._syncProfile = null
        .._configuredPath = p.normalize(existingPath)
        .._pendingDirectory = null
        .._pendingFileName = null
        .._replaceVersion = null
        .._useExisting = false
        .._recovering = true;
    }
    if (existingPath == null && storage.pendingRestore != null) {
      final request = storage.pendingRestore!;
      if (pauseSync == null) throw StateError('Restore requires stopped sync');
      // Consume before processing, so an interrupted startup cannot replay it.
      await storage.scheduleRestore(null);
      await storage.restore(request, pauseSync: pauseSync);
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

  AppDatabase _openAt(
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
      _backupsAt(path),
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
    if (directory != null && (pendingRestore != null || importPending)) {
      throw StateError('Restore pending');
    }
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
    await _save(
      active: path,
      pending: null,
      history: _useExisting ? null : backups.history,
    );
  }

  Future<void> _copyDatabase(String source, String path) async {
    await _requireDatabase(source);
    final destination = await File(path).create(exclusive: true);
    try {
      final database = AppDatabase(
        NativeDatabase.createInBackground(File(source)),
        _backupsAt(source),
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

  Future<void> _replaceDatabase(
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
    String? history,
    String? syncProfile,
    String? fileName,
    String? replaceVersion,
    bool useExisting = false,
  }) async {
    final nextHistory = history ?? (active == activePath ? _history : null);
    final nextProfile =
        syncProfile ??
        (active == activePath || history != null ? _syncProfile : null);
    final saved = await _preferences.setString(
      _key,
      jsonEncode({
        'active': active,
        if (Platform.isIOS &&
            active != null &&
            p.isWithin(defaultDirectory.path, active))
          'documentsFile': p.relative(active, from: defaultDirectory.path),
        'history': ?nextHistory,
        'syncProfile': ?nextProfile,
        'pending': pending,
        'pendingFile': ?fileName,
        'replaceVersion': ?replaceVersion,
        if (useExisting) 'import': true,
      }),
    );
    if (!saved) throw StateError('Не удалось сохранить расположение SQLite.');
    _configuredPath = active;
    _history = nextHistory;
    _syncProfile = nextProfile;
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
    if (DatabaseBackup.isSnapshot(path)) {
      throw DatabaseFileUnavailable(
        'Откройте копию через «Резервные копии»',
        path,
        reason: DatabaseFileFailure.invalidPath,
      );
    }
    final stat = await FileStat.stat(path);
    if (stat.type != FileSystemEntityType.file || stat.size < 100) {
      throw DatabaseFileUnavailable('Файл базы данных недоступен', path);
    }
  }
}
