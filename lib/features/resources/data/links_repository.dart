import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show listEquals;

import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'links_sync_folder.dart';

class LinksRepository implements LinksLibraryApi {
  LinksRepository({
    required this.files,
    required this.rootPath,
    required Stream<Object?> rootChanges,
  }) {
    _rootChanges = rootChanges.listen((_) => _schedule());
    _schedule();
  }
  final VaultFiles files;
  final String Function() rootPath;
  final _changes = StreamController<LinksState>.broadcast();
  final _watchers = <String, StreamSubscription<FileSystemEvent>>{};
  late final StreamSubscription<Object?> _rootChanges;
  final _cache = <String, LinkNote>{};
  LinksState _state = LinksState();
  Future<void> _tail = Future.value();
  Timer? _debounce;
  Timer? _poller;
  bool _accepting = true;
  bool _closed = false;
  bool _folderWatchPaused = false;

  Future<void> suspendFolderWatching() => _enqueue(() async {
    _folderWatchPaused = true;
    _debounce?.cancel();
    for (final subscription in _watchers.values) {
      await subscription.cancel();
    }
    _watchers.clear();
  });
  Future<void> resumeFolderWatching() => _enqueue(() async {
    _folderWatchPaused = false;
    await _scan();
  });

  @override
  LinksState get linksState => _state;
  @override
  Stream<LinksState> watchLinks() => Stream.multi((listener) {
    listener.add(_state);
    final sub = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = sub.cancel;
  }, isBroadcast: true);

