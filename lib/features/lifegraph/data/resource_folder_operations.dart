part of 'graph_storage_repository.dart';

extension _ResourceFolderOperations on GraphStorageRepository {
  Future<String> _manageResourceFolder(
    ResourceFolderKind kind,
    String path,
    String? name,
  ) {
    _check();
    final epoch = _rootEpoch;
    final root = switch (kind) {
      ResourceFolderKind.notes => graphMarkdownState.vaultPath,
      ResourceFolderKind.links => _links.linksState.rootPath,
      ResourceFolderKind.attachments => attachmentsPath,
    };
    final operation = _attachmentOperations.then((_) async {
      final directoryFiles = files;
      if (directoryFiles is! VaultDirectoryFiles) {
        throw UnsupportedError(
          'Папки этого хранилища доступны только для чтения.',
        );
      }
      final directoryOps = directoryFiles as VaultDirectoryFiles;
      if (epoch != _rootEpoch ||
          root.isEmpty ||
          !p.isWithin(root, path) ||
          await files.type(path, followLinks: false) !=
              FileSystemEntityType.directory) {
        throw ArgumentError(
          'Папка находится вне выбранного каталога или недоступна.',
        );
      }
      final vault = state.vaultPath;
      final canonicalRoot = await files.canonicalPath(root);
      final canonical = await files.canonicalPath(path);
      if (!p.isWithin(await files.canonicalPath(vault), canonical) ||
          !p.isWithin(canonicalRoot, canonical)) {
        throw ArgumentError('Папка вне хранилища Pulse.');
      }
      final protected = [
        attachmentsPath,
        _links.linksState.rootPath,
        graphMarkdownState.vaultPath,
        p.join(vault, folders.boards),
        p.join(vault, folders.backups),
      ];
      if (protected.any(
        (value) =>
            value.isNotEmpty &&
            (p.equals(path, value) || p.isWithin(path, value)),
      )) {
        throw ArgumentError(
          'Служебные каталоги нельзя переименовывать или удалять.',
        );
      }
      if (name != null &&
          (name.trim().isEmpty ||
              name == '.' ||
              name == '..' ||
              name.endsWith('.') ||
              name.endsWith(' ') ||
              p.basename(name) != name ||
              RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name))) {
        throw ArgumentError('Недопустимое имя папки.');
      }
      final next = name == null
          ? p.join(
              vault,
              folders.backups,
              'ResourceFolders',
              '.${const Uuid().v4()}',
              p.basename(path),
            )
          : p.join(p.dirname(path), name);
      if (p.equals(path, next)) return path;
      if (await files.type(next, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const MarkdownNoteNameConflict();
      }
      if (name == null) {
        await files.createDirectory(p.dirname(next));
        if (!p.isWithin(
          await files.canonicalPath(vault),
          await files.canonicalPath(p.dirname(next)),
        )) {
          throw ArgumentError('Папка резервных копий вне Pulse.');
        }
      }
      await beforeFolderChange?.call();
      await _renames;
      await _links.flush();
      // Check reachable children before a backend copies or relocates the tree.
      Future<void> validateTree(String directory) async {
        for (final entry in await files.list(directory)) {
          final child = p.join(directory, entry.name);
          if (!p.isWithin(canonical, await files.canonicalPath(child)) ||
              await files.type(child, followLinks: false) != entry.type) {
            throw ArgumentError('Папка содержит внешнюю ссылку.');
          }
          if (entry.type == FileSystemEntityType.directory) {
            await validateTree(child);
          }
        }
      }

      await validateTree(path);
      final owners = {?_active, ?obsidian};
      for (final owner in owners) {
        await owner.suspendFolderWatching();
      }
      await _links.suspendFolderWatching();
      final remappedOwners = <ObsidianVault>{};
      try {
        await directoryOps.moveDirectory(path, next);
        try {
          if (name != null) {
            final processed = <String>{};
            for (final owner in {?_active, ?obsidian}) {
              await owner.remapNoteReferences(
                path,
                next,
                processedMarkdownPaths: processed,
              );
              remappedOwners.add(owner);
            }
            await onNoteRenamed?.call(path, next);
            await onResourceFolderMoved?.call(path, next);
            await _links.remapNote(path, next, graphMarkdownState.vaultPath);
          }
        } catch (_) {
          // A failed reference update restores the physical tree and redirects.
          await directoryOps.moveDirectory(next, path);
          final processed = <String>{};
          for (final owner in {?_active, ?obsidian}) {
            await owner.remapNoteReferences(
              next,
              path,
              processedMarkdownPaths: processed,
              remapMarkdown: remappedOwners.contains(owner),
            );
          }
          await onNoteRenamed?.call(next, path);
          try {
            await onResourceFolderMoved?.call(next, path);
          } catch (_) {
            /* Original update may have failed before writing. */
          }
          rethrow;
        }
      } finally {
        for (final owner in owners) {
          await owner.resumeFolderWatching();
        }
        await _links.resumeFolderWatching();
        if (!_attachmentChanges.isClosed) _attachmentChanges.add(null);
      }
      return next;
    });
    _attachmentOperations = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }
}
