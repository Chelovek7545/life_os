import 'dart:io';
import 'dart:typed_data';

import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:path/path.dart' as p;
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:sync_plugin/sync_logic.dart';

class SyncCanvasAttachments implements SyncAttachmentStore {
  SyncCanvasAttachments(this.storage) : root = storage.attachmentsPath;

  final GraphStorageRepository storage;
  final String root;
  static const _readLimit = SyncAttachment.maxBytes + 1;
  final _linkedPaths = <String, String>{};
  final _localPaths = <String, String>{};
  Future<Set<String>>? _registeredLinks;
  static final _alias = RegExp(r'^(.*) \[pulse-([0-9a-f]{64})\]$');

  void _checkFolder() {
    if (root.isEmpty || root != storage.attachmentsPath) {
      throw const LocalSyncException(
        'Папка вложений Canvas недоступна или изменилась.',
      );
    }
  }

  String _aliasName(SyncAttachment entry) =>
      '${p.basenameWithoutExtension(entry.name)} '
      '[pulse-${entry.digest}]${p.extension(entry.name)}';

  Future<SyncAttachment?> describePath(
    String path, {
    bool linked = false,
    bool strict = false,
  }) async {
    if (root.isEmpty) return null;
    _checkFolder();
    if (linked) {
      final registered = await (_registeredLinks ??= storage
          .listAttachments()
          .then(
            (files) => {
              for (final file in files)
                if (file.linked) file.path,
            },
          ));
      if (!registered.contains(path) ||
          !p.isAbsolute(path) ||
          await FileSystemEntity.type(path, followLinks: false) !=
              FileSystemEntityType.file) {
        return null;
      }
    } else if (!p.isWithin(root, path) ||
        await storage.files.type(root, followLinks: false) !=
            FileSystemEntityType.directory ||
        await storage.files.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
      return null;
    }
    if (!linked &&
        !p.isWithin(
          await storage.files.canonicalPath(root),
          await storage.files.canonicalPath(path),
        )) {
      return null;
    }
    final actualName = p.basename(path);
    final alias = linked
        ? null
        : _alias.firstMatch(p.basenameWithoutExtension(actualName));
    if (alias == null && !SyncAttachment.isPortableName(actualName)) {
      if (!strict) return null;
      throw LocalSyncException(
        'Имя вложения «$actualName» нельзя передать на другое устройство.',
      );
    }
    final bytes = linked
        ? await _readLinked(path)
        : await storage.readAttachment(path, limit: _readLimit);
    if (bytes.length > SyncAttachment.maxBytes) {
      if (!strict) return null;
      throw LocalSyncException(
        'Вложение «$actualName» превышает лимит в 32 МиБ.',
      );
    }
    final digest = SyncAttachment.digestOf(bytes);
    final name = alias?[2] == digest
        ? '${alias![1]}${p.extension(actualName)}'
        : actualName;
    if (!SyncAttachment.isPortableName(name)) {
      if (!strict) return null;
      throw LocalSyncException(
        'Имя вложения «$actualName» нельзя передать на другое устройство.',
      );
    }
    final entry = SyncAttachment(name, digest, bytes.length);
    if (linked) {
      _linkedPaths[entry.key] = path;
    } else {
      _localPaths[entry.key] = path;
    }
    return entry;
  }

  Future<Uint8List> _readLinked(String path) =>
      const LocalVaultFiles().readBytes(path, limit: _readLimit);

  @override
  Future<List<SyncAttachment>> list() => storage.withSyncStorage(() async {
    if (root.isEmpty) return [];
    _checkFolder();
    final entries = <String, SyncAttachment>{};
    final files = await storage.listAttachments();
    _registeredLinks = Future.value({
      for (final file in files)
        if (file.linked) file.path,
    });
    for (final file in files) {
      final entry = await describePath(
        file.path,
        linked: file.linked,
        strict: true,
      );
      if (entry != null) entries[entry.key] = entry;
    }
    return entries.values.toList();
  });

  // Use the original name if available, or a content-specific copy instead of
  // overwriting a different local file with the same name.
  Future<String> localPath(SyncAttachment entry) async {
    _checkFolder();
    final existing = _localPaths[entry.key];
    if (existing != null &&
        (await describePath(existing))?.digest == entry.digest) {
      return existing;
    }
    final original = p.join(root, entry.name);
    final alias = p.join(root, _aliasName(entry));
    if ((await describePath(alias))?.digest == entry.digest) return alias;
    final type = await storage.files.type(original, followLinks: false);
    return type == FileSystemEntityType.notFound ||
            (await describePath(original))?.digest == entry.digest
        ? original
        : alias;
  }

  @override
  Future<Uint8List> read(SyncAttachment entry) =>
      storage.withSyncStorage(() async {
        _checkFolder();
        final linked = _linkedPaths[entry.key];
        final bytes =
            linked != null &&
                await FileSystemEntity.type(linked, followLinks: false) ==
                    FileSystemEntityType.file
            ? await _readLinked(linked)
            : await storage.readAttachment(
                await localPath(entry),
                limit: _readLimit,
              );
        if (!entry.matches(bytes)) {
          throw const LocalSyncException(
            'Вложение изменилось во время синхронизации.',
          );
        }
        return bytes;
      });

  @override
  Future<void> save(SyncAttachment entry, Uint8List bytes) =>
      storage.withSyncStorage(() async {
        if (!entry.matches(bytes)) {
          throw const FormatException('Attachment checksum mismatch.');
        }
        final path = await localPath(entry);
        if ((await describePath(path))?.digest == entry.digest) return;
        await storage.importAttachment(
          p.basename(path),
          bytes,
          exactName: true,
        );
      });
}
