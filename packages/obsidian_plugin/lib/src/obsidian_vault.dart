import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'vault_files.dart';

class _MarkdownReferences {
  _MarkdownReferences(
    this.source,
    String path,
    this.modifiedAt, {
    Set<String>? targets,
  }) : targets = targets ?? localMarkdownTargets(source, path);
  final String source;
  final Set<String> targets;
  final DateTime? modifiedAt;
}

class ObsidianVault
    implements
        VaultNotesApi,
        NotesLibrarySourcesApi,
        ObsidianLibraryApi,
        VaultCanvasApi,
        VaultCanvasBoardsApi,
        CanvasStorageFoldersApi,
        MarkdownNoteSaveApi,
        MarkdownNoteDeleteApi,
        MarkdownNoteFoldersApi,
        MarkdownNoteRenameApi {
  ObsidianVault({
    VaultFiles files = const LocalVaultFiles(),
    Stream<FileSystemEvent> Function(Directory)? watchDirectory,
  }) : _files = files,
       _watchDirectory = watchDirectory == null
           ? files.watch
           : ((path) => watchDirectory(Directory(path)));
  final VaultFiles _files;
  final Stream<FileSystemEvent> Function(String) _watchDirectory;
  final _changes = StreamController<VaultState>.broadcast();
  @override
  VaultState get obsidianState => state;
  VaultState? _graphSource, _graphMarkdown;
  String? _graphNotesFolder;
  @override
  VaultState get graphMarkdownState {
    if (identical(_graphSource, state) && _graphNotesFolder == folders.notes) {
      return _graphMarkdown!;
    }
    _graphSource = state;
    _graphNotesFolder = folders.notes;
    if (state.vaultPath.isEmpty) return _graphMarkdown = VaultState();
    final directory = p.normalize(
      p.joinAll([state.vaultPath, ...p.posix.split(folders.notes)]),
    );
    return _graphMarkdown = VaultState(
      vaultPath: directory,
      directories: state.directories
          .where((path) => p.isWithin(directory, path))
          .toList(),
      notes: [
        for (final note in state.notes)
          if (p.isWithin(directory, note.absolutePath)) note,
      ],
      isLoading: state.isLoading && !_libraryBusy,
      error: state.error,
    );
  }

  final _noteRenames = StreamController<NotePathChange>.broadcast();
  final _renamedPaths = <String, String>{};
  final _markdownReferences = <String, _MarkdownReferences>{};
  final _dirtyMarkdownPaths = <String>{};
  bool _markdownTreeDirty = false;
  int _fileEventVersion = 0;
  bool _scanLibrary = true;
  bool _backgroundLibrary = false;
  bool _externalSnapshot = false;
  bool _libraryBusy = false;
  Object? _libraryRequest;
  Future<void>? _libraryLoad;
  ObsidianVault? _libraryScanner;
  final _libraryWatchDirectories = <String>{};
  final _libraryEdits = <String, _MarkdownReferences>{};
  int _libraryExternalVersion = 0;

  bool _managedPath(String path) {
    final managed = _folderPath(state.vaultPath, folders.notes);
    return p.equals(path, managed) || p.isWithin(managed, path);
  }

  void _cancelLibraryLoading() {
    _libraryRequest = null;
    _libraryLoad = null;
    _libraryBusy = false;
    _libraryWatchDirectories.clear();
    _libraryEdits.clear();
    final scanner = _libraryScanner;
    _libraryScanner = null;
    if (scanner != null) unawaited(scanner.stop());
  }

  String _pathKey(String path) {
    final normalized = p.normalize(path);
    return p.style == p.Style.windows ? normalized.toLowerCase() : normalized;
  }

  void _cacheMarkdown(String path, String content, {DateTime? modifiedAt}) {
    final key = _pathKey(path);
    final cached = _markdownReferences[key];
    if (cached?.source == content && cached?.modifiedAt == modifiedAt) return;
    _markdownReferences[key] = _MarkdownReferences(
      content,
      path,
      modifiedAt,
      targets: cached?.source == content ? cached!.targets : null,
    );
    if (_libraryBusy && !_managedPath(path)) {
      _libraryEdits[key] = _markdownReferences[key]!;
      _libraryExternalVersion++;
    }
  }

  @override
  String resolveNotePath(String path) {
    final exact = _renamedPaths[p.normalize(path)];
    if (exact != null) return exact;
    final parents =
        _renamedPaths.entries
            .where((entry) => p.isWithin(entry.key, path))
            .toList()
          ..sort((a, b) => b.key.length.compareTo(a.key.length));
    return parents.isEmpty
        ? path
        : p.join(
            parents.first.value,
            p.relative(path, from: parents.first.key),
          );
  }

  @override
  Stream<NotePathChange> watchNoteRenames() => _noteRenames.stream;
  VaultState _state = VaultState();
  final Map<String, StreamSubscription<FileSystemEvent>> _watchers = {};
  Timer? _debounce;
  bool _folderWatchPaused = false;

  Future<void> suspendFolderWatching() => _enqueue(() async {
    if (_libraryBusy) _libraryExternalVersion++;
    _folderWatchPaused = true;
    _debounce?.cancel();
    await _cancelWatchers();
  });
  Future<void> resumeFolderWatching() async {
    _folderWatchPaused = false;
    await refresh();
  }

  Future<void> _tail = Future.value();
  bool _active = false;
  bool _disposed = false;
  Future<void>? _disposal;
  int _generation = 0;
  int _vaultSelectionGeneration = 0;
  VaultFolders _folders = const VaultFolders();
  @override
  VaultFolders get folders => _folders;

  String _normalizeFolder(String value) {
    final input = value.trim();
    final context = input.contains('\\') ? p.windows : p.posix;
    final parts = context.split(input);
    if (p.windows.rootPrefix(input).isNotEmpty ||
        p.posix.isAbsolute(input) ||
        parts.contains('..') ||
        parts.any((part) => RegExp(r'[<>:"|?*]').hasMatch(part))) {
      throw ArgumentError(
        'Выберите папку внутри vault, без .. и абсолютного пути.',
      );
    }
    final result = p.posix.normalize(p.posix.joinAll(parts));
    return result == '.' ? '' : result;
  }

  String _folderPath(String root, String relative) =>
      p.joinAll([root, ...p.posix.split(relative)]);

  @override
  Future<void> configureFolders(VaultFolders value, {bool copyBoards = true}) {
    if (_disposed || _disposal != null) {
      return Future.error(StateError('Vault is disposed.'));
    }
    final next = VaultFolders(
      boards: _normalizeFolder(value.boards),
      notes: _normalizeFolder(value.notes),
      exports: _normalizeFolder(value.exports),
      backups: _normalizeFolder(value.backups),
    );
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    return _enqueue(() async {
      if (selection != _vaultSelectionGeneration) {
        throw StateError('Vault изменён.');
      }
      if (copyBoards &&
          _active &&
          root.isNotEmpty &&
          next.boards != _folders.boards) {
        final source = _folderPath(root, _folders.boards);
        final target = _folderPath(root, next.boards);
        final copies = <(String, String, String)>[];
        if (await _files.type(source) == FileSystemEntityType.directory) {
          for (final entity in await _files.list(source)) {
            if (entity.type != FileSystemEntityType.file ||
                p.extension(entity.name) != '.canvas' ||
                !RegExp(
                  r'^[a-zA-Z0-9_-]+$',
                ).hasMatch(p.basenameWithoutExtension(entity.name))) {
              continue;
            }
            final previous = p.join(source, entity.name);
            final destination = p.join(target, entity.name);
            final content = await _readRequired(previous);
            final existing = await _files.read(destination);
            if (existing != null) {
              if (existing != content) {
                throw FileSystemException(
                  'В выбранной папке уже есть другая доска',
                  destination,
                );
              }
            } else {
              copies.add((previous, destination, content));
            }
          }
        }
        for (final copy in copies) {
          await _files.createDirectory(target);
          await _files.writeNew(copy.$2, copy.$3);
        }
        for (final copy in copies) {
          if (await _files.read(copy.$1) != copy.$3) {
            throw FileSystemException(
              'Исходная доска изменилась во время копирования',
              copy.$1,
            );
          }
        }
      }
      final notesChanged = next.notes != _folders.notes;
      if (_libraryBusy && (notesChanged || next.backups != _folders.backups)) {
        _cancelLibraryLoading();
      }
      _folders = next;
      if (notesChanged && _active && root.isNotEmpty) {
        await _scan(root, _generation);
      }
    });
  }

  @override
  Future<List<String>> listFolders() {
    _checkActive();
    final root = state.vaultPath;
    return _enqueue(() async {
      if (root.isEmpty) throw StateError('Сначала выберите vault.');
      final result = <String>[''];
      Future<void> visit(String directory) async {
        for (final entity in await _files.list(directory)) {
          if (entity.type == FileSystemEntityType.directory &&
              !entity.name.startsWith('.')) {
            final path = p.join(directory, entity.name);
            result.add(p.posix.joinAll(p.split(p.relative(path, from: root))));
            await visit(path);
          }
        }
      }

      await visit(root);
      result.sort();
      return result;
    });
  }

  @override
  VaultState get state => _state;

  @override
  Stream<VaultState> watch() => Stream.multi((listener) {
    listener.add(_state);
    final subscription = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
  }, isBroadcast: true);

  void _publish(VaultState state) {
    if (_disposed) return;
    if (_libraryBusy && !state.isLoading) {
      state = VaultState(
        vaultPath: state.vaultPath,
        notes: state.notes,
        directories: state.directories,
        error: state.error,
        isLoading: true,
      );
    }
    _state = state;
    _changes.add(state);
  }

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> openVault(String path, {bool scanLibrary = true}) {
    if (_disposed || _disposal != null) {
      return Future.error(StateError('Vault is disposed.'));
    }
    _active = true;
    _cancelLibraryLoading();
    _vaultSelectionGeneration++;
    final generation = ++_generation;
    _debounce?.cancel();
    return _enqueue(() async {
      await _cancelWatchers();
      if (!_active || generation != _generation) return;
      _markdownReferences.clear();
      _dirtyMarkdownPaths.clear();
      _markdownTreeDirty = false;
      _scanLibrary = scanLibrary;
      _backgroundLibrary = !scanLibrary;
      final vaultPath = path.trim().isEmpty
          ? ''
          : p.normalize(p.absolute(path.trim()));
      _publish(
        VaultState(vaultPath: vaultPath, isLoading: vaultPath.isNotEmpty),
      );
      if (vaultPath.isEmpty) return;
      await _scan(vaultPath, generation);
    });
  }

  @override
  Future<void> refresh() {
    if (!_active || _disposed) return Future.value();
    if (_backgroundLibrary && (_scanLibrary || _libraryBusy)) {
      unawaited(
        _startLibraryLoad(force: true).catchError((Object _) {
          // The category exposes loading errors through VaultState.
        }),
      );
    }
    final generation = _generation;
    final vaultPath = state.vaultPath;
    return _enqueue(() async {
      if (!_active || generation != _generation || vaultPath.isEmpty) return;
      _publish(
        VaultState(
          vaultPath: vaultPath,
          notes: state.notes,
          directories: state.directories,
          isLoading: true,
        ),
      );
      await _scan(vaultPath, generation);
    });
  }

  Future<void> _scan(String vaultPath, int generation) async {
    final eventVersion = _fileEventVersion;
    try {
      if (await _files.type(vaultPath) != FileSystemEntityType.directory) {
        throw FileSystemException('Указанная папка не существует', vaultPath);
      }
      final notes = <VaultNote>[];
      final directories = <String>[];
      Future<void> scan() async {
        if (_scanLibrary) {
          await _scanDirectory(vaultPath, vaultPath, notes, directories);
        } else {
          directories.add(vaultPath);
          final managed = _folderPath(vaultPath, folders.notes);
          if (await _files.type(managed) == FileSystemEntityType.directory) {
            await _scanDirectory(managed, vaultPath, notes, directories);
          }
        }
      }

      await scan();
      final added = await _syncWatchers(directories, vaultPath, generation);
      if (added && _active && generation == _generation) {
        // Capture changes that happened before a newly indexed directory was watched.
        notes.clear();
        directories.clear();
        await scan();
        await _syncWatchers(directories, vaultPath, generation);
      }
      notes.sort((a, b) => a.relativePath.compareTo(b.relativePath));
      await _primeMarkdownReferences(notes, vaultPath, generation);
      if (_active && generation == _generation) {
        // A managed refresh must not remove the last visible external catalog
        // while its replacement is still being built in the background.
        if (_libraryBusy && !_scanLibrary) {
          notes.addAll(
            state.notes.where((note) => !_managedPath(note.absolutePath)),
          );
          notes.sort((a, b) => a.relativePath.compareTo(b.relativePath));
          final known = directories.toSet();
          directories.addAll(
            state.directories.where(
              (path) => !_managedPath(path) && known.add(path),
            ),
          );
        }
        final paths = notes.map((note) => _pathKey(note.absolutePath)).toSet();
        _markdownReferences.removeWhere((path, _) => !paths.contains(path));
        if (eventVersion == _fileEventVersion) {
          _dirtyMarkdownPaths.clear();
          _markdownTreeDirty = false;
        }
        _publish(
          VaultState(
            vaultPath: vaultPath,
            notes: notes,
            directories: directories,
          ),
        );
      }
    } catch (error) {
      if (_active && generation == _generation) {
        _publish(
          VaultState(
            vaultPath: vaultPath,
            notes: state.notes,
            directories: state.directories,
            error: error.toString(),
          ),
        );
      }
    }
  }

  Future<void> _scanDirectory(
    String directory,
    String root,
    List<VaultNote> notes,
    List<String> directories,
  ) async {
    if (!_active || _disposed) return;
    if (_externalSnapshot && _managedPath(directory)) return;
    directories.add(directory);
    for (final entity in await _files.list(directory)) {
      if (!_active || _disposed) return;
      if (entity.name.startsWith('.')) continue;
      final path = p.join(directory, entity.name);
      if (entity.type == FileSystemEntityType.directory) {
        await _scanDirectory(path, root, notes, directories);
      } else if (p.extension(entity.name).toLowerCase() == '.md') {
        try {
          final inNotes = p.isWithin(_folderPath(root, _folders.notes), path);
          final content = inNotes ? await _readRequired(path) : '';
          if (inNotes) {
            _cacheMarkdown(path, content, modifiedAt: entity.modifiedAt);
          } else if (_markdownReferences[_pathKey(path)]?.modifiedAt !=
              entity.modifiedAt) {
            _markdownReferences.remove(_pathKey(path));
          }
          notes.add(
            VaultNote(
              absolutePath: path,
              relativePath: p.relative(path, from: root),
              title: p.basenameWithoutExtension(entity.name),
              modifiedAt: entity.modifiedAt,
              content: content,
            ),
          );
        } on FileSystemException {
          // Files can disappear between the directory listing and stat.
          if (await _files.type(path) == FileSystemEntityType.file) rethrow;
        }
      }
    }
  }

  @override
  Future<void> loadObsidianLibrary() => _startLibraryLoad();

  Future<void> _startLibraryLoad({bool force = false}) {
    _checkActive();
    if (_libraryLoad case final loading?) return loading;
    if ((_scanLibrary && !force) || state.vaultPath.isEmpty) {
      return Future.value();
    }
    _scanLibrary = false;
    _libraryBusy = true;
    final root = state.vaultPath;
    final generation = _generation;
    final request = Object();
    _libraryRequest = request;
    late final Future<void> operation;
    operation = _loadLibrarySnapshot(root, generation, request).whenComplete(
      () {
        if (identical(_libraryLoad, operation)) _libraryLoad = null;
      },
    );
    _libraryLoad = operation;
    return operation;
  }

  Future<void> _loadLibrarySnapshot(
    String root,
    int generation,
    Object request,
  ) async {
    bool current() =>
        _active &&
        !_disposed &&
        generation == _generation &&
        identical(_libraryRequest, request) &&
        root == state.vaultPath;
    final scanner =
        ObsidianVault(
            files: _files,
            watchDirectory: (_) => const Stream.empty(),
          )
          .._folders = folders
          .._externalSnapshot = true;
    _libraryScanner = scanner;
    Future<void> readSnapshot({bool open = false}) async {
      while (current()) {
        if (_folderWatchPaused) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          continue;
        }
        final version = _libraryExternalVersion;
        if (open) {
          await scanner.openVault(root);
          open = false;
        } else {
          await scanner.refresh();
        }
        if (!current() || scanner.state.error == null) return;
        if (version == _libraryExternalVersion && !_folderWatchPaused) {
          throw FileSystemException(scanner.state.error!);
        }
      }
    }

    try {
      await _enqueue(() async {
        if (!current()) return;
        _libraryBusy = true;
        _libraryEdits.clear();
        _publish(
          VaultState(
            vaultPath: root,
            notes: state.notes,
            directories: state.directories,
            isLoading: true,
          ),
        );
      });
      if (!current()) return;
      await readSnapshot(open: true);
      while (current()) {
        if (_folderWatchPaused) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          continue;
        }
        final version = await _enqueue(() async {
          if (!current()) return -1;
          _libraryWatchDirectories
            ..clear()
            ..addAll(scanner.state.directories);
          await _syncWatchers(state.directories, root, generation);
          return _libraryExternalVersion;
        });
        if (!current()) return;
        // Watchers are installed before validation, so changes during this read
        // invalidate the snapshot. All slow reads stay outside the write queue.
        await readSnapshot();
        if (!current()) return;
        final replayed = await _replayLibraryReferences(scanner, current);
        if (!current()) return;
        final committed = await _enqueue(() async {
          if (!current() ||
              _folderWatchPaused ||
              version != _libraryExternalVersion) {
            return false;
          }
          final journalPath = _deferredReferencePath;
          final journal = await _files.read(journalPath);
          final pending = journal == null
              ? <dynamic>[]
              : jsonDecode(journal) as List;
          if (jsonEncode(pending) != jsonEncode(replayed)) {
            return false;
          }
          final managedNotes = state.notes
              .where((note) => _managedPath(note.absolutePath))
              .toList();
          final managedDirectories = state.directories
              .where((path) => _managedPath(path))
              .toList();
          final directories = {
            ...scanner.state.directories,
            ...managedDirectories,
          }.toList()..sort();
          final added = await _syncWatchers(directories, root, generation);
          if (!current() || added || version != _libraryExternalVersion) {
            return false;
          }
          if (journal != null && pending.isNotEmpty) {
            if (!await _files.replace(journalPath, '[]', expected: journal)) {
              throw FileSystemException(
                'Журнал обновления ссылок изменился.',
                journalPath,
              );
            }
            if (!current() || version != _libraryExternalVersion) {
              if (!await _files.replace(journalPath, journal, expected: '[]')) {
                throw FileSystemException(
                  'Не удалось восстановить журнал ссылок.',
                  journalPath,
                );
              }
              return false;
            }
          }
          for (final entry in scanner._markdownReferences.entries) {
            _markdownReferences[entry.key] =
                _libraryEdits[entry.key] ?? entry.value;
          }
          final notes = [...scanner.state.notes, ...managedNotes]
            ..sort((a, b) => a.relativePath.compareTo(b.relativePath));
          _scanLibrary = true;
          _libraryBusy = false;
          _libraryWatchDirectories.clear();
          _libraryEdits.clear();
          _publish(
            VaultState(vaultPath: root, notes: notes, directories: directories),
          );
          return true;
        });
        if (committed || !current()) return;
        await Future<void>.delayed(Duration.zero);
      }
    } catch (error) {
      if (!current()) return;
      await _enqueue(() async {
        if (!current()) return;
        _libraryBusy = false;
        _libraryWatchDirectories.clear();
        _libraryEdits.clear();
        _publish(
          VaultState(
            vaultPath: root,
            notes: state.notes,
            directories: state.directories,
            error: error.toString(),
          ),
        );
      });
      rethrow;
    } finally {
      await scanner.dispose();
      if (identical(_libraryScanner, scanner)) _libraryScanner = null;
    }
  }

  Future<List<dynamic>> _replayLibraryReferences(
    ObsidianVault scanner,
    bool Function() current,
  ) async {
    final journal = await _enqueue(
      () async => current() ? await _files.read(_deferredReferencePath) : null,
    );
    if (journal == null || !current()) return [];
    final records = jsonDecode(journal) as List;
    if (records.isEmpty) return records;
    for (final note in scanner.state.notes) {
      if (!current()) return records;
      final cached = scanner._markdownReferences[_pathKey(note.absolutePath)];
      if (cached == null ||
          !records.any(
            (record) => cached.targets.any(
              (target) =>
                  p.equals(target, record['previous'] as String) ||
                  p.isWithin(record['previous'] as String, target),
            ),
          )) {
        continue;
      }
      await _enqueue(() async {
        if (!current()) return;
        final before = await _files.read(note.absolutePath);
        if (before == null || !current()) return;
        var after = before;
        for (final record in records) {
          final managed = record['managed'] as String;
          if (p.equals(note.absolutePath, managed) ||
              p.isWithin(managed, note.absolutePath)) {
            continue;
          }
          after = rewriteLocalMarkdownLinks(
            after,
            notePath: note.absolutePath,
            previousPath: record['previous'] as String,
            path: record['next'] as String,
          ).text;
        }
        if (after != before &&
            !await _files.replace(note.absolutePath, after, expected: before)) {
          throw FileSystemException(
            'Заметка изменилась во время обновления ссылок.',
            note.absolutePath,
          );
        }
        _cacheMarkdown(note.absolutePath, after);
        scanner._cacheMarkdown(note.absolutePath, after);
      });
      // Permit input and queued file operations between individual replacements.
      await Future<void>.delayed(Duration.zero);
    }
    return records;
  }

  String get _deferredReferencePath => p.join(
    _folderPath(state.vaultPath, folders.backups),
    '.reference-remaps.json',
  );

  Future<void> _deferReferences(String previous, String next) async {
    if (state.vaultPath.isEmpty) return;
    if (await _files.type(state.vaultPath) != FileSystemEntityType.directory) {
      return;
    }
    final file = _deferredReferencePath;
    final raw = await _files.read(file);
    final records = raw == null ? <dynamic>[] : jsonDecode(raw) as List;
    records.add({
      'previous': previous,
      'next': next,
      'managed': _folderPath(state.vaultPath, folders.notes),
    });
    await _files.createDirectory(p.dirname(file));
    if (!await _files.replace(file, jsonEncode(records), expected: raw)) {
      throw FileSystemException(
        'Не удалось сохранить отложенное обновление ссылок.',
        file,
      );
    }
  }

  // Obsidian notes outside Notes deliberately have no preview content in the
  // catalog. Prepare their link index during initial loading, rather than doing
  // a serial cold read of the entire vault inside the first move transaction.
  Future<void> _primeMarkdownReferences(
    List<VaultNote> notes,
    String root,
    int generation,
  ) async {
    final pending = notes
        .where(
          (note) =>
              _isLiveMarkdownPath(note.absolutePath) &&
              !_markdownReferences.containsKey(_pathKey(note.absolutePath)),
        )
        .toList();
    var cursor = 0;
    Future<void> worker() async {
      while (_active && generation == _generation && cursor < pending.length) {
        final note = pending[cursor++];
        try {
          final content = await _files.read(note.absolutePath);
          if (!_active ||
              generation != _generation ||
              state.vaultPath != root) {
            return;
          }
          if (content != null &&
              !_dirtyMarkdownPaths.any(
                (path) => p.equals(path, note.absolutePath),
              )) {
            _cacheMarkdown(
              note.absolutePath,
              content,
              modifiedAt: note.modifiedAt,
            );
          }
        } on FileSystemException {
          // A failed optional warm-up must not hide an otherwise readable vault.
          // A later move still verifies any source that could not be indexed.
        } on FormatException {
          // Non-UTF8 external Markdown remains available as an invalid source.
        }
      }
    }

    await Future.wait([
      for (var index = 0; index < 8 && index < pending.length; index++)
        worker(),
    ]);
  }

  Future<bool> _syncWatchers(
    List<String> directories,
    String root,
    int generation,
  ) async {
    if (!_active || generation != _generation || _folderWatchPaused) {
      return false;
    }
    final paths = {
      ...directories,
      if (_libraryBusy) ..._libraryWatchDirectories,
    };
    for (final old
        in _watchers.keys.where((path) => !paths.contains(path)).toList()) {
      await _watchers.remove(old)!.cancel();
    }
    var added = false;
    for (final directory in paths) {
      if (!_active || generation != _generation) break;
      if (_watchers.containsKey(directory)) continue;
      _watchers[directory] = _watchDirectory(directory).listen(
        (event) {
          final relative = p.relative(event.path, from: root);
          if (p.split(relative).any((part) => part.startsWith('.'))) return;
          if (!_scanLibrary) {
            final managed = _folderPath(root, folders.notes);
            if (!p.equals(managed, event.path) &&
                !p.isWithin(managed, event.path) &&
                !(event.isDirectory && p.isWithin(event.path, managed))) {
              if (_libraryBusy) _libraryExternalVersion++;
              return;
            }
          }
          if (event.isDirectory ||
              p.extension(event.path).toLowerCase() == '.md' ||
              event.type == FileSystemEvent.move) {
            _fileEventVersion++;
            if (event.isDirectory) {
              _markdownTreeDirty = true;
            } else {
              _dirtyMarkdownPaths.add(p.normalize(event.path));
              if (event is FileSystemMoveEvent && event.destination != null) {
                _dirtyMarkdownPaths.add(p.normalize(event.destination!));
              }
            }
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), () {
              if (_active && generation == _generation) {
                unawaited(_refreshFileEvents(root, generation));
              }
            });
          }
        },
        onError: (Object error) {
          if (_active && generation == _generation) {
            _publish(
              VaultState(
                vaultPath: state.vaultPath,
                notes: state.notes,
                directories: state.directories,
                error: error.toString(),
              ),
            );
          }
        },
      );
      added = true;
    }
    return added;
  }

  Future<void> _cancelWatchers() async {
    final watchers = _watchers.values.toList();
    _watchers.clear();
    await Future.wait(watchers.map((watcher) => watcher.cancel()));
  }

  Future<void> _refreshFileEvents(String root, int generation) => _enqueue(
    () async {
      if (!_active || generation != _generation || _folderWatchPaused) return;
      if (_markdownTreeDirty) {
        if (_backgroundLibrary && _scanLibrary) {
          unawaited(
            _startLibraryLoad(force: true).catchError((Object _) {
              // Keep filesystem-triggered catalog rebuilds off the file queue.
            }),
          );
        }
        await _scan(root, generation);
        return;
      }
      final dirty = Set<String>.of(_dirtyMarkdownPaths);
      _dirtyMarkdownPaths.removeAll(dirty);
      if (dirty.isEmpty) return;
      try {
        final notes = {
          for (final note in state.notes) _pathKey(note.absolutePath): note,
        };
        var changed = false;
        for (final path in dirty) {
          final key = _pathKey(path);
          if (p.extension(path).toLowerCase() != '.md' ||
              !p.isWithin(root, path)) {
            continue;
          }
          final content =
              await _files.type(path, followLinks: false) ==
                  FileSystemEntityType.file
              ? await _files.read(path)
              : null;
          final old = notes[key];
          final cached = _markdownReferences[key];
          if (content == null) {
            changed = notes.remove(key) != null || changed;
            _markdownReferences.remove(key);
            continue;
          }
          final inNotes = p.isWithin(_folderPath(root, folders.notes), path);
          final same =
              old != null &&
              (inNotes ? old.content == content : cached?.source == content);
          if (!same) {
            notes[key] = VaultNote(
              absolutePath: old?.absolutePath ?? path,
              relativePath: p.relative(path, from: root),
              title: p.basenameWithoutExtension(path),
              modifiedAt: DateTime.now(),
              content: inNotes ? content : '',
            );
            changed = true;
          }
          _cacheMarkdown(path, content, modifiedAt: notes[key]!.modifiedAt);
        }
        if (changed && _active && generation == _generation) {
          final sorted = notes.values.toList()
            ..sort((a, b) => a.relativePath.compareTo(b.relativePath));
          _publish(
            VaultState(
              vaultPath: root,
              notes: sorted,
              directories: state.directories,
            ),
          );
        }
      } catch (error) {
        _dirtyMarkdownPaths.addAll(dirty);
        if (_active && generation == _generation) {
          _publish(
            VaultState(
              vaultPath: root,
              notes: state.notes,
              directories: state.directories,
              error: error.toString(),
            ),
          );
        }
      }
    },
  );

  void _checkActive() {
    if (!_active || _disposed) throw StateError('Vault plugin is stopped.');
  }

  @override
  Future<CanvasBoardSession> openCanvasBoard(String sphereId) async {
    _checkActive();
    if (state.vaultPath.isEmpty ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(sphereId)) {
      throw ArgumentError('Не выбран vault или неверный ID сферы.');
    }
    return _VaultCanvasBoard(
      this,
      state.vaultPath,
      sphereId,
      _vaultSelectionGeneration,
    );
  }

  Future<List<String>> listCanvasBoardIds() {
    _checkActive();
    return _enqueue(() async {
      final root = state.vaultPath;
      if (root.isEmpty) return const <String>[];
      final directory = _folderPath(root, folders.boards);
      if (await _files.type(directory) != FileSystemEntityType.directory) {
        return const <String>[];
      }
      final validId = RegExp(r'^[a-zA-Z0-9_-]+$');
      return [
        for (final file in await _files.list(directory))
          if (file.type == FileSystemEntityType.file &&
              p.extension(file.name) == '.canvas' &&
              validId.hasMatch(p.basenameWithoutExtension(file.name)))
            p.basenameWithoutExtension(file.name),
      ];
    });
  }

  @override
  String canvasNotePath(String absolutePath) {
    _checkActive();
    final root = state.vaultPath;
    final target = p.normalize(p.absolute(resolveNotePath(absolutePath)));
    if (root.isEmpty || !p.isWithin(root, target)) {
      throw ArgumentError('Canvas notes must be inside the selected vault.');
    }
    return p.split(p.relative(target, from: root)).join('/');
  }

  @override
  Future<String> createCanvas(String sphereId, Map<String, Object?> document) {
    _checkActive();
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    final content = const JsonEncoder.withIndent('  ').convert(document);
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(sphereId)) {
      return Future.error(ArgumentError.value(sphereId, 'sphereId'));
    }
    return _enqueue(() async {
      if (root.isEmpty || selection != _vaultSelectionGeneration) {
        throw StateError('The selected vault has changed or is empty.');
      }
      final directory = _folderPath(root, _folders.exports);
      await _files.createDirectory(directory);
      // Every export is a new snapshot; never overwrite an Obsidian document.
      final id = const Uuid().v4();
      final path = p.join(directory, '$sphereId-$id.canvas');
      await _files.writeNew(path, content);
      return path;
    });
  }

  Future<String> _readRequired(String path) async =>
      await _files.read(path) ??
      (throw FileSystemException('Файл не найден', path));

  Future<bool> withMarkdownSyncFolder(
    Future<void> Function(MarkdownSyncFolder folder) action,
  ) {
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    final relative = folders.notes;
    if (!_active || root.isEmpty || relative.isEmpty) {
      return Future.value(false);
    }
    return _enqueue(() async {
      void check() {
        _checkActive();
        if (selection != _vaultSelectionGeneration ||
            relative != folders.notes) {
          throw StateError('Папка заметок изменилась во время обмена.');
        }
      }

      check();
      if (await _files.type(root) != FileSystemEntityType.directory) {
        return false;
      }
      final folder = MarkdownSyncFolder._(
        _files,
        root,
        p.posix.split(relative),
        check,
      );
      try {
        await action(folder);
        check();
        return true;
      } finally {
        if (folder._changed &&
            _active &&
            selection == _vaultSelectionGeneration) {
          await _scan(root, _generation);
        }
      }
    });
  }

  @override
  Future<String> readContent(String absolutePath) async {
    _checkActive();
    return _enqueue(() => _readRequired(resolveNotePath(absolutePath)));
  }

  @override
  Future<void> writeContent(String absolutePath, String content) async {
    final knownRenames = Map.of(_renamedPaths);
    return _editContent(absolutePath, (_) {
      var sourcePath = absolutePath;
      var updated = content;
      // A save accepted during a rename waits in this same queue. Its snapshot
      // still uses the paths from before that rename completed.
      for (final entry in _renamedPaths.entries) {
        if (knownRenames[entry.key] == entry.value) continue;
        updated = rewriteLocalMarkdownLinks(
          updated,
          notePath: sourcePath,
          previousPath: entry.key,
          path: entry.value,
        ).text;
        sourcePath = remapLocalPath(sourcePath, entry.key, entry.value);
      }
      return updated;
    });
  }

  Future<void> setNoteProject(String path, String projectId, bool attached) =>
      _editContent(path, (source) {
        final properties = NoteProperties.parse(source);
        final projects = properties.projects.toSet();
        if (attached) {
          projects.add(projectId);
        } else {
          projects.remove(projectId);
        }
        return properties.withProjects(projects);
      });

  Future<void> _editContent(
    String absolutePath,
    String Function(String) edit,
  ) async {
    _checkActive();
    return _enqueue(() async {
      final path = resolveNotePath(absolutePath);
      final expected = await _readRequired(path);
      final content = edit(expected);
      if (!await _files.replace(path, content, expected: expected)) {
        throw FileSystemException(
          'Заметка изменилась во время сохранения',
          path,
        );
      }
      final modifiedAt = DateTime.now();
      _cacheMarkdown(path, content, modifiedAt: modifiedAt);
      _publish(
        VaultState(
          vaultPath: state.vaultPath,
          directories: state.directories,
          notes: [
            for (final note in state.notes)
              if (p.equals(note.absolutePath, p.absolute(path)))
                VaultNote(
                  absolutePath: note.absolutePath,
                  relativePath: note.relativePath,
                  title: note.title,
                  modifiedAt: modifiedAt,
                  content: content,
                )
              else
                note,
          ],
        ),
      );
    });
  }

  @override
  Future<void> deleteMarkdownNote(String path) {
    _checkActive();
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    final notesFolder = _folderPath(root, _folders.notes);
    return _enqueue(() async {
      void checkSelection() {
        if (root.isEmpty ||
            selection != _vaultSelectionGeneration ||
            !p.equals(notesFolder, _folderPath(root, _folders.notes))) {
          throw StateError('Папка заметок изменена. Обновите библиотеку.');
        }
      }

      checkSelection();
      final target = p.normalize(p.absolute(resolveNotePath(path)));
      if (!p.isWithin(notesFolder, target) ||
          p.extension(target).toLowerCase() != '.md' ||
          await _files.type(target, followLinks: false) !=
              FileSystemEntityType.file) {
        throw ArgumentError('Удалять можно только .md файлы из папки Notes.');
      }
      final resolvedFolder = await _files.canonicalPath(notesFolder);
      final resolvedFile = await _files.canonicalPath(target);
      if (!p.isWithin(resolvedFolder, resolvedFile)) {
        throw ArgumentError('Файл находится за пределами папки Notes.');
      }
      checkSelection();
      await _files.delete(target);
      _markdownReferences.remove(_pathKey(target));
      _publish(
        VaultState(
          vaultPath: state.vaultPath,
          directories: state.directories,
          notes: [
            for (final note in state.notes)
              if (!p.equals(note.absolutePath, target)) note,
          ],
        ),
      );
    });
  }

  @override
  Future<bool> noteTitleExists(String title) async {
    _checkActive();
    final root = state.vaultPath;
    if (root.isEmpty) throw StateError('Vault не выбран.');
    final directory = _folderPath(root, _folders.notes);
    return _markdownPathExists(
      p.join(directory, _markdownNoteName(title).fileName),
    );
  }

  ({String title, String fileName}) _markdownNoteName(String title) {
    final sanitized = title.trim().replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      throw ArgumentError('Укажите имя заметки.');
    }
    final stem = p.extension(sanitized).toLowerCase() == '.md'
        ? p.basenameWithoutExtension(sanitized)
        : sanitized;
    return (title: sanitized, fileName: '$stem.md');
  }

  Future<bool> _markdownPathExists(String path) async =>
      await _files.type(path, followLinks: false) !=
      FileSystemEntityType.notFound;

  Future<void> _writeNewMarkdown(
    String path,
    String content, {
    Exception Function(FileSystemException)? onNameConflict,
  }) async {
    try {
      await _files.writeNew(path, content);
    } on FileSystemException catch (error) {
      if (error is PathExistsException || await _markdownPathExists(path)) {
        throw onNameConflict?.call(error) ?? const MarkdownNoteNameConflict();
      }
      rethrow;
    }
  }

  @override
  Future<VaultNote> createNote(String title, String content) =>
      _createNote(title, content);

  @override
  Future<VaultNote> createNoteInFolder(
    String directory,
    String title,
    String content,
  ) => _createNote(title, content, directory: directory);

  Future<VaultNote> _createNote(
    String title,
    String content, {
    String? directory,
  }) async {
    _checkActive();
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    return _enqueue(() async {
      if (root.isEmpty || selection != _vaultSelectionGeneration) {
        throw StateError('Vault изменён или не выбран.');
      }
      final name = _markdownNoteName(title);
      final selected = await _notesDirectory(directory);
      final path = p.join(selected, name.fileName);
      await _writeNewMarkdown(path, content);
      final note = VaultNote(
        absolutePath: path,
        relativePath: p.relative(path, from: state.vaultPath),
        title: name.title,
        modifiedAt: DateTime.now(),
        content: content,
      );
      _cacheMarkdown(path, content, modifiedAt: note.modifiedAt);
      _publish(
        VaultState(
          vaultPath: state.vaultPath,
          notes: [...state.notes, note],
          directories: state.directories,
        ),
      );
      return note;
    });
  }

  Future<String> _notesDirectory(String? path) async {
    final root = state.vaultPath;
    if (root.isEmpty) throw StateError('Папка Notes не выбрана.');
    final notes = p.normalize(_folderPath(root, folders.notes));
    final selected = p.normalize(path ?? notes);
    if (!p.isAbsolute(selected) ||
        !(p.equals(notes, selected) || p.isWithin(notes, selected))) {
      throw ArgumentError('Выберите папку внутри Notes.');
    }
    await _files.createDirectory(notes);
    if (await _files.type(selected, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw ArgumentError('Выбранная папка больше недоступна.');
    }
    final canonicalNotes = await _files.canonicalPath(notes);
    final canonicalSelected = await _files.canonicalPath(selected);
    final canonicalRoot = await _files.canonicalPath(root);
    if (!(p.equals(canonicalRoot, canonicalNotes) ||
            p.isWithin(canonicalRoot, canonicalNotes)) ||
        !(p.equals(canonicalNotes, canonicalSelected) ||
            p.isWithin(canonicalNotes, canonicalSelected))) {
      throw ArgumentError('Папка находится за пределами Notes.');
    }
    return selected;
  }

  @override
  Future<String> createNotesFolder(String parentPath, String name) {
    _checkActive();
    final selection = _vaultSelectionGeneration;
    final notesRoot = _folders.notes;
    final title = name.trim();
    if (title.isEmpty ||
        title.startsWith('.') ||
        title.endsWith('.') ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(title)) {
      return Future.error(
        ArgumentError('Укажите допустимое имя папки без пути.'),
      );
    }
    return _enqueue(() async {
      if (selection != _vaultSelectionGeneration ||
          notesRoot != _folders.notes) {
        throw StateError('Папка Notes изменилась.');
      }
      final parent = await _notesDirectory(parentPath);
      final path = p.join(parent, title);
      if (await _files.type(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const MarkdownNoteNameConflict();
      }
      await _files.createDirectory(path);
      await _scan(state.vaultPath, _generation);
      return path;
    });
  }

  @override
  Future<bool> noteTitleExistsInFolder(String directory, String title) {
    _checkActive();
    final selection = _vaultSelectionGeneration;
    return _enqueue(() async {
      if (selection != _vaultSelectionGeneration) {
        throw StateError('Хранилище изменено.');
      }
      final selected = await _notesDirectory(directory);
      return _markdownPathExists(
        p.join(selected, _markdownNoteName(title).fileName),
      );
    });
  }

  String _rewriteNotePaths(
    String content,
    String root,
    String Function(String) resolve,
  ) {
    final data = jsonDecode(content) as Map<String, dynamic>;
    var changed = false;
    for (final node in data['nodes'] as List? ?? []) {
      for (final key in ['file', 'background']) {
        final value = node[key];
        if (value is! String || value.isEmpty) continue;
        final absolute = p.isAbsolute(value)
            ? p.normalize(value)
            : p.normalize(p.joinAll([root, ...p.posix.split(value)]));
        final next = resolve(absolute);
        if (p.equals(absolute, next)) continue;
        node[key] = p.isWithin(root, next)
            ? p.split(p.relative(next, from: root)).join('/')
            : next;
        changed = true;
      }
      final pulse = node['pulse'];
      if (pulse is Map && pulse['externalPath'] is String) {
        final path = pulse['externalPath'] as String;
        final next = resolve(path);
        if (!p.equals(path, next)) {
          pulse['externalPath'] = next;
          changed = true;
        }
      }
    }
    return changed ? const JsonEncoder.withIndent('  ').convert(data) : content;
  }

  String _rebaseRenamedNotes(String content, String root) =>
      _renamedPaths.isEmpty
      ? content
      : _rewriteNotePaths(content, root, resolveNotePath);

  Future<void> _remapBoardReferences(String previous, String next) async {
    final root = state.vaultPath;
    final selection = _vaultSelectionGeneration;
    if (root.isEmpty) return;
    final directory = _folderPath(root, folders.boards);
    if (await _files.type(directory) != FileSystemEntityType.directory) return;
    for (final file in await _files.list(directory)) {
      if (file.type != FileSystemEntityType.file ||
          p.extension(file.name) != '.canvas' ||
          !RegExp(
            r'^[a-zA-Z0-9_-]+$',
          ).hasMatch(p.basenameWithoutExtension(file.name))) {
        continue;
      }
      final raw = await _readRequired(p.join(directory, file.name));
      final updated = _rewriteNotePaths(
        raw,
        root,
        (path) => p.equals(path, previous)
            ? next
            : p.isWithin(previous, path)
            ? p.join(next, p.relative(path, from: previous))
            : path,
      );
      if (updated == raw) continue;
      final board = _VaultCanvasBoard(
        this,
        root,
        p.basenameWithoutExtension(file.name),
        selection,
      );
      await board._write(updated, expected: raw);
    }
  }

  bool _isLiveMarkdownPath(String path) {
    final root = state.vaultPath;
    final backups = _folderPath(root, folders.backups);
    return p.isWithin(root, path) &&
        p.extension(path).toLowerCase() == '.md' &&
        !p.equals(path, backups) &&
        !p.isWithin(backups, path) &&
        !p
            .split(p.relative(path, from: root))
            .any((part) => part.startsWith('.'));
  }

  // The catalog already knows the file tree. Only moved notes, referrers and
  // externally changed files need I/O; map catalog paths when a folder has moved
  // physically before its filesystem notifications arrive.
  Future<List<({String path, String before, String after})>>
  _remapMarkdownReferences(
    String previous,
    String next, {
    String? skip,
    Set<String>? processedMarkdownPaths,
  }) async {
    final processed = processedMarkdownPaths ?? <String>{};
    final edits = <({String path, String before, String after})>[];
    if (state.vaultPath.isEmpty) return edits;
    if (_markdownTreeDirty) {
      _debounce?.cancel();
      await _scan(state.vaultPath, _generation);
      if (state.error != null) throw FileSystemException(state.error!);
    }
    final dirtyPaths = Set<String>.of(_dirtyMarkdownPaths);
    final dirty = dirtyPaths.map(_pathKey).toSet();
    final modifiedAt = {
      for (final note in state.notes)
        _pathKey(remapLocalPath(note.absolutePath, previous, next)):
            note.modifiedAt,
    };
    final paths = <String>{
      for (final note in state.notes)
        remapLocalPath(note.absolutePath, previous, next),
      for (final path in dirtyPaths) remapLocalPath(path, previous, next),
      if (_isLiveMarkdownPath(next)) next,
    };
    for (final current in paths) {
      if (!_isLiveMarkdownPath(current)) continue;
      final key = _pathKey(current);
      if (!processed.add(key) || (skip != null && p.equals(current, skip))) {
        continue;
      }
      final original = remapLocalPath(current, next, previous);
      final moved = !p.equals(original, current);
      if (_libraryBusy && !moved && !_managedPath(current)) continue;
      var cached = _markdownReferences[key];
      String? fresh;
      if (cached == null ||
          dirty.contains(key) ||
          dirty.contains(_pathKey(original))) {
        fresh = await _files.read(current);
        if (fresh == null) {
          _markdownReferences.remove(key);
          if (moved) {
            throw FileSystemException(
              'Перемещённая заметка недоступна.',
              current,
            );
          }
          continue;
        }
        _cacheMarkdown(current, fresh, modifiedAt: modifiedAt[key]);
        cached = _markdownReferences[key]!;
      }
      if (!moved &&
          !cached.targets.any(
            (target) =>
                p.equals(target, previous) || p.isWithin(previous, target),
          )) {
        continue;
      }
      // Re-read candidates before rewriting so an external edit is preserved.
      final before = fresh ?? await _readRequired(current);
      final after = rewriteLocalMarkdownLinks(
        before,
        notePath: original,
        previousPath: previous,
        path: next,
      ).text;
      _cacheMarkdown(current, before);
      if (before != after) {
        edits.add((path: current, before: before, after: after));
      }
    }
    final applied = <({String path, String before, String after})>[];
    try {
      for (final edit in edits) {
        if (!await _files.replace(
          edit.path,
          edit.after,
          expected: edit.before,
        )) {
          _dirtyMarkdownPaths.add(edit.path);
          throw FileSystemException(
            'Заметка изменилась во время обновления ссылок.',
            edit.path,
          );
        }
        applied.add(edit);
        _cacheMarkdown(edit.path, edit.after);
      }
    } catch (_) {
      await _rollbackMarkdownReferences(applied);
      rethrow;
    }
    return edits;
  }

  Future<void> _rollbackMarkdownReferences(
    List<({String path, String before, String after})> edits,
  ) async {
    for (final edit in edits.reversed) {
      // Never replace an external edit that arrived while rolling back.
      if (!await _files.replace(edit.path, edit.before, expected: edit.after)) {
        throw FileSystemException(
          'Не удалось восстановить ссылки после внешнего изменения.',
          edit.path,
        );
      }
      _cacheMarkdown(edit.path, edit.before);
    }
  }

  void _registerRenamedPath(
    String previous,
    String next, {
    Map<String, String> contents = const {},
  }) {
    for (final entry in Map.of(_markdownReferences).entries) {
      final mapped = remapLocalPath(entry.key, previous, next);
      if (p.equals(entry.key, mapped)) continue;
      _markdownReferences.remove(entry.key);
      if (!_markdownReferences.containsKey(_pathKey(mapped))) {
        _cacheMarkdown(
          mapped,
          rewriteLocalMarkdownLinks(
            entry.value.source,
            notePath: entry.key,
            previousPath: previous,
            path: next,
          ).text,
        );
      }
    }
    for (final entry in contents.entries) {
      _cacheMarkdown(entry.key, entry.value);
    }
    final redirects = <String, String>{
      for (final entry in _renamedPaths.entries)
        entry.key: p.equals(entry.value, previous)
            ? next
            : p.isWithin(previous, entry.value)
            ? p.join(next, p.relative(entry.value, from: previous))
            : entry.value,
      p.normalize(previous): next,
    }..removeWhere((key, value) => p.equals(key, value));
    _renamedPaths
      ..clear()
      ..addAll(redirects);
    _publish(
      VaultState(
        vaultPath: state.vaultPath,
        directories: state.directories,
        notes: {
          for (final note in state.notes)
            _pathKey(resolveNotePath(note.absolutePath)):
                (p.equals(note.absolutePath, previous) ||
                    p.isWithin(previous, note.absolutePath) ||
                    contents.containsKey(note.absolutePath))
                ? VaultNote(
                    absolutePath: resolveNotePath(note.absolutePath),
                    relativePath: p.relative(
                      resolveNotePath(note.absolutePath),
                      from: state.vaultPath,
                    ),
                    title: p.basenameWithoutExtension(
                      resolveNotePath(note.absolutePath),
                    ),
                    modifiedAt: note.modifiedAt,
                    content:
                        contents[remapLocalPath(
                          note.absolutePath,
                          previous,
                          next,
                        )] ??
                        note.content,
                  )
                : note,
        }.values.toList(),
        isLoading: state.isLoading,
        error: state.error,
      ),
    );
    _noteRenames.add(NotePathChange(previous, next));
  }

  Future<void> remapNoteReferences(
    String previous,
    String next, {
    Set<String>? processedMarkdownPaths,
    bool remapMarkdown = true,
  }) {
    _checkActive();
    return _enqueue(() async {
      final edits = remapMarkdown
          ? await _remapMarkdownReferences(
              previous,
              next,
              processedMarkdownPaths: processedMarkdownPaths,
            )
          : <({String path, String before, String after})>[];
      try {
        await _remapBoardReferences(previous, next);
        if (!_scanLibrary) await _deferReferences(previous, next);
      } catch (_) {
        await _rollbackMarkdownReferences(edits);
        rethrow;
      }
      _registerRenamedPath(
        previous,
        next,
        contents: {for (final edit in edits) edit.path: edit.after},
      );
    });
  }

  @override
  Future<String> renameMarkdownNote(
    String path,
    String title, {
    Future<void> Function(String previous, String next)? updateReferences,
    Set<String>? processedMarkdownPaths,
  }) {
    _checkActive();
    final name = title.trim();
    final stem = p.extension(name).toLowerCase() == '.md'
        ? p.basenameWithoutExtension(name)
        : name;
    if (stem.isEmpty ||
        name.toLowerCase() == '.md' ||
        stem == '.' ||
        stem == '..' ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name) ||
        stem.endsWith('.') ||
        stem.endsWith(' ')) {
      return Future.error(
        MarkdownNoteRenameValidation(MarkdownNoteRenameProblem.invalidName),
      );
    }
    return _changeNotePath(
      path,
      (previous) async => p.join(p.dirname(previous), '$stem.md'),
      updateReferences: updateReferences,
      processedMarkdownPaths: processedMarkdownPaths,
    );
  }

  @override
  Future<String> moveMarkdownNote(
    String path,
    String directory, {
    Future<void> Function(String previous, String next)? updateReferences,
    Set<String>? processedMarkdownPaths,
  }) {
    _checkActive();
    return _changeNotePath(
      path,
      (previous) async {
        final selected = await _notesDirectory(directory);
        return p.join(selected, p.basename(previous));
      },
      notesOnly: true,
      updateReferences: updateReferences,
      processedMarkdownPaths: processedMarkdownPaths,
    );
  }

  Future<String> _changeNotePath(
    String path,
    Future<String> Function(String) destination, {
    bool notesOnly = false,
    Future<void> Function(String previous, String next)? updateReferences,
    Set<String>? processedMarkdownPaths,
  }) {
    final selection = _vaultSelectionGeneration;
    final notesFolder = _folders.notes;
    return _enqueue(() async {
      if (selection != _vaultSelectionGeneration) {
        throw StateError('Хранилище изменено.');
      }
      final previous = p.normalize(p.absolute(resolveNotePath(path)));
      if (notesOnly) {
        if (notesFolder != _folders.notes) {
          throw StateError('Папка Notes изменилась.');
        }
        await _notesDirectory(p.dirname(previous));
        final root = await _notesDirectory(null);
        if (await _files.type(previous, followLinks: false) !=
                FileSystemEntityType.file ||
            !p.isWithin(
              await _files.canonicalPath(root),
              await _files.canonicalPath(previous),
            )) {
          throw ArgumentError('Перемещать можно только файлы из Notes.');
        }
      }
      if (p.extension(previous).toLowerCase() != '.md') {
        throw MarkdownNoteRenameValidation(
          MarkdownNoteRenameProblem.unsupportedFile,
        );
      }
      final next = await destination(previous);
      if (p.equals(previous, next)) return previous;
      final content = await _readRequired(previous);
      await _writeNewMarkdown(
        next,
        content,
        onNameConflict: _MarkdownNoteRenameConflict.new,
      );
      var edits = <({String path, String before, String after})>[];
      try {
        edits = await _remapMarkdownReferences(
          previous,
          next,
          skip: previous,
          processedMarkdownPaths: processedMarkdownPaths,
        );
        await _remapBoardReferences(previous, next);
        await updateReferences?.call(previous, next);
        if (selection != _vaultSelectionGeneration) {
          throw StateError('Хранилище изменено.');
        }
        if (await _files.read(previous) != content) {
          throw StateError(
            'Исходная заметка изменилась во время переименования.',
          );
        }
        if (!_scanLibrary) await _deferReferences(previous, next);
        await _files.delete(previous);
        _registerRenamedPath(
          previous,
          next,
          contents: {for (final edit in edits) edit.path: edit.after},
        );
      } catch (error) {
        await _rollbackMarkdownReferences(edits);
        throw FileSystemException(
          'Переименование не завершено. Исходник сохранён, новая копия: $next. $error',
          previous,
        );
      }
      return next;
    });
  }

  @override
  Future<String> saveMarkdownCopy(String directory, String title, String text) {
    _checkActive();
    if (!p.isAbsolute(directory)) {
      throw ArgumentError('Выберите абсолютный путь папки.');
    }
    final name = title.trim().replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    final stem = p.extension(name).toLowerCase() == '.md'
        ? p.basenameWithoutExtension(name)
        : name;
    if (stem.isEmpty || stem == '.' || stem == '..') {
      throw ArgumentError('Укажите имя заметки.');
    }
    return _enqueue(() async {
      final folder = p.normalize(directory);
      if (await _files.type(folder) != FileSystemEntityType.directory) {
        throw FileSystemException('Папка не найдена', folder);
      }
      final path = p.join(folder, '$stem.md');
      await _writeNewMarkdown(path, text);
      return path;
    });
  }

  Future<void> flush() => _tail;

  Future<void> stop() async {
    _active = false;
    _cancelLibraryLoading();
    _generation++;
    _debounce?.cancel();
    _debounce = null;
    await _cancelWatchers();
    await _tail;
  }

  Future<void> dispose() => _disposal ??= _dispose();

  Future<void> _dispose() async {
    await stop();
    _disposed = true;
    await _changes.close();
    await _noteRenames.close();
  }
}

