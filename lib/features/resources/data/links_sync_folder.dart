import 'dart:io';

import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class LinksSyncFolder {
  LinksSyncFolder({
    required this.files,
    required this.vaultRoot,
    required this.root,
    required this.backups,
    required this.check,
  }) {
    if (!p.isWithin(vaultRoot, root) ||
        !p.isWithin(vaultRoot, backups) ||
        p.equals(root, backups) ||
        p.isWithin(root, backups)) {
      throw const FormatException('Links folder is outside Pulse.');
    }
  }
  final VaultFiles files;
  final String vaultRoot, root, backups;
  final void Function() check;
  bool changed = false;
  String get scope => 'links:${p.canonicalize(root)}';

  Future<bool> _directory(String path, {required bool create}) async {
    if (!p.isWithin(vaultRoot, path) && !p.equals(vaultRoot, path)) {
      throw const FormatException('Folder is outside Pulse.');
    }
    var directory = vaultRoot;
    for (final part in p.split(p.relative(path, from: vaultRoot))) {
      if (part == '.') continue;
      check();
      directory = p.join(directory, part);
      final type = await files.type(directory, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        if (!create) return false;
        await files.createDirectory(directory);
      } else if (type != FileSystemEntityType.directory) {
        throw FileSystemException('Links directory is unavailable', directory);
      }
    }
    check();
    return true;
  }

  Future<({bool exists, Map<String, String> files})> read() async {
    final result = <String, String>{};
    final exists = await _directory(root, create: false);
    Future<void> visit(String directory, List<String> parents) async {
      for (final entry in await files.list(directory)) {
        check();
        if (entry.name.startsWith('.') ||
            p.posix.basename(entry.name) != entry.name ||
            p.windows.basename(entry.name) != entry.name) {
          continue;
        }
        final path = p.join(directory, entry.name);
        final segments = [...parents, entry.name];
        final type = await files.type(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await visit(path, segments);
        } else if (type == FileSystemEntityType.file &&
            p.extension(path).toLowerCase() == '.link') {
          final text = await files.read(path);
          if (text != null) result[p.posix.joinAll(segments)] = text;
        }
      }
    }

    if (exists) await visit(root, const []);
    check();
    return (exists: exists, files: result);
  }

  Future<void> write(
    String relative,
    String? content, {
    required String? expected,
  }) async {
    final segments = p.posix.split(relative);
    if (p.posix.isAbsolute(relative) ||
        p.posix.normalize(relative) != relative ||
        p.posix.extension(relative).toLowerCase() != '.link' ||
        segments.any(
          (s) =>
              s.startsWith('.') ||
              s.endsWith('.') ||
              s.endsWith(' ') ||
              p.windows.basename(s) != s ||
              RegExp(r'[<>:"\\|?*\x00-\x1f]').hasMatch(s),
        )) {
      throw const FormatException('Invalid .link path.');
    }
    final path = p.joinAll([root, ...segments]);
    final exists = await _directory(p.dirname(path), create: content != null);
    check();
    final type = exists
        ? await files.type(path, followLinks: false)
        : FileSystemEntityType.notFound;
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw FileSystemException('Link path is occupied', path);
    }
    final actual = type == FileSystemEntityType.file
        ? await files.read(path)
        : null;
    if (actual == content) return;
    if (actual != expected) {
      throw FileSystemException('Link changed during sync', path);
    }
    check();
    if (actual != null) {
      await _directory(backups, create: true);
      await files.writeNew(
        p.join(backups, '${const Uuid().v4()}.link'),
        actual,
      );
      check();
    }
    if (content == null) {
      if (await files.read(path) != expected) {
        throw FileSystemException('Link changed during sync', path);
      }
      await files.delete(path);
    } else if (actual == null) {
      await files.writeNew(path, content);
    } else if (!await files.replace(path, content, expected: expected)) {
      throw FileSystemException('Link changed during sync', path);
    }
    changed = true;
  }
}
