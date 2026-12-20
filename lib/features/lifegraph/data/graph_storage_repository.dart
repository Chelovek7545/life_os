import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasCatalogStore;
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:uuid/uuid.dart';
import 'package:life_os/features/resources/data/links_repository.dart';
import 'package:life_os/features/resources/data/links_sync_folder.dart';

part 'resource_folder_operations.dart';
part 'resource_trash_operations.dart';

class GraphStorageRepository
    implements
        AppPlugin,
        VaultNotesApi,
        NotesLibrarySourcesApi,
        ObsidianLibraryApi,
        VaultCanvasApi,
        VaultCanvasBoardsApi,
        CanvasCatalogStore,
        CanvasStorageFoldersApi,
        CanvasAttachmentsApi,
        CanvasAttachmentFoldersApi,
        CanvasAttachmentMoveApi,
        CanvasAttachmentDeleteApi,
        CanvasAttachmentTrashApi,
        ResourceFolderManagementApi,
        MarkdownNoteSaveApi,
        MarkdownNoteDeleteApi,
        MarkdownNoteFoldersApi,
        MarkdownNoteRenameApi,
        LinksLibraryApi {
  GraphStorageRepository({
    required this.target,
    required this.vaultFolders,
    required this.beforeSwitch,
    this.obsidian,
    this.onNoteRenamed,
    this.onAttachmentMoved,
    this.onResourceFolderMoved,
    this.beforeFolderChange,
    this.defaultLocalRoot,
    this.volatileFallback,
    this.files = const LocalVaultFiles(),
  });
  final ValueListenable<GraphStorageTarget> target;
  final ValueListenable<VaultFolders> vaultFolders;
  final Future<void> Function() beforeSwitch;
  final ObsidianVault? obsidian;
  final Future<void> Function(String previous, String next)? onNoteRenamed;
  final Future<void> Function(String previous, String next)? onAttachmentMoved;
  final Future<void> Function(String previous, String next)?
  onResourceFolderMoved;
  final Future<void> Function()? beforeFolderChange;

  @override
  Future<String> renameResourceFolder(
    ResourceFolderKind kind,
    String path,
    String name,
  ) => _manageResourceFolder(kind, path, name);
  @override
  Future<String> deleteResourceFolder(ResourceFolderKind kind, String path) =>
      _manageResourceFolder(kind, path, null);
  final Future<String> Function()? defaultLocalRoot;
  final CanvasCatalogStore? volatileFallback;
  final VaultFiles files;
  final _noteRenames = StreamController<NotePathChange>.broadcast();
  final _attachmentChanges = StreamController<void>.broadcast();
  Future<void> _attachmentOperations = Future.value();
  LinksRepository? _linkStore;
  LinksRepository get _links => _linkStore ??= LinksRepository(
    files: files,
    rootPath: () => attachmentsPath.isEmpty
        ? ''
        : p.join(p.dirname(attachmentsPath), 'Links'),
    rootChanges: watch(),
  );
  @override
  LinksState get linksState => _links.linksState;
  @override
  Stream<LinksState> watchLinks() => _links.watchLinks();
  @override
  Future<void> refreshLinks() => _links.refreshLinks();
  @override
  Future<LinkNote> createLink(String directory, LinkMetadata metadata) =>
      _links.createLink(directory, metadata);
  @override
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata) =>
      _links.updateLink(original, metadata);
  @override
  Future<void> deleteLink(LinkNote original) => _links.deleteLink(original);
  @override
  Future<String> createLinksFolder(String parent, String name) =>
      _links.createLinksFolder(parent, name);
  @override
  Future<String> moveLink(LinkNote original, String directory) =>
      _links.moveLink(original, directory);

  Future<bool> withLinksSyncFolder(
    Future<void> Function(LinksSyncFolder) action,
  ) => withSyncStorage(() async {
    if (state.vaultPath.isEmpty) return false;
    return _links.withSyncFolder(
      vaultRoot: state.vaultPath,
      backups: p.join(state.vaultPath, folders.backups, 'Links'),
      action: action,
    );
  });

  @override
  String get attachmentsPath {
    final root = _active?.state.vaultPath ?? '';
    if (root.isEmpty) return '';
    return p.normalize(p.join(root, p.dirname(folders.boards), 'Attachments'));
  }

  @override
  Stream<void> watchAttachments() => _attachmentChanges.stream;

  static const _attachmentLinkPrefix = '.pulse-link-';

  CanvasAttachment _readAttachmentLink(
    String content,
    String directory, {
    String? libraryPath,
  }) {
    final link = jsonDecode(content) as Map<String, dynamic>;
    return CanvasAttachment(
      name: link['name'] as String,
      path: link['path'] as String,
      kind: CanvasAttachmentKind.unsupported,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(
        link['modifiedAt'] as int,
      ),
      linked: true,
      directory: directory,
      libraryPath: libraryPath,
    );
  }

  @override
  Future<List<CanvasAttachment>> listAttachments() async =>
      (await readAttachmentLibrary()).files;

  @override
  Future<CanvasAttachmentLibrary> readAttachmentLibrary() async {
    _check();
    final root = attachmentsPath;
    if (root.isEmpty ||
        await files.type(root, followLinks: false) !=
            FileSystemEntityType.directory) {
      return const CanvasAttachmentLibrary(files: [], directories: []);
    }
    final directories = <String>[];
    final attachments = <CanvasAttachment>[];
    final pending = [root];
    while (pending.isNotEmpty) {
      final directory = pending.removeLast();
      for (final entry in await files.list(directory)) {
        final path = p.join(directory, entry.name);
        if (entry.type == FileSystemEntityType.directory &&
            await files.type(path, followLinks: false) ==
                FileSystemEntityType.directory) {
          directories.add(path);
          pending.add(path);
        }
        if (entry.type == FileSystemEntityType.file) {
          if (entry.name.startsWith(_attachmentLinkPrefix)) {
            attachments.add(
              _readAttachmentLink(
                (await files.read(path))!,
                directory,
                libraryPath: path,
              ),
            );
          } else if (!entry.name.startsWith('.pulse-')) {
            attachments.add(
              CanvasAttachment(
                path: path,
                directory: directory,
                name: entry.name,
                kind:
                    canvasAttachmentKind(entry.name) ??
                    CanvasAttachmentKind.unsupported,
                modifiedAt: entry.modifiedAt,
              ),
            );
          }
        }
      }
    }
    attachments.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    directories.sort();
    return CanvasAttachmentLibrary(
      files: attachments,
      directories: directories,
    );
  }

  Future<void> _validateAttachmentDirectory(
    String root,
    String directory,
  ) async {
    if (!p.equals(root, directory) && !p.isWithin(root, directory)) {
      throw ArgumentError('Папка вне каталога вложений.');
    }
    await files.createDirectory(root);
    if (await files.type(directory, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw ArgumentError('Папка вложений недоступна.');
    }
    final canonicalRoot = await files.canonicalPath(root);
    final canonical = await files.canonicalPath(directory);
    final vault = await files.canonicalPath(_files.state.vaultPath);
    if (!p.isWithin(vault, canonicalRoot) ||
        (!p.equals(canonicalRoot, canonical) &&
            !p.isWithin(canonicalRoot, canonical))) {
      throw ArgumentError('Папка вне каталога вложений.');
    }
  }

  @override
  Future<String> createAttachmentFolder(String parent, String name) {
    _check();
    final root = attachmentsPath;
    final epoch = _rootEpoch;
    if (root.isEmpty ||
        name.trim().isEmpty ||
        name == '.' ||
        name == '..' ||
        name.endsWith('.') ||
        name.endsWith(' ') ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name)) {
      return Future.error(ArgumentError('Недопустимое имя папки.'));
    }
    final operation = _attachmentOperations.then((_) async {
      if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      await _validateAttachmentDirectory(root, parent);
      final path = p.join(parent, name);
      if (await files.type(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const MarkdownNoteNameConflict();
      }
      await files.createDirectory(path);
      if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
      return path;
    });
    _attachmentOperations = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<CanvasAttachment> importAttachmentToFolder(
    String directory,
    String name,
    Uint8List bytes,
  ) => importAttachment(name, bytes, directory: directory);

  @override
  Future<String> deleteAttachment(CanvasAttachment file) =>
      _withResourceTrash(() => _trashAttachment(file));

  @override
  Future<bool> hasTrashedAttachments() => _hasTrashedAttachments();

  @override
  Future<List<TrashedCanvasAttachment>> listTrashedAttachments() =>
      _withResourceTrash(_listTrashedAttachments);

  @override
  Future<void> restoreTrashedAttachment(String id) =>
      _withResourceTrash(() => _restoreTrashedAttachment(id));

  @override
  Future<void> purgeTrashedAttachment(String id) =>
      purgeTrashedAttachments([id]);

  @override
  Future<void> purgeTrashedAttachments(List<String> ids) {
    final selected = ids.toSet();
    return _withResourceTrash(() => _purgeTrashedAttachments(selected));
  }

  @override
  Future<CanvasAttachment> moveAttachment(
    CanvasAttachment file,
    String directory,
  ) {
    _check();
    final root = attachmentsPath;
    final epoch = _rootEpoch;
    final source = file.linked ? file.libraryPath : file.path;
    if (root.isEmpty || source == null || !p.isWithin(root, source)) {
      return Future.error(ArgumentError('Файл вне каталога вложений.'));
    }
    final operation = _attachmentOperations.then((_) async {
      if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      await _validateAttachmentDirectory(root, p.dirname(source));
      await _validateAttachmentDirectory(root, directory);
      if (await files.type(source, followLinks: false) !=
              FileSystemEntityType.file ||
          (!file.linked && p.basename(source).startsWith('.pulse-'))) {
        throw ArgumentError('Вложение недоступно.');
      }
      final destination = p.join(directory, p.basename(source));
      if (p.equals(source, destination)) return file;
      if (await files.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw FileSystemException(
          'В папке уже есть файл с таким именем.',
          destination,
        );
      }
      if (file.linked) {
        final content = await files.read(source);
        if (content == null ||
            !p.basename(source).startsWith(_attachmentLinkPrefix)) {
          throw StateError('Ссылка на вложение недоступна.');
        }
        final current = _readAttachmentLink(content, p.dirname(source));
        if (!p.equals(current.path, file.path) || current.name != file.name) {
          throw StateError(
            'Ссылка на вложение изменилась. Обновите библиотеку.',
          );
        }
        await files.writeNew(destination, content);
        try {
          if (await files.read(source) != content ||
              await files.read(destination) != content) {
            throw StateError('Ссылка изменилась во время перемещения.');
          }
          await files.delete(source);
        } finally {
          if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
        }
        return _readAttachmentLink(
          content,
          directory,
          libraryPath: destination,
        );
      }
      final binary = files;
      if (binary is! VaultBinaryFiles) {
        throw UnsupportedError('Недоступное хранилище вложений.');
      }
      final binaryFiles = binary as VaultBinaryFiles;
      final bytes = await binaryFiles.readBytes(source);
      await binaryFiles.writeNewBytes(destination, bytes);
      try {
        await remapResourceReferences(source, destination);
        await onAttachmentMoved?.call(source, destination);
        if (!listEquals(bytes, await binaryFiles.readBytes(source)) ||
            !listEquals(bytes, await binaryFiles.readBytes(destination))) {
          throw StateError(
            'Исходное вложение изменилось во время перемещения.',
          );
        }
        await files.delete(source);
      } catch (error) {
        // Keep both copies when any reference update fails, like note moves.
        throw FileSystemException(
          'Перемещение не завершено. Исходник сохранён, новая копия: $destination. $error',
          source,
        );
      } finally {
        if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
      }
      return CanvasAttachment(
        path: destination,
        name: file.name,
        kind: file.kind,
        modifiedAt: DateTime.now(),
        directory: directory,
        libraryPath: destination,
      );
    });
    _attachmentOperations = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<CanvasAttachment> linkAttachment(String name, String path) {
    _check();
    final root = attachmentsPath;
    final epoch = _rootEpoch;
    if (root.isEmpty || name.isEmpty || path.isEmpty) {
      return Future.error(ArgumentError('Недоступен исходный путь файла.'));
    }
    final operation = _attachmentOperations.then((_) async {
      if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      await files.createDirectory(root);
      final canonicalRoot = await files.canonicalPath(root);
      final canonicalVault = await files.canonicalPath(_files.state.vaultPath);
      if (!p.isWithin(canonicalVault, canonicalRoot)) {
        throw StateError('Папка вложений изменилась.');
      }
      final modifiedAt = DateTime.now();
      final libraryPath = p.join(
        root,
        '$_attachmentLinkPrefix${const Uuid().v4()}.json',
      );
      await files.writeNew(
        libraryPath,
        jsonEncode({
          'name': name,
          'path': path,
          'modifiedAt': modifiedAt.millisecondsSinceEpoch,
        }),
      );
      if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
      return CanvasAttachment(
        name: name,
        path: path,
        kind: CanvasAttachmentKind.unsupported,
        modifiedAt: modifiedAt,
        linked: true,
        directory: root,
        libraryPath: libraryPath,
      );
    });
    _attachmentOperations = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<CanvasAttachment> importAttachment(
    String name,
    Uint8List bytes, {
    bool exactName = false,
    String? directory,
  }) {
    _check();
    final root = attachmentsPath;
    final epoch = _rootEpoch;
    final kind = canvasAttachmentKind(name) ?? CanvasAttachmentKind.unsupported;
    if (root.isEmpty) {
      return Future.error(
        StateError('Выберите папку Pulse в настройках графа.'),
      );
    }
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.endsWith('.') ||
        name.endsWith(' ') ||
        name.startsWith('.pulse-') ||
        p.basename(name) != name ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name)) {
      return Future.error(ArgumentError('Недопустимый формат или имя файла.'));
    }
    final operation = _attachmentOperations.then((_) async {
      if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      final binary = files;
      if (binary is! VaultBinaryFiles) {
        throw UnsupportedError('Хранилище не поддерживает вложения.');
      }
      await files.createDirectory(root);
      final parent = directory ?? root;
      await _validateAttachmentDirectory(root, parent);
      var destination = p.join(parent, name);
      var suffix = 1;
      while (await files.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        if (exactName) {
          throw FileSystemException('Путь вложения занят.', destination);
        }
        destination = p.join(
          parent,
          '${p.basenameWithoutExtension(name)} (${suffix++})${p.extension(name)}',
        );
      }
      final canonicalRoot = await files.canonicalPath(root);
      final canonicalVault = await files.canonicalPath(_files.state.vaultPath);
      final canonicalParent = await files.canonicalPath(p.dirname(destination));
      if (!p.isWithin(canonicalVault, canonicalRoot) ||
          (!p.equals(canonicalRoot, canonicalParent) &&
              !p.isWithin(canonicalRoot, canonicalParent))) {
        throw StateError('Папка вложений изменилась.');
      }
      await (binary as VaultBinaryFiles).writeNewBytes(destination, bytes);
      if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
      return CanvasAttachment(
        path: destination,
        name: p.basename(destination),
        kind: kind,
        modifiedAt: DateTime.now(),
        directory: parent,
        libraryPath: destination,
      );
    });
    _attachmentOperations = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<Uint8List> readAttachment(String path, {int? limit}) async {
    _check();
    final root = _files.state.vaultPath;
    final canonicalRoot = await files.canonicalPath(root);
    final canonical = await files.canonicalPath(path);
    if (!p.isWithin(canonicalRoot, canonical)) {
      throw ArgumentError('Вложение вне папки Pulse.');
    }
    final binary = files;
    if (binary is! VaultBinaryFiles) {
      throw UnsupportedError('Недоступное хранилище.');
    }
    return (binary as VaultBinaryFiles).readBytes(path, limit: limit);
  }

  Future<void> remapResourceReferences(String previous, String next) {
    _check();
    final epoch = _rootEpoch;
    final operation = _renames.then((_) async {
      if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      final processed = <String>{};
      for (final owner in {?_active, ?obsidian}) {
        await owner.remapNoteReferences(
          previous,
          next,
          processedMarkdownPaths: processed,
        );
      }
      await onNoteRenamed?.call(previous, next);
      return next;
    });
    _renames = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _copies.add(operation);
    return operation.whenComplete(() => _copies.remove(operation));
  }

  StreamSubscription<NotePathChange>? _activeRenames;
  StreamSubscription<NotePathChange>? _obsidianRenames;
  @override
  String resolveNotePath(String path) => _reader(path).resolveNotePath(path);
  @override
  Stream<NotePathChange> watchNoteRenames() => _noteRenames.stream;
  @override
  Future<String> renameMarkdownNote(String path, String title) =>
      _changeMarkdownPath(
        path,
        (owner, update, processed) => owner.renameMarkdownNote(
          path,
          title,
          updateReferences: update,
          processedMarkdownPaths: processed,
        ),
      );

  @override
  Future<String> moveMarkdownNote(String path, String directory) =>
      _changeMarkdownPath(
        path,
        (owner, update, processed) => owner.moveMarkdownNote(
          path,
          directory,
          updateReferences: update,
          processedMarkdownPaths: processed,
        ),
      );

  Future<String> _changeMarkdownPath(
    String path,
    Future<String> Function(
      ObsidianVault owner,
      Future<void> Function(String, String) update,
      Set<String> processed,
    )
    change,
  ) {
    final owner = _reader(path);
    final root = owner.state.vaultPath;
    // A rename can hold one vault's queue while updating the other.
    final operation = _renames.then((_) {
      if (owner.state.vaultPath != root) {
        throw StateError('Хранилище заметок изменилось.');
      }
      final processed = <String>{};
      return change(owner, (previous, next) async {
        for (final files in {?_active, ?obsidian}) {
          if (!identical(files, owner)) {
            await files.remapNoteReferences(
              previous,
              next,
              processedMarkdownPaths: processed,
            );
          }
        }
        await _links.remapNote(previous, next, graphMarkdownState.vaultPath);
        await onNoteRenamed?.call(previous, next);
      }, processed);
    });
    _copies.add(operation);
    _renames = operation.then<void>(
      (_) => _copies.remove(operation),
      onError: (Object _, StackTrace _) {
        _copies.remove(operation);
      },
    );
    return operation;
  }

  Future<void>? _disposal;
  final _changes = StreamController<VaultState>.broadcast();
  final _copies = <Future<String>>{};
  Future<void> _renames = Future.value();
  StreamSubscription<VaultState>? _sourceSubscription;
  StreamSubscription<VaultState>? _obsidianSubscription;
  ObsidianVault? _local;
  ObsidianVault? _active;
  VaultFolders? _standbyFolders;
  GraphStorageTarget? _selected;
  GraphStorageTarget? get effectiveTarget => _selected;
  Future<void> _tail = Future.value();
  bool _accepting = false;
  int _generation = 0;
  int _rootEpoch = 0;
  @override
  String get id => 'graph.storage';
  @override
  Set<String> get dependencies => {if (obsidian != null) 'obsidian'};
  @override
  VaultState? get obsidianState => obsidian?.state;
  @override
  Future<void> loadObsidianLibrary() => obsidian?.loadObsidianLibrary() ?? Future.value();
  @override
  VaultState get graphMarkdownState =>
      _active?.graphMarkdownState ?? VaultState();
  @override
  VaultState get state {
    final current = _active?.state ?? VaultState();
    final external = identical(_active, obsidian) ? null : obsidian?.state;
    final seen = <String>{};
    return VaultState(
      vaultPath: current.vaultPath,
      directories: {...current.directories, ...?external?.directories}.toList(),
      notes: [
        for (final note in [...current.notes, ...?external?.notes])
          if (seen.add(p.normalize(note.absolutePath))) note,
      ],
      isLoading: current.isLoading || (external?.isLoading ?? false),
      error: current.error ?? external?.error,
    );
  }

  @override
  VaultFolders get folders =>
      _active?.folders ?? _standbyFolders ?? vaultFolders.value;
  @override
  Stream<VaultState> watch() => Stream.multi((listener) {
    listener.add(state);
    final subscription = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
  }, isBroadcast: true);

  void _check() {
    if (!_accepting) throw StateError('Хранилище графа закрыто.');
  }

  ObsidianVault get _files {
    _check();
    return _active ??
        (throw StateError('Выберите папку Pulse или подключите vault.'));
  }

  void _targetChanged() {
    unawaited(
      selectTarget(target.value).catchError((Object error) {
        if (_accepting) {
          _changes.add(
            VaultState(
              vaultPath: state.vaultPath,
              notes: state.notes,
              error: '$error',
            ),
          );
        }
      }),
    );
  }

  @override
  Future<void> start() async {
    if (_disposal != null) throw StateError('Хранилище графа освобождено.');
    _accepting = true;
    await obsidian?.configureFolders(vaultFolders.value, copyBoards: false);
    await selectTarget(target.value, copyExisting: false);
    _obsidianSubscription = obsidian?.watch().listen((_) {
      if (_accepting && !identical(_active, obsidian)) _changes.add(state);
    });
    _obsidianRenames = obsidian?.watchNoteRenames().listen((change) {
      if (_accepting && !identical(_active, obsidian)) _noteRenames.add(change);
    });
    target.addListener(_targetChanged);
  }

  Future<void> selectTarget(
    GraphStorageTarget choice, {
    bool copyExisting = true,
  }) {
    _check();
    final generation = _generation;
    final result = _tail.then((_) async {
      if (generation != _generation) {
        throw StateError('Выбор хранилища устарел.');
      }
      if (!copyExisting &&
          choice.mode == GraphStorageMode.obsidian &&
          (obsidian?.state.vaultPath.isEmpty ?? true) &&
          defaultLocalRoot != null) {
        choice = GraphStorageTarget(
          mode: GraphStorageMode.local,
          localPath: await defaultLocalRoot!(),
        );
      }
      if (_selected?.mode == choice.mode &&
          _selected?.localPath == choice.localPath) {
        if (choice.mode == GraphStorageMode.sharedFolder && copyExisting) {
          await _checkBoardDirectories(choice.localPath, shared: true);
          await _active?.refresh();
        }
        return;
      }
      if (copyExisting &&
          choice.mode == GraphStorageMode.obsidian &&
          (obsidian == null || obsidian!.state.vaultPath.isEmpty)) {
        throw StateError('Подключите vault в настройках Obsidian.');
      }
      final shared = choice.mode == GraphStorageMode.sharedFolder;
      final local = choice.mode != GraphStorageMode.obsidian;
      if (local &&
          (choice.localPath.trim().isEmpty ||
              !p.isAbsolute(choice.localPath))) {
        throw ArgumentError('Выберите абсолютный путь папки Pulse.');
      }
      final localRoot = local
          ? p.normalize(p.absolute(choice.localPath))
          : null;
      if (copyExisting && localRoot != null) {
        await _checkBoardDirectories(localRoot, shared: shared);
      }
      if (_selected != null) {
        await _attachmentOperations;
        await _linkStore?.flush();
        await Future.wait(_copies.toList());
        await beforeSwitch();
      }
      final previous = _active;
      final oldLocal = _local;
      ObsidianVault? candidate;
      try {
        if (localRoot != null) {
          candidate = ObsidianVault(files: files);
          await candidate.configureFolders(
            GraphStorageTarget.localFolders,
            copyBoards: false,
          );
          if (!shared) await files.createDirectory(localRoot);
          await candidate.openVault(localRoot);
          if (candidate.state.error != null && (!shared || copyExisting)) {
            throw FileSystemException(candidate.state.error!, localRoot);
          }
        } else {
          candidate = obsidian;
          if (candidate != null) {
            await candidate.configureFolders(
              vaultFolders.value,
              copyBoards: false,
            );
          }
        }
        if (copyExisting &&
            previous != null &&
            candidate != null &&
            previous.state.vaultPath.isNotEmpty &&
            candidate.state.vaultPath.isNotEmpty) {
          await _copyFiles(previous, candidate, copyNotes: shared);
          if (shared) await candidate.refresh();
        }
        if (generation != _generation) {
          throw StateError('Выбор хранилища устарел.');
        }
        await _sourceSubscription?.cancel();
        await _activeRenames?.cancel();
        if (generation != _generation) {
          throw StateError('Выбор хранилища устарел.');
        }
        _active = candidate;
        _rootEpoch++;
        _local = local ? candidate : null;
        _selected = choice;
        _sourceSubscription = candidate?.watch().listen((_) {
          if (_accepting) _changes.add(state);
        });
        _activeRenames = candidate?.watchNoteRenames().listen((change) {
          if (_accepting) _noteRenames.add(change);
        });
        _changes.add(state);
        if (oldLocal != null && !identical(oldLocal, candidate)) {
          await oldLocal.dispose();
        }
      } catch (_) {
        if (candidate != null &&
            !identical(candidate, obsidian) &&
            !identical(candidate, _active)) {
          await candidate.dispose();
        }
        rethrow;
      }
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _checkBoardDirectories(
    String root, {
    required bool shared,
  }) async {
    const folders = GraphStorageTarget.localFolders;
    try {
      for (final folder in [
        folders.boards,
        folders.backups,
        if (shared) ...[folders.notes, folders.exports],
      ]) {
        final directory = p.join(root, folder);
        await files.createDirectory(directory);
        final probe = p.join(directory, '.${const Uuid().v4()}.tmp');
        await files.writeNew(probe, 'Pulse');
        await files.delete(probe);
      }
    } on FileSystemException catch (error) {
      throw FileSystemException(
        'Pulse не может сохранять доски и резервные копии в этой папке',
        error.path,
        error.osError,
      );
    }
  }

  String _relativeFile(String root, String relative) {
    final parts = p.posix.split(relative);
    if (p.posix.isAbsolute(relative) ||
        p.windows.rootPrefix(relative).isNotEmpty ||
        parts.contains('..')) {
      throw const FormatException(
        'Ссылка Canvas выходит за пределы хранилища.',
      );
    }
    final path = p.normalize(p.joinAll([root, ...parts]));
    if (!p.isWithin(root, path)) {
      throw const FormatException('Неверная ссылка Canvas.');
    }
    return path;
  }

  Future<void> _copyFiles(
    ObsidianVault source,
    ObsidianVault destination, {
    required bool copyNotes,
  }) async {
    await source.flush();
    final root = source.state.vaultPath;
    final nextRoot = destination.state.vaultPath;
    final directory = source.folders.boards.isEmpty
        ? root
        : _relativeFile(root, source.folders.boards);
    final plans = <String, (String, String, String)>{};
    final movedNotes = <String, String>{};
    if (copyNotes) {
      final previousNotes = p.joinAll([
        root,
        ...p.posix.split(source.folders.notes),
      ]);
      final nextNotes = p.joinAll([
        nextRoot,
        ...p.posix.split(destination.folders.notes),
      ]);
      Future<void> visit(String folder) async {
        for (final entry in await files.list(folder)) {
          if (entry.name.startsWith('.')) continue;
          final path = p.join(folder, entry.name);
          if (entry.type == FileSystemEntityType.directory) {
            await visit(path);
          } else if (p.extension(entry.name).toLowerCase() == '.md') {
            final target = p.join(
              nextNotes,
              p.relative(path, from: previousNotes),
            );
            final content = await files.read(path);
            if (content == null) {
              throw FileSystemException('Исходная заметка недоступна', path);
            }
            movedNotes[path] = target;
            plans[target] = (path, content, content);
          }
        }
      }

      if (!p.isWithin(previousNotes, nextNotes) &&
          !p.equals(previousNotes, nextNotes) &&
          await files.type(previousNotes) == FileSystemEntityType.directory) {
        await visit(previousNotes);
      }
    }
    final binaryPlans = <String, (String, Uint8List)>{};
    final oldLinks = p.join(root, p.dirname(source.folders.boards), 'Links');
    final nextLinks = p.join(
      nextRoot,
      p.dirname(destination.folders.boards),
      'Links',
    );
    if (!p.equals(oldLinks, nextLinks) &&
        await files.type(oldLinks) == FileSystemEntityType.directory) {
      final canonicalLinks = await files.canonicalPath(oldLinks);
      if (!p.isWithin(await files.canonicalPath(root), canonicalLinks)) {
        throw StateError('Links folder is outside Pulse.');
      }
      Future<void> copyLinks(String folder) async {
        for (final entry in await files.list(folder)) {
          if (entry.name.startsWith('.')) continue;
          final path = p.join(folder, entry.name);
          if (!p.isWithin(canonicalLinks, await files.canonicalPath(path))) {
            continue;
          }
          final target = p.join(nextLinks, p.relative(path, from: oldLinks));
          if (entry.type == FileSystemEntityType.directory) {
            await files.createDirectory(target);
            await copyLinks(path);
          } else if (p.extension(path).toLowerCase() == '.link') {
            final content = await files.read(path);
            if (content == null) {
              throw FileSystemException('Link unavailable', path);
            }
            plans[target] = (path, content, content);
          }
        }
      }

      await copyLinks(oldLinks);
    }
    final oldAttachments = p.normalize(
      p.join(root, p.dirname(source.folders.boards), 'Attachments'),
    );
    final nextAttachments = p.normalize(
      p.join(nextRoot, p.dirname(destination.folders.boards), 'Attachments'),
    );
    final binary = files;
    final attachmentFolderPlans = <String>[];
    if (binary is VaultBinaryFiles &&
        !p.equals(oldAttachments, nextAttachments) &&
        await files.type(oldAttachments) == FileSystemEntityType.directory) {
      final canonicalAttachments = await files.canonicalPath(oldAttachments);
      if (!p.isWithin(await files.canonicalPath(root), canonicalAttachments)) {
        throw StateError('Папка вложений вне Pulse.');
      }
      Future<void> copyAttachments(String directory) async {
        for (final entry in await files.list(directory)) {
          final original = p.join(directory, entry.name);
          if (!p.isWithin(
            canonicalAttachments,
            await files.canonicalPath(original),
          )) {
            continue;
          }
          final copied = p.join(
            nextAttachments,
            p.relative(original, from: oldAttachments),
          );
          if (entry.type == FileSystemEntityType.directory) {
            attachmentFolderPlans.add(copied);
            await copyAttachments(original);
            continue;
          }
          if (entry.type == FileSystemEntityType.file &&
              entry.name.startsWith(_attachmentLinkPrefix)) {
            final content = await files.read(original);
            if (content == null) {
              throw FileSystemException('Ссылка недоступна', original);
            }
            plans[copied] = (original, content, content);
            continue;
          }
          if (entry.type != FileSystemEntityType.file ||
              entry.name.startsWith('.pulse-')) {
            continue;
          }
          final bytes = await (binary as VaultBinaryFiles).readBytes(original);
          binaryPlans[copied] = (original, bytes);
          movedNotes[original] = copied;
        }
      }

      await copyAttachments(oldAttachments);
    }
    final boards = await files.type(directory) == FileSystemEntityType.directory
        ? await files.list(directory)
        : const <VaultEntry>[];
    final oldResourceViews = p.join(directory, '.resource-views');
    final nextResourceViews = p.join(
      nextRoot,
      destination.folders.boards,
      '.resource-views',
    );
    if (!p.equals(oldResourceViews, nextResourceViews) &&
        await files.type(oldResourceViews) == FileSystemEntityType.directory) {
      for (final entry in await files.list(oldResourceViews)) {
        if (entry.type != FileSystemEntityType.file ||
            !RegExp(r'^[A-Za-z0-9_-]+\.json$').hasMatch(entry.name)) {
          continue;
        }
        final target = p.join(nextResourceViews, entry.name);
        if (await files.type(target) != FileSystemEntityType.notFound) continue;
        final original = p.join(oldResourceViews, entry.name);
        final content = await files.read(original);
        if (content == null) {
          throw FileSystemException('Настройки ресурсов недоступны', original);
        }
        plans[target] = (original, content, content);
      }
    }
    for (final file in boards) {
      if (file.type != FileSystemEntityType.file ||
          p.extension(file.name) != '.canvas' ||
          !RegExp(
            r'^[a-zA-Z0-9_-]+$',
          ).hasMatch(p.basenameWithoutExtension(file.name))) {
        continue;
      }
      final targetPath = p.joinAll([
        nextRoot,
        ...p.posix.split(destination.folders.boards),
        file.name,
      ]);
      final sourcePath = p.join(directory, file.name);
      if (p.equals(sourcePath, targetPath)) continue;
      final original = await files.read(sourcePath);
      if (original == null) {
        throw FileSystemException('Исходная доска недоступна', sourcePath);
      }
      final data = jsonDecode(original) as Map<String, dynamic>;
      var changed = false;
      for (final node in data['nodes'] as List? ?? []) {
        final metadata = node['pulse'];
        final copiedNote = metadata is Map
            ? movedNotes[metadata['externalPath']]
            : null;
        if (node['type'] == 'text' && copiedNote != null) {
          node.remove('text');
          node['type'] = 'file';
          node['file'] = p
              .split(p.relative(copiedNote, from: nextRoot))
              .join('/');
          (metadata as Map).remove('externalPath');
          changed = true;
          continue;
        }
        for (final key in ['file', 'background']) {
          final relative = node[key];
          if (relative is! String || relative.isEmpty) continue;
          final absolute = p.isAbsolute(relative)
              ? p.normalize(relative)
              : _relativeFile(root, relative);
          final rebasedPath = movedNotes[absolute] ?? absolute;
          if (p.isWithin(nextRoot, rebasedPath)) {
            final rebased = p
                .split(p.relative(rebasedPath, from: nextRoot))
                .join('/');
            changed = changed || rebased != relative;
            node[key] = rebased;
          } else if (key == 'file' &&
              node['type'] == 'file' &&
              p.extension(absolute).toLowerCase() == '.md' &&
              node['subpath'] == null) {
            final metadata = Map<String, dynamic>.from(
              node['pulse'] as Map? ?? {},
            );
            final text =
                await files.read(absolute) ??
                metadata['cachedText'] as String? ??
                '';
            node.remove('file');
            node['type'] = 'text';
            node['text'] = text;
            node['pulse'] = {
              ...metadata,
              'noteId': metadata['noteId'] ?? node['id'],
              'cachedText': text,
              'externalPath': absolute,
            };
            changed = true;
          } else {
            // Unsupported attachments also stay at their original location.
            changed = changed || absolute != relative;
            node[key] = absolute;
          }
        }
      }
      final content = changed
          ? const JsonEncoder.withIndent('  ').convert(data)
          : original;
      plans[targetPath] = (sourcePath, original, content);
    }
    for (final entry in plans.entries) {
      final existing = await files.read(entry.key);
      if (existing != null && existing != entry.value.$3) {
        throw FileSystemException(
          'В папке уже есть другая версия файла',
          entry.key,
        );
      }
    }
    for (final folder in attachmentFolderPlans) {
      final type = await files.type(folder, followLinks: false);
      if (type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.notFound) {
        throw FileSystemException('Путь папки вложений занят.', folder);
      }
    }
    for (final entry in binaryPlans.entries) {
      if (await files.type(entry.key) != FileSystemEntityType.notFound &&
          !listEquals(
            await (binary as VaultBinaryFiles).readBytes(entry.key),
            entry.value.$2,
          )) {
        throw FileSystemException(
          'В папке уже есть другое вложение',
          entry.key,
        );
      }
    }
    for (final folder in attachmentFolderPlans) {
      await files.createDirectory(folder);
    }
    for (final entry in binaryPlans.entries) {
      if (await files.type(entry.key) == FileSystemEntityType.notFound) {
        await files.createDirectory(p.dirname(entry.key));
        await (binary as VaultBinaryFiles).writeNewBytes(
          entry.key,
          entry.value.$2,
        );
      }
    }
    for (final entry in plans.entries) {
      final existing = await files.read(entry.key);
      if (existing == null) {
        await files.createDirectory(p.dirname(entry.key));
        await files.writeNew(entry.key, entry.value.$3);
      } else if (existing != entry.value.$3) {
        throw FileSystemException('Целевой файл изменён', entry.key);
      }
    }
    for (final entry in plans.values) {
      if (await files.read(entry.$1) != entry.$2) {
        throw StateError('Исходный файл изменён во время сохранения.');
      }
    }
    if (source.state.vaultPath != root ||
        destination.state.vaultPath != nextRoot) {
      throw StateError('Корень хранилища изменился во время сохранения.');
    }
  }

  @override
  Future<void> configureFolders(
    VaultFolders value, {
    bool copyBoards = true,
  }) async {
    _check();
    if (_local != null) {
      await obsidian?.configureFolders(value, copyBoards: false);
      await _files.configureFolders(
        GraphStorageTarget.localFolders,
        copyBoards: false,
      );
    } else {
      if (_active != null) {
        await _active!.configureFolders(value, copyBoards: copyBoards);
      } else {
        final validator = ObsidianVault(
          watchDirectory: (_) => const Stream.empty(),
        );
        try {
          await validator.configureFolders(value, copyBoards: false);
          _standbyFolders = validator.folders;
        } finally {
          await validator.dispose();
        }
      }
    }
    if (_accepting) _changes.add(state);
  }

  @override
  Future<List<String>> listFolders() => _files.listFolders();
  @override
  Future<void> refresh() async {
    _check();
    await Future.wait([
      if (_active != null) _active!.refresh(),
      if (obsidian != null && !identical(_active, obsidian))
        obsidian!.refresh(),
    ]);
  }

  Future<bool> withMarkdownSyncFolder(
    Future<void> Function(MarkdownSyncFolder folder) action,
  ) => withSyncStorage(
    () async => await _active?.withMarkdownSyncFolder(action) ?? false,
  );

  Future<T> withSyncStorage<T>(Future<T> Function() action) {
    _check();
    final generation = _generation;
    final operation = _tail.then((_) async {
      if (!_accepting || generation != _generation) {
        throw StateError('Хранилище заметок изменилось.');
      }
      return action();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return operation;
  }

  ObsidianVault _reader(String path) {
    _check();
    final source = obsidian;
    if (source != null &&
        source.state.vaultPath.isNotEmpty &&
        p.isWithin(source.state.vaultPath, p.normalize(p.absolute(path)))) {
      return source;
    }
    return _files;
  }

  @override
  Future<String> readContent(String path) => _reader(path).readContent(path);
  Future<void> setNoteProject(String path, String projectId, bool attached) =>
      _reader(path).setNoteProject(path, projectId, attached);
  @override
  Future<void> writeContent(String path, String text) =>
      _reader(path).writeContent(path, text);
  @override
  Future<bool> noteTitleExists(String title) => _files.noteTitleExists(title);
  @override
  Future<VaultNote> createNote(String title, String text) =>
      _files.createNote(title, text);
  @override
  Future<String> createNotesFolder(String parentPath, String name) =>
      _files.createNotesFolder(parentPath, name);
  @override
  Future<bool> noteTitleExistsInFolder(String directory, String title) =>
      _files.noteTitleExistsInFolder(directory, title);
  @override
  Future<VaultNote> createNoteInFolder(
    String directory,
    String title,
    String content,
  ) => _files.createNoteInFolder(directory, title, content);
  @override
  Future<void> deleteMarkdownNote(String path) =>
      _files.deleteMarkdownNote(path);
  @override
  String canvasNotePath(String path) => _files.canvasNotePath(path);
  @override
  Future<String> createCanvas(String sphereId, Map<String, Object?> document) =>
      _files.createCanvas(sphereId, document);
  @override
  Future<CanvasBoardSession> openCanvasBoard(String sphereId) async {
    final files = _files;
    final epoch = _rootEpoch;
    void ensureActive() {
      if (!_accepting || epoch != _rootEpoch || !identical(files, _active)) {
        throw StateError('Хранилище изменено. Откройте граф заново.');
      }
    }

    final session = await files.openCanvasBoard(sphereId);
    ensureActive();
    return _GraphBoardSession(session, ensureActive);
  }

  @override
  Future<List<String>> listCanvasIds() async {
    _check();
    return {
      ...?await volatileFallback?.listCanvasIds(),
      ...?await _active?.listCanvasBoardIds(),
    }.toList();
  }

  @override
  Future<CanvasBoardSession> openCatalogCanvas(String id) async {
    _check();
    if (_active == null || state.vaultPath.isEmpty) {
      final fallback = volatileFallback;
      if (fallback == null) {
        throw StateError('Выберите папку Pulse для канвасов.');
      }
      final epoch = _rootEpoch;
      final session = await fallback.openCatalogCanvas(id);
      return _GraphBoardSession(session, () {
        _check();
        if (epoch != _rootEpoch) throw StateError('Папка Pulse изменилась.');
      });
    }
    return openCanvasBoard(id);
  }

  @override
  Future<String> saveMarkdownCopy(String directory, String title, String text) {
    _check();
    final operation = () async {
      final writer = ObsidianVault(
        files: files,
        watchDirectory: (_) => const Stream.empty(),
      );
      try {
        await writer.openVault('');
        return await writer.saveMarkdownCopy(directory, title, text);
      } finally {
        await writer.dispose();
      }
    }();
    _copies.add(operation);
    operation.then<void>(
      (_) {
        _copies.remove(operation);
      },
      onError: (Object _, StackTrace _) {
        _copies.remove(operation);
      },
    );
    return operation;
  }

  @override
  Future<void> stop() async {
    _accepting = false;
    _generation++;
    _rootEpoch++;
    target.removeListener(_targetChanged);
    (Object, StackTrace)? failure;
    Future<void> release(Future<void> Function() action) async {
      try {
        await action();
      } catch (error, stack) {
        failure ??= (error, stack);
      }
    }

    await release(() => _tail);
    await release(() => _attachmentOperations);
    await release(() async {
      await _linkStore?.close();
    });
    _linkStore = null;
    await release(() async {
      await _active?.flush();
    });
    await release(() async {
      await Future.wait(_copies.toList());
    });
    await release(() async {
      await _sourceSubscription?.cancel();
    });
    _sourceSubscription = null;
    await release(() async {
      await _obsidianSubscription?.cancel();
    });
    _obsidianSubscription = null;
    await release(() async {
      await _activeRenames?.cancel();
    });
    await release(() async {
      await _obsidianRenames?.cancel();
    });
    _activeRenames = null;
    _obsidianRenames = null;
    await release(() async {
      await _local?.dispose();
    });
    _local = null;
    _active = null;
    _selected = null;
    if (failure case final error?) {
      Error.throwWithStackTrace(error.$1, error.$2);
    }
  }

  Future<void> dispose() => _disposal ??= _dispose();
  Future<void> _dispose() async {
    try {
      await stop();
    } finally {
      await _changes.close();
      await _noteRenames.close();
      await _attachmentChanges.close();
    }
  }
}

class _GraphBoardSession implements CanvasBoardSession {
  _GraphBoardSession(this.inner, this.ensureActive);
  final CanvasBoardSession inner;
  final void Function() ensureActive;
  @override
  String get path => inner.path;
  @override
  String notePath(String path) {
    ensureActive();
    return inner.notePath(path);
  }

  @override
  String resolveNote(String path) {
    ensureActive();
    return inner.resolveNote(path);
  }

  @override
  Future<String?> read() {
    ensureActive();
    return inner.read();
  }

  @override
  Future<bool> isDeleted() {
    ensureActive();
    return inner.isDeleted();
  }

  @override
  Future<void> delete({required String? expected}) {
    ensureActive();
    return inner.delete(expected: expected);
  }

  @override
  Future<void> write(
    String content, {
    required String? expected,
    bool backupPrevious = false,
  }) async {
    ensureActive();
    await inner.write(
      content,
      expected: expected,
      backupPrevious: backupPrevious,
    );
  }
}