class _MarkdownNoteRenameConflict extends FileSystemException
    implements MarkdownNoteNameConflict {
  _MarkdownNoteRenameConflict(FileSystemException error)
    : super(error.message, error.path, error.osError);
}

class MarkdownSyncFolder {
  MarkdownSyncFolder._(this._files, this._root, this._parts, this._check);

  final VaultFiles _files;
  final String _root;
  final List<String> _parts;
  final void Function() _check;
  bool _changed = false;

  String get scope => p.canonicalize(p.joinAll([_root, ..._parts]));

  Future<bool> _directories(
    List<String> segments, {
    required bool create,
  }) async {
    var directory = _root;
    for (final segment in segments) {
      _check();
      directory = p.join(directory, segment);
      final type = await _files.type(directory, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        if (!create) return false;
        await _files.createDirectory(directory);
      } else if (type != FileSystemEntityType.directory) {
        throw FileSystemException('Путь заметки занят', directory);
      }
    }
    return true;
  }

  Future<({bool exists, Map<String, String> files})> read() async {
    final files = <String, String>{};
    final exists = await _directories(_parts, create: false);
    Future<void> visit(String directory, List<String> parents) async {
      for (final entry in await _files.list(directory)) {
        _check();
        if (entry.name.startsWith('.') ||
            p.posix.basename(entry.name) != entry.name ||
            p.windows.basename(entry.name) != entry.name) {
          continue;
        }
        final path = p.join(directory, entry.name);
        final segments = [...parents, entry.name];
        final type = await _files.type(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await visit(path, segments);
        } else if (type == FileSystemEntityType.file &&
            p.extension(path).toLowerCase() == '.md') {
          final text = await _files.read(path);
          if (text != null) files[p.posix.joinAll(segments)] = text;
        }
      }
    }

    if (exists) await visit(p.joinAll([_root, ..._parts]), const []);
    _check();
    return (exists: exists, files: files);
  }

