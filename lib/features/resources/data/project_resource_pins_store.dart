import 'dart:convert';
import 'dart:io';

import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:path/path.dart' as p;

class ProjectResourcePinsStore {
  ProjectResourcePinsStore(this.storage);
  final GraphStorageRepository storage;

  String get directory => p.join(
    storage.state.vaultPath,
    storage.folders.boards,
    '.resource-views',
  );

  String path(String projectId) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(projectId)) {
      throw const FormatException('Invalid project ID.');
    }
    return p.join(directory, '$projectId.json');
  }

  Future<Set<String>> read(String projectId) async {
    if (storage.attachmentsPath.isEmpty) return {};
    final text = await storage.files.read(path(projectId));
    return text == null ? {} : _decode(text);
  }

  Set<String> _decode(String text) =>
      ((jsonDecode(text) as Map<String, dynamic>)['pinned'] as List)
          .cast<String>()
          .toSet();

  Future<Map<String, Set<String>>> all() async {
    if (storage.attachmentsPath.isEmpty ||
        await storage.files.type(directory) != FileSystemEntityType.directory) {
      return {};
    }
    return {
      for (final entry in await storage.files.list(directory))
        if (entry.type == FileSystemEntityType.file &&
            RegExp(r'^[A-Za-z0-9_-]+\.json$').hasMatch(entry.name))
          p.basenameWithoutExtension(entry.name): await read(
            p.basenameWithoutExtension(entry.name),
          ),
    };
  }

  Future<void> set(String projectId, String key, bool pinned) async {
    final target = path(projectId);
    final expected = await storage.files.read(target);
    final values = expected == null ? <String>{} : _decode(expected);
    if (pinned ? !values.add(key) : !values.remove(key)) return;
    final data = expected == null
        ? <String, dynamic>{}
        : jsonDecode(expected) as Map<String, dynamic>;
    data['pinned'] = values.toList()..sort();
    await storage.files.createDirectory(directory);
    if (!await storage.files.replace(
      target,
      jsonEncode(data),
      expected: expected,
    )) {
      throw StateError('Закрепления изменились во время сохранения.');
    }
  }

  Future<void> clear(String projectId) async {
    final target = path(projectId);
    final expected = await storage.files.read(target);
    if (expected == null || _decode(expected).isEmpty) return;
    final data = jsonDecode(expected) as Map<String, dynamic>;
    data['pinned'] = <String>[];
    if (!await storage.files.replace(
      target,
      jsonEncode(data),
      expected: expected,
    )) {
      throw StateError('Закрепления изменились во время очистки.');
    }
  }
}
