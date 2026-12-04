import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class SyncAttachment {
  SyncAttachment(this.name, this.digest, this.size) {
    if (!isPortableName(name) ||
        !_digest.hasMatch(digest) ||
        size < 0 ||
        size > maxBytes) {
      throw const FormatException('Invalid Canvas attachment.');
    }
  }

  static const maxBytes = 32 * 1024 * 1024;
  static const chunkBytes = 512 * 1024;
  static const canvasKey = 'syncAttachment';
  static final _digest = RegExp(r'^[0-9a-f]{64}$');
  static final _invalid = RegExp(r'[<>:"/\\|?*\x00-\x1f]');
  static final _reserved = RegExp(
    r'^(con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])(?:\.|$)',
    caseSensitive: false,
  );

  static bool isPortableName(String name) =>
      name.isNotEmpty &&
      utf8.encode(name).length <= 168 &&
      !name.startsWith('.') &&
      !name.endsWith('.') &&
      !name.endsWith(' ') &&
      !_invalid.hasMatch(name) &&
      !_reserved.hasMatch(name);

  final String name, digest;
  final int size;
  String get key => '$digest/${name.toLowerCase()}';
  static String digestOf(Uint8List bytes) => sha256.convert(bytes).toString();
  bool matches(Uint8List bytes) =>
      bytes.length == size && digestOf(bytes) == digest;
  Map<String, Object> toJson() => {
    'name': name,
    'digest': digest,
    'size': size,
  };
  factory SyncAttachment.fromJson(Map<String, dynamic> json) => SyncAttachment(
    json['name'] as String,
    json['digest'] as String,
    json['size'] as int,
  );
}

abstract interface class SyncAttachmentStore {
  Future<List<SyncAttachment>> list();
  Future<Uint8List> read(SyncAttachment entry);
  Future<void> save(SyncAttachment entry, Uint8List bytes);
}