  Future<void> write(
    String relative,
    String? content, {
    required String? expected,
  }) async {
    final segments = p.posix.split(relative);
    if (p.posix.isAbsolute(relative) ||
        p.posix.normalize(relative) != relative ||
        segments.any(
          (segment) =>
              segment.startsWith('.') ||
              p.windows.basename(segment) != segment ||
              segment.contains(':'),
        ) ||
        p.posix.extension(relative).toLowerCase() != '.md') {
      throw const FormatException('Invalid Markdown path.');
    }
    final parents = [..._parts, ...segments.take(segments.length - 1)];
    final available = await _directories(parents, create: content != null);
    final path = p.joinAll([_root, ...parents, segments.last]);
    _check();
    final type = available
        ? await _files.type(path, followLinks: false)
        : FileSystemEntityType.notFound;
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw FileSystemException('Путь заметки занят', path);
    }
    final actual = type == FileSystemEntityType.file
        ? await _files.read(path)
        : null;
    if (actual == content) return;
    _check();
    if (actual != expected) {
      throw FileSystemException('Заметка изменилась во время обмена', path);
    }
    if (content == null) {
      await _files.delete(path);
    } else if (actual == null) {
      await _files.writeNew(path, content);
    } else if (!await _files.replace(path, content, expected: expected)) {
      throw FileSystemException('Заметка изменилась во время обмена', path);
    }
    _changed = true;
  }
}

