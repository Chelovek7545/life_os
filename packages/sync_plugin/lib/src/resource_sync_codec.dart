import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'sync_attachment.dart';

class SyncResourceFile {
  SyncResourceFile(this.id, this.fileType, this.attachment) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
        !{'image', 'table', 'video', 'other'}.contains(fileType)) {
      throw const FormatException('Invalid resource file.');
    }
  }
  final String id, fileType;
  final SyncAttachment attachment;
  String encode() => jsonEncode({
    'id': id,
    'fileType': fileType,
    'attachment': attachment.toJson(),
  });
  factory SyncResourceFile.decode(String text) {
    final map = jsonDecode(text) as Map<String, dynamic>;
    final file = SyncResourceFile(
      map['id'] as String,
      map['fileType'] as String,
      SyncAttachment.fromJson(map['attachment'] as Map<String, dynamic>),
    );
    if (file.encode() != text) {
      throw const FormatException('Noncanonical resource file.');
    }
    return file;
  }
}

class SyncResourceLink {
  SyncResourceLink(this.fileId, this.entityType, this.entityId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(fileId) ||
        entityType != 'project' ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(entityId)) {
      throw const FormatException('Invalid resource link.');
    }
  }
  final String fileId, entityType, entityId;
  String get id => sha256
      .convert(utf8.encode(jsonEncode([fileId, entityType, entityId])))
      .toString();
  String encode() => jsonEncode({
    'id': id,
    'fileId': fileId,
    'entityType': entityType,
    'entityId': entityId,
  });
  factory SyncResourceLink.decode(String text) {
    final map = jsonDecode(text) as Map<String, dynamic>;
    final link = SyncResourceLink(
      map['fileId'] as String,
      map['entityType'] as String,
      map['entityId'] as String,
    );
    if (link.encode() != text) {
      throw const FormatException('Noncanonical resource link.');
    }
    return link;
  }
}