  void _schedule() {
    if (!_accepting || _folderWatchPaused) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      unawaited(
        refreshLinks().catchError((Object error) {
          if (!_closed) {
            _publish(
              LinksState(
                rootPath: rootPath(),
                links: _state.links,
                directories: _state.directories,
                error: '$error',
              ),
            );
          }
        }),
      );
    });
  }

  void _publish(LinksState value) {
    if (_closed) return;
    if (_state.rootPath == value.rootPath &&
        _state.error == value.error &&
        _state.loading == value.loading &&
        listEquals(_state.links, value.links) &&
        listEquals(_state.directories, value.directories)) {
      return;
    }
    _state = value;
    _changes.add(value);
  }

  Future<T> _enqueue<T>(Future<T> Function() work) {
    if (!_accepting) {
      return Future.error(StateError('Links storage is closed.'));
    }
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> flush() async => _tail;

  Future<bool> withSyncFolder({
    required String vaultRoot,
    required String backups,
    required Future<void> Function(LinksSyncFolder) action,
  }) {
    final root = rootPath();
    if (root.isEmpty) return Future.value(false);
    return _enqueue(() async {
      void check() {
        if (_closed || !p.equals(root, rootPath())) {
          throw StateError('Links folder changed during sync.');
        }
      }

      check();
      if (await files.type(vaultRoot) != FileSystemEntityType.directory) {
        return false;
      }
      final folder = LinksSyncFolder(
        files: files,
        vaultRoot: vaultRoot,
        root: root,
        backups: backups,
        check: check,
      );
      try {
        await action(folder);
        check();
        return true;
      } finally {
        if (folder.changed) await _scan();
      }
    });
  }

  @override
  Future<void> refreshLinks() => _enqueue(_scan);
  Future<void> _scan() async {
    final root = rootPath();
    if (root.isEmpty) {
      await _watchDirectories(const []);
      _cache.clear();
      _publish(LinksState());
      return;
    }
    if (!p.equals(root, _state.rootPath)) {
      _cache.clear();
      _publish(LinksState(rootPath: root, loading: true));
    }
    await files.createDirectory(root);
    final canonicalRoot = await files.canonicalPath(root);
    if (!p.isWithin(
      await files.canonicalPath(p.dirname(root)),
      canonicalRoot,
    )) {
      throw StateError('Links must remain inside Pulse.');
    }
    final links = <LinkNote>[];
    final directories = <String>[root];
    Future<void> visit(String directory) async {
      for (final entry in await files.list(directory)) {
        if (entry.name.startsWith('.')) continue;
        final path = p.join(directory, entry.name);
        final canonical = await files.canonicalPath(path);
        if (!p.isWithin(canonicalRoot, canonical)) continue;
        if (entry.type == FileSystemEntityType.directory) {
          directories.add(path);
          await visit(path);
        } else if (p.extension(entry.name).toLowerCase() == '.link') {
          String? source;
          String? readError;
          try {
            source = await files.read(path);
          } catch (error) {
            source = '';
            readError = '$error';
          }
          if (source == null) continue;
          final previous = _cache[path];
          if (previous != null &&
              previous.source == source &&
              previous.modifiedAt == entry.modifiedAt) {
            links.add(previous);
            continue;
          }
          LinkMetadata? metadata;
          String? error = readError;
          if (readError == null) {
            try {
              metadata = LinkMetadata.parse(source);
            } catch (e) {
              error = '$e';
            }
          }
          links.add(
            LinkNote(
              path: path,
              relativePath: p.posix.joinAll(
                p.split(p.relative(path, from: root)),
              ),
              modifiedAt: entry.modifiedAt,
              source: source,
              metadata: metadata,
              error: error,
            ),
          );
        }
      }
    }

    await visit(root);
    if (!p.equals(root, rootPath()) || _closed) return;
    links.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    directories.sort();
    _cache
      ..clear()
      ..addEntries(links.map((e) => MapEntry(e.path, e)));
    await _watchDirectories(directories);
    _publish(
      LinksState(rootPath: root, links: links, directories: directories),
    );
  }

  Future<void> _watchDirectories(List<String> directories) async {
    if (_folderWatchPaused) return;
    for (final old in _watchers.keys.toList()) {
      if (!directories.contains(old)) await _watchers.remove(old)!.cancel();
    }
    for (final directory in directories) {
      if (_watchers.containsKey(directory)) continue;
      _watchers[directory] = files
          .watch(directory)
          .listen(
            (event) {
              if (event.isDirectory ||
                  p.extension(event.path).toLowerCase() == '.link' ||
                  event.type == FileSystemEvent.move) {
                _schedule();
              }
            },
            onError: (Object _) => _schedule(),
            onDone: () {
              if (_accepting) {
                _poller ??= Timer.periodic(
                  const Duration(seconds: 3),
                  (_) => _schedule(),
                );
              }
            },
          );
    }
  }

  String _name(String value) {
    final name = value.trim();
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.endsWith('.') ||
        p.basename(name) != name ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name)) {
      throw ArgumentError('Invalid file or folder name.');
    }
    return name;
  }

  Future<void> _check(
    String path,
    String root, {
    bool directory = false,
  }) async {
    if (root.isEmpty ||
        !p.equals(root, rootPath()) ||
        !(p.equals(root, path) || p.isWithin(root, path))) {
      throw StateError('The Links folder has changed.');
    }
    final canonicalRoot = await files.canonicalPath(root);
    if (!p.isWithin(
      await files.canonicalPath(p.dirname(root)),
      canonicalRoot,
    )) {
      throw StateError('Links must remain inside Pulse.');
    }
    final canonical = await files.canonicalPath(path);
    if (!(p.equals(canonicalRoot, canonical) ||
            p.isWithin(canonicalRoot, canonical)) ||
        await files.type(path, followLinks: false) !=
            (directory
                ? FileSystemEntityType.directory
                : FileSystemEntityType.file)) {
      throw StateError('Path is outside Links or no longer available.');
    }
  }

  String _content(LinkMetadata metadata, {String source = ''}) {
    final next = metadata
        .copyWith(
          id: metadata.id.isEmpty ? const Uuid().v4() : metadata.id,
          createdAt: metadata.createdAt ?? DateTime.now(),
          modifiedAt: DateTime.now(),
        )
        .toYaml(source: source);
    LinkMetadata.parse(next);
    return next;
  }

  LinkNote _find(String path) =>
      _state.links.firstWhere((e) => p.equals(e.path, path));

  @override
  Future<LinkNote> createLink(String directory, LinkMetadata metadata) {
    final root = rootPath();
    return _enqueue(() async {
      if (root.isEmpty) throw StateError('Choose a Pulse folder first.');
      await files.createDirectory(root);
      await _check(directory, root, directory: true);
      final sanitized = metadata.title
          .trim()
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '-')
          .replaceAll(RegExp(r'[. ]+$'), '');
      final name = _name(sanitized.isEmpty ? 'Link' : sanitized);
      var path = p.join(directory, '$name.link');
      var suffix = 2;
      while (await files.type(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        path = p.join(directory, '$name (${suffix++}).link');
      }
      await files.writeNew(path, _content(metadata));
      await _scan();
      return _find(path);
    });
  }

  @override
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata) {
    final root = rootPath();
    return _enqueue(() async {
      await _check(original.path, root);
      if (!await files.replace(
        original.path,
        _content(metadata, source: original.source),
        expected: original.source,
      )) {
        await _scan();
        throw StateError(
          'The link was changed outside Pulse. Refresh and retry.',
        );
      }
      await _scan();
      return _find(original.path);
    });
  }

  @override
  Future<void> deleteLink(LinkNote original) {
    final root = rootPath();
    return _enqueue(() async {
      await _check(original.path, root);
      if (await files.read(original.path) != original.source) {
        throw StateError(
          'The link was changed outside Pulse. Refresh and retry.',
        );
      }
      await files.delete(original.path);
      await _scan();
    });
  }

  @override
  Future<String> createLinksFolder(String parent, String name) {
    final root = rootPath();
    return _enqueue(() async {
      if (root.isEmpty) throw StateError('Choose a Pulse folder first.');
      await files.createDirectory(root);
      await _check(parent, root, directory: true);
      final path = p.join(parent, _name(name));
      if (await files.type(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw StateError('The name is already in use.');
      }
      await files.createDirectory(path);
      await _scan();
      return path;
    });
  }

  @override
  Future<String> moveLink(LinkNote original, String directory) {
    final root = rootPath();
    return _enqueue(() async {
      await _check(original.path, root);
      await _check(directory, root, directory: true);
      final target = p.join(directory, p.basename(original.path));
      if (p.equals(target, original.path)) return target;
      if (await files.read(original.path) != original.source) {
        throw StateError(
          'The link was changed outside Pulse. Refresh and retry.',
        );
      }
      await files.writeNew(target, original.source);
      if (await files.read(original.path) != original.source) {
        await files.delete(target);
        throw StateError('The source link changed during the move.');
      }
      await files.delete(original.path);
      await _scan();
      return target;
    });
  }

  Future<void> remapNote(
    String previous,
    String next,
    String notesRoot,
  ) => _enqueue(() async {
    if (!p.isWithin(notesRoot, previous) || !p.isWithin(notesRoot, next)) {
      return;
    }
    await _scan();
    final before = p.posix.joinAll(
      p.split(p.relative(previous, from: notesRoot)),
    );
    final after = p.posix.joinAll(p.split(p.relative(next, from: notesRoot)));
    for (final link in _state.links) {
      final data = link.metadata;
      if (data == null ||
          !data.notes.any(
            (note) =>
                note.toLowerCase() == before.toLowerCase() ||
                note.toLowerCase().startsWith('${before.toLowerCase()}/'),
          )) {
        continue;
      }
      final content = _content(
        data.copyWith(
          notes: [
            for (final note in data.notes)
              note.toLowerCase() == before.toLowerCase()
                  ? after
                  : note.toLowerCase().startsWith('${before.toLowerCase()}/')
                  ? '$after${note.substring(before.length)}'
                  : note,
          ],
        ),
        source: link.source,
      );
      if (!await files.replace(link.path, content, expected: link.source)) {
        throw StateError('Related link changed outside Pulse.');
      }
    }
    await _scan();
  });
  Future<void> close() async {
    if (_closed) return;
    _accepting = false;
    _debounce?.cancel();
    _poller?.cancel();
    await _rootChanges.cancel();
    await _tail;
    _closed = true;
    for (final sub in _watchers.values) {
      await sub.cancel();
    }
    _watchers.clear();
    await _changes.close();
  }
}