class _VaultCanvasBoard implements CanvasBoardSession {
  _VaultCanvasBoard(this.vault, this.root, this.sphereId, this.selection);
  final ObsidianVault vault;
  final String root;
  final int selection;
  @override
  String get path =>
      p.join(vault._folderPath(root, vault.folders.boards), '$sphereId.canvas');
  final String sphereId;
  String get _deletedPath => '$path.deleted';

  Future<String> _backupPath(String kind) async {
    final directory = vault._folderPath(root, vault.folders.backups);
    await vault._files.createDirectory(directory);
    return p.join(directory, '$sphereId.$kind-${const Uuid().v4()}.canvas');
  }

  void _checkSelection() {
    if (selection != vault._vaultSelectionGeneration) {
      throw StateError('Vault изменён. Откройте граф заново.');
    }
  }

  @override
  String notePath(String absolutePath) {
    _checkSelection();
    absolutePath = vault.resolveNotePath(absolutePath);
    if (!p.isWithin(root, p.normalize(p.absolute(absolutePath)))) {
      throw ArgumentError('Заметка вне выбранного vault.');
    }
    return p.split(p.relative(absolutePath, from: root)).join('/');
  }

  @override
  String resolveNote(String relativePath) {
    _checkSelection();
    final parts = relativePath.replaceAll('\\', '/').split('/');
    if (p.isAbsolute(relativePath) || parts.contains('..')) {
      throw ArgumentError('Неверный путь заметки Canvas.');
    }
    final result = p.normalize(p.joinAll([root, ...parts]));
    if (!p.isWithin(root, result)) throw ArgumentError('Заметка вне vault.');
    return vault.resolveNotePath(result);
  }

