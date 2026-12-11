import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'markdown_sync_codec.dart';

/// A complete UTF-8 YAML .link file; metadata remains inside its original text.
class SyncLinkFile {
  const SyncLinkFile(this.path, this.text);
  final String path, text;

  static bool isPortable(String path) =>
      path.length <= 1024 &&
      p.posix.extension(path).toLowerCase() == '.link' &&
      p.posix.normalize(path) == path &&
      MarkdownSyncNote.isPortable(p.posix.setExtension(path, '.md'));

  String get id => sha256.convert(utf8.encode(path.toLowerCase())).toString();
  String encode() {
    if (!isPortable(path)) throw const FormatException('Invalid .link path.');
    return jsonEncode({'path': path, 'text': text});
  }

  factory SyncLinkFile.decode(String payload) {
    final data = jsonDecode(payload) as Map<String, dynamic>;
    final result = SyncLinkFile(data['path'] as String, data['text'] as String);
    if (result.encode() != payload) {
      throw const FormatException('Noncanonical .link file.');
    }
    return result;
  }
}
