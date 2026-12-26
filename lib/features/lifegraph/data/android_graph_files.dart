import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;

class AndroidGraphFiles extends LocalVaultFiles {
  const AndroidGraphFiles({this.languageCode});

  final String? Function()? languageCode;

  @override
  Future<void> moveFile(String previous, String next) async {
    if (!_isShared(previous) && !_isShared(next)) {
      return super.moveFile(previous, next);
    }
    final bytes = await readBytes(previous);
    await writeNewBytes(next, bytes);
    if (!listEquals(bytes, await readBytes(next)) ||
        !listEquals(bytes, await readBytes(previous))) {
      throw FileSystemException('File changed during move', previous);
    }
    await delete(previous);
  }

  @override
  Future<void> deleteEmptyDirectory(String path) async {
    if (!_isShared(path)) return super.deleteEmptyDirectory(path);
    if ((await list(path)).isNotEmpty) {
      throw FileSystemException('Directory is not empty', path);
    }
    await _invoke<void>('delete', path);
  }

  @override
  Future<void> moveDirectory(String previous, String next) async {
    if (!_isShared(previous) && !_isShared(next)) {
      return super.moveDirectory(previous, next);
    }
    if (await type(next, followLinks: false) != FileSystemEntityType.notFound ||
        p.isWithin(previous, next)) {
      throw FileSystemException('Invalid folder destination', next);
    }
    final directories = <String>[];
    final copied = <String, String>{};
    Future<void> copy(String directory) async {
      directories.add(directory);
      final destination = p.equals(previous, directory)
          ? next
          : p.join(next, p.relative(directory, from: previous));
      await createDirectory(destination);
      for (final entry in await list(directory)) {
        final source = p.join(directory, entry.name);
        if (entry.type == FileSystemEntityType.directory) {
          await copy(source);
        } else if (entry.type == FileSystemEntityType.file) {
          final target = p.join(destination, entry.name);
          await writeNewBytes(target, await readBytes(source));
          copied[source] = target;
        } else {
          throw FileSystemException('Unsupported folder entry', source);
        }
      }
    }

    await copy(previous);
    for (final file in copied.entries) {
      if (!listEquals(await readBytes(file.key), await readBytes(file.value))) {
        throw FileSystemException(
          'File changed during folder move; both copies retained',
          file.key,
        );
      }
    }
    for (final file in copied.entries) {
      if (!listEquals(await readBytes(file.key), await readBytes(file.value))) {
        throw FileSystemException('File changed during folder move', file.key);
      }
      await delete(file.key);
    }
    for (final directory in directories.reversed) {
      await deleteEmptyDirectory(directory);
    }
  }

  static const _picker = MethodChannel('pulse/graph_folder_picker');
  static const _channel = MethodChannel('pulse/graph_files');
  static const _root = '/.pulse-android-folder';

  static String displayPath(String path) {
    if (!p.isWithin(_root, path)) return path;
    final parts = p.split(p.relative(path, from: _root));
    try {
      final uri = Uri.parse(utf8.decode(base64Url.decode(parts.first)));
      final documentId = uri.pathSegments.last;
      final directory = documentId.substring(documentId.indexOf(':') + 1);
      return p.joinAll([directory, ...parts.skip(1)]);
    } on FormatException {
      return path;
    }
  }

  static Future<GraphStorageTarget?> pickFolder({String? languageCode}) async {
    final folder = await _picker.invokeMapMethod<String, String>('pickFolder', {
      'languageCode': ?languageCode,
    });
    if (folder == null) return null;
    final id = base64Url.encode(utf8.encode(folder['uri']!));
    return GraphStorageTarget(
      mode: GraphStorageMode.sharedFolder,
      localPath: p.join(_root, id),
      folderName: folder['name']!,
    );
  }

  bool _isShared(String path) => p.isWithin(_root, path);

  Future<void> copyForArchive(String path, File destination) async {
    await _invoke<void>('copyForArchive', path, {
      'destination': destination.path,
    });
  }

  Future<bool> openFile(String path) async => _isShared(path)
      ? await _invoke<bool>('open', path) ?? false
      : await _channel.invokeMethod<bool>('openLocal', {'path': path}) ?? false;

  Future<T?> _invoke<T>(
    String method,
    String path, [
    Map<String, Object?>? arguments,
  ]) async {
    final parts = p.split(p.relative(path, from: _root));
    try {
      return await _channel.invokeMethod<T>(method, {
        'tree': utf8.decode(base64Url.decode(parts.first)),
        'parts': parts.sublist(1),
        'languageCode': ?languageCode?.call(),
        ...?arguments,
      });
    } on PlatformException catch (error) {
      throw FileSystemException(error.message ?? error.code, path);
    }
  }

  FileSystemEntityType _type(String? value) => switch (value) {
    'file' => FileSystemEntityType.file,
    'directory' => FileSystemEntityType.directory,
    _ => FileSystemEntityType.notFound,
  };

  @override
  Future<FileSystemEntityType> type(
    String path, {
    bool followLinks = true,
  }) async => _isShared(path)
      ? _type(await _invoke<String>('type', path))
      : super.type(path, followLinks: followLinks);

  @override
  Future<List<VaultEntry>> list(String path) async {
    if (!_isShared(path)) return super.list(path);
    final entries = await _invoke<List<Object?>>('list', path);
    return [
      for (final entry in entries!.cast<Map<Object?, Object?>>())
        (
          name: entry['name']! as String,
          type: _type(entry['type'] as String?),
          modifiedAt: DateTime.fromMillisecondsSinceEpoch(
            entry['modifiedAt']! as int,
          ),
        ),
    ];
  }

  @override
  Future<String?> read(String path) =>
      _isShared(path) ? _invoke<String>('read', path) : super.read(path);

  @override
  Future<Uint8List> readBytes(String path, {int? limit}) async =>
      _isShared(path)
      ? (await _invoke<Uint8List>('readBytes', path, {'limit': ?limit}))!
      : super.readBytes(path, limit: limit);

  @override
  Future<void> writeNewBytes(String path, Uint8List bytes) => _isShared(path)
      ? _invoke<void>('writeNewBytes', path, {'bytes': bytes})
      : super.writeNewBytes(path, bytes);

  @override
  Future<void> createDirectory(String path) => _isShared(path)
      ? _invoke<void>('createDirectory', path)
      : super.createDirectory(path);

  @override
  Future<void> writeNew(String path, String content) => _isShared(path)
      ? _invoke<void>('writeNew', path, {'content': content})
      : super.writeNew(path, content);

  @override
  Future<bool> replace(
    String path,
    String content, {
    required String? expected,
  }) async => _isShared(path)
      ? (await _invoke<bool>('replace', path, {
          'content': content,
          'expected': expected,
        }))!
      : super.replace(path, content, expected: expected);

  @override
  Future<void> delete(String path) =>
      _isShared(path) ? _invoke<void>('delete', path) : super.delete(path);

  @override
  Future<String> canonicalPath(String path) async =>
      _isShared(path) ? p.normalize(path) : super.canonicalPath(path);

  @override
  Stream<FileSystemEvent> watch(String path) =>
      _isShared(path) ? const Stream.empty() : super.watch(path);
}