  Future<String?> _read() => vault._files.read(path);

  @override
  Future<String?> read() {
    vault._checkActive();
    return vault._enqueue(() {
      _checkSelection();
      return _read();
    });
  }

  @override
  Future<bool> isDeleted() {
    vault._checkActive();
    return vault._enqueue(() async {
      _checkSelection();
      final files = vault._files;
      return await files.type(_deletedPath, followLinks: false) ==
              FileSystemEntityType.file &&
          await files.type(path, followLinks: false) ==
              FileSystemEntityType.notFound;
    });
  }

  @override
  Future<void> delete({required String? expected}) {
    vault._checkActive();
    final originalPath = path;
    return vault._enqueue(() async {
      _checkSelection();
      if (!p.equals(originalPath, path)) {
        throw StateError('Папка канвасов изменена. Обновите список.');
      }
      final files = vault._files;
      final type = await files.type(path, followLinks: false);
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.notFound) {
        throw FileSystemException('Путь канваса занят', path);
      }
      final previous = type == FileSystemEntityType.file ? await _read() : null;
      void changed() =>
          throw FileSystemException('Канвас изменился во время удаления', path);
      if (previous != expected) changed();

      final boards = p.dirname(path);
      await files.createDirectory(boards);
      final resolvedRoot = await files.canonicalPath(root);
      final resolvedBoards = await files.canonicalPath(boards);
      if (!p.equals(resolvedRoot, resolvedBoards) &&
          !p.isWithin(resolvedRoot, resolvedBoards)) {
        throw FileSystemException(
          'Папка канвасов находится за пределами хранилища',
          boards,
        );
      }
      final markerType = await files.type(_deletedPath, followLinks: false);
      if (markerType != FileSystemEntityType.file &&
          markerType != FileSystemEntityType.notFound) {
        throw FileSystemException('Путь отметки удаления занят', _deletedPath);
      }
      if (previous != null) {
        final backup = await _backupPath('deleted');
        await files.writeNew(backup, previous);
      }
      if (markerType == FileSystemEntityType.notFound) {
        await files.writeNew(_deletedPath, '');
      }
      if (previous != null) {
        if (await files.type(path, followLinks: false) !=
                FileSystemEntityType.file ||
            await _read() != previous) {
          changed();
        }
        await files.delete(path);
      }
    });
  }

  @override
  Future<void> write(
    String content, {
    required String? expected,
    bool backupPrevious = false,
  }) {
    vault._checkActive();
    return vault._enqueue(() async {
      _checkSelection();
      return _write(
        vault._rebaseRenamedNotes(content, root),
        expected: expected == null
            ? null
            : vault._rebaseRenamedNotes(expected, root),
        backupPrevious: backupPrevious,
      );
    });
  }

  Future<void> _write(
    String content, {
    required String? expected,
    bool backupPrevious = false,
  }) async {
    _checkSelection();
    final files = vault._files;
    if (await _read() == content && content == expected) return;
    await files.createDirectory(p.dirname(path));
    if (expected == null && await _read() == null) {
      // Keep the initial migrated layout independently of future cache writes.
      await files.writeNew(await _backupPath('migration'), content);
    } else if (backupPrevious && expected != null) {
      await files.writeNew(await _backupPath('sync'), expected);
    }
    if (!await files.replace(path, content, expected: expected)) {
      final recovery = await _backupPath('conflict');
      await files.writeNew(recovery, content);
      throw CanvasBoardConflict(recovery);
    }
    if (expected == null &&
        await files.type(_deletedPath, followLinks: false) ==
            FileSystemEntityType.file) {
      await files.delete(_deletedPath);
    }
  }
}
