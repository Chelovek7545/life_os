part of 'graph_storage_repository.dart';

const _trashMetadataName = '.pulse-trash.json';
final _trashEntryName = RegExp(
  r'^\.[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
);

typedef _TrashRecord = ({TrashedCanvasAttachment item, String path});

extension _ResourceTrashOperations on GraphStorageRepository {
  Future<T> _withResourceTrash<T>(Future<T> Function() action) =>
      withSyncStorage(() {
        final operation = _attachmentOperations.then((_) => action());
        _attachmentOperations = operation.then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {},
        );
        return operation;
      });

  Future<bool> _trashDirectory(
    String boundary,
    String directory, {
    required bool create,
  }) async {
    if (!p.equals(boundary, directory) && !p.isWithin(boundary, directory)) {
      throw ArgumentError('Каталог находится вне выбранного хранилища.');
    }
    var existing = directory;
    var type = await files.type(existing, followLinks: false);
    while (create &&
        type == FileSystemEntityType.notFound &&
        !p.equals(existing, boundary)) {
      existing = p.dirname(existing);
      type = await files.type(existing, followLinks: false);
    }
    if (!create && type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.directory) {
      throw StateError('Каталог недоступен.');
    }
    final canonicalBoundary = await files.canonicalPath(boundary);
    final canonical = await files.canonicalPath(existing);
    if (!p.equals(canonicalBoundary, canonical) &&
        !p.isWithin(canonicalBoundary, canonical)) {
      throw ArgumentError('Каталог находится вне выбранного хранилища.');
    }
    if (!p.equals(existing, directory)) {
      await files.createDirectory(directory);
      return _trashDirectory(boundary, directory, create: false);
    }
    return true;
  }

  Future<String?> _resourceTrashRoot({bool create = false}) async {
    final vault = state.vaultPath;
    final attachments = attachmentsPath;
    if (vault.isEmpty || attachments.isEmpty) return null;
    final trash = p.normalize(
      p.join(vault, folders.backups, 'DeletedResources'),
    );
    if (p.equals(attachments, trash) || p.isWithin(attachments, trash)) {
      throw ArgumentError('Корзина находится внутри каталога вложений.');
    }
    if (!await _trashDirectory(vault, trash, create: create)) return null;
    if (await files.type(attachments) == FileSystemEntityType.directory) {
      final canonicalAttachments = await files.canonicalPath(attachments);
      final canonicalTrash = await files.canonicalPath(trash);
      if (p.equals(canonicalAttachments, canonicalTrash) ||
          p.isWithin(canonicalAttachments, canonicalTrash)) {
        throw ArgumentError('Корзина находится внутри каталога вложений.');
      }
    }
    return trash;
  }

  Future<String> _trashAttachment(CanvasAttachment file) async {
    final root = attachmentsPath;
    final source = file.linked ? file.libraryPath : file.path;
    final mover = files;
    if (root.isEmpty || source == null || !p.isWithin(root, source)) {
      throw ArgumentError('Файл вне каталога вложений.');
    }
    if (mover is! VaultFileMove) {
      throw UnsupportedError('Хранилище не поддерживает перемещение файлов.');
    }
    await _validateAttachmentDirectory(root, p.dirname(source));
    if (await files.type(source, followLinks: false) !=
        FileSystemEntityType.file) {
      throw StateError('Вложение недоступно.');
    }
    final name = p.basename(source);
    if (file.linked) {
      final content = await files.read(source);
      if (content == null ||
          !name.startsWith(GraphStorageRepository._attachmentLinkPrefix)) {
        throw StateError('Ссылка на вложение недоступна.');
      }
      final current = _readAttachmentLink(content, p.dirname(source));
      if (!p.equals(current.path, file.path) || current.name != file.name) {
        throw StateError('Ссылка изменилась. Обновите библиотеку.');
      }
    } else if (name.startsWith('.pulse-')) {
      throw ArgumentError('Служебный файл нельзя удалить.');
    }
    final trash = (await _resourceTrashRoot(create: true))!;
    final directory = p.join(trash, '.${const Uuid().v4()}');
    await _trashDirectory(trash, directory, create: true);
    await files.writeNew(
      p.join(directory, _trashMetadataName),
      jsonEncode({
        'originalPath': p.split(p.relative(source, from: root)),
        'name': file.name,
        'deletedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    final destination = p.join(directory, name);
    await (mover as VaultFileMove).moveFile(source, destination);
    if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
    return destination;
  }

  Future<Map<String, dynamic>> _readTrashMetadata(String path) async {
    if (await files.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return {};
    }
    try {
      final content = await files.read(path);
      final value = content == null ? null : jsonDecode(content);
      return value is Map<String, dynamic> ? value : {};
    } on FormatException {
      return {};
    }
  }

  Future<String?> _trashPayload(String trash, String directory) async {
    if (!p.equals(p.dirname(directory), trash) ||
        !_trashEntryName.hasMatch(p.basename(directory)) ||
        !await _trashDirectory(trash, directory, create: false)) {
      return null;
    }
    final payload = (await files.list(directory))
        .where(
          (entry) =>
              entry.type == FileSystemEntityType.file &&
              entry.name != _trashMetadataName,
        )
        .singleOrNull;
    if (payload == null) return null;
    final path = p.join(directory, payload.name);
    if (await files.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    return path;
  }

  Future<bool> _hasTrashedAttachments() async {
    _check();
    final trash = await _resourceTrashRoot();
    if (trash == null) return false;
    for (final entry in await files.list(trash)) {
      if (entry.type == FileSystemEntityType.directory &&
          await _trashPayload(trash, p.join(trash, entry.name)) != null) {
        return true;
      }
    }
    return false;
  }

  Future<_TrashRecord?> _readTrashRecord(String trash, String directory) async {
    final path = await _trashPayload(trash, directory);
    if (path == null) return null;
    final basename = p.basename(path);
    final metadata = await _readTrashMetadata(
      p.join(directory, _trashMetadataName),
    );
    final original = metadata['originalPath'];
    final parts = original is List && original.every((part) => part is String)
        ? original.cast<String>()
        : const <String>[];
    final safePath =
        parts.isNotEmpty &&
        parts.last == basename &&
        parts.every(
          (part) =>
              part.isNotEmpty &&
              part != '.' &&
              part != '..' &&
              !RegExp(r'[/\\:\x00-\x1f]').hasMatch(part),
        );
    final linked = basename.startsWith(
      GraphStorageRepository._attachmentLinkPrefix,
    );
    final name =
        metadata['name'] ??
        (linked ? (await _readTrashMetadata(path))['name'] : null);
    final deleted = metadata['deletedAt'];
    return (
      path: path,
      item: TrashedCanvasAttachment(
        id: directory,
        name: name is String && name.isNotEmpty ? name : basename,
        linked: linked,
        originalRelativePath: safePath ? p.joinAll(parts) : null,
        deletedAt: deleted is String ? DateTime.tryParse(deleted) : null,
      ),
    );
  }

  Future<List<TrashedCanvasAttachment>> _listTrashedAttachments() async {
    final trash = await _resourceTrashRoot();
    if (trash == null) return [];
    final result = <TrashedCanvasAttachment>[
      for (final entry in await files.list(trash))
        if (entry.type == FileSystemEntityType.directory)
          if (await _readTrashRecord(trash, p.join(trash, entry.name))
              case final record?)
            record.item,
    ];
    result.sort((left, right) {
      final newestFirst = (right.deletedAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(left.deletedAt?.millisecondsSinceEpoch ?? 0);
      return newestFirst == 0 ? left.name.compareTo(right.name) : newestFirst;
    });
    return result;
  }

  Future<_TrashRecord> _requireTrashRecord(String id, String? trash) async {
    final record = trash == null ? null : await _readTrashRecord(trash, id);
    if (record == null) throw StateError('Файл в корзине недоступен.');
    return record;
  }

  Future<void> _restoreTrashedAttachment(String id) async {
    final record = await _requireTrashRecord(id, await _resourceTrashRoot());
    final mover = files;
    if (mover is! VaultFileMove) {
      throw UnsupportedError('Хранилище не поддерживает перемещение файлов.');
    }
    final root = attachmentsPath;
    await _trashDirectory(state.vaultPath, root, create: true);
    final target = p.join(
      root,
      record.item.originalRelativePath ?? p.basename(record.path),
    );
    await _trashDirectory(root, p.dirname(target), create: true);
    if (await files.type(target, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const MarkdownNoteNameConflict();
    }
    await (mover as VaultFileMove).moveFile(record.path, target);
    if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
    await _cleanTrashDirectory(id);
  }

  Future<void> _purgeTrashedAttachments(Set<String> ids) async {
    if (ids.isEmpty) return;
    final trash = await _resourceTrashRoot();
    final records = [
      for (final id in ids) await _requireTrashRecord(id, trash),
    ];
    var changed = false;
    try {
      for (final record in records) {
        await files.delete(record.path);
        changed = true;
        await _cleanTrashDirectory(record.item.id);
      }
    } finally {
      if (changed && !_attachmentChanges.isClosed) _attachmentChanges.add(null);
    }
  }

  Future<void> _cleanTrashDirectory(String directory) async {
    try {
      final metadata = p.join(directory, _trashMetadataName);
      if (await files.type(metadata, followLinks: false) ==
          FileSystemEntityType.file) {
        await files.delete(metadata);
      }
      final directoryFiles = files;
      if (directoryFiles is VaultDirectoryFiles) {
        await (directoryFiles as VaultDirectoryFiles).deleteEmptyDirectory(
          directory,
        );
      }
    } on Exception {
      // The payload is gone. An empty directory is ignored when listing trash.
    }
  }
}
