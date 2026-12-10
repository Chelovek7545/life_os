import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'sync_attachment.dart';
import 'markdown_sync_codec.dart';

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

class SyncResourcePin {
  SyncResourcePin(this.projectId, this.kind, this.resourceId) {
    final identifier = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
    if (!identifier.hasMatch(projectId) ||
        !{'file', 'note', 'canvas'}.contains(kind) ||
        (kind == 'note'
            ? !MarkdownSyncNote.isPortable(resourceId)
            : !identifier.hasMatch(resourceId))) {
      throw const FormatException('Invalid resource pin.');
    }
  }
  final String projectId, kind, resourceId;
  String get id => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            projectId,
            kind,
            kind == 'note' ? resourceId.toLowerCase() : resourceId,
          ]),
        ),
      )
      .toString();
  String encode() => jsonEncode({
    'id': id,
    'projectId': projectId,
    'kind': kind,
    'resourceId': resourceId,
  });
  factory SyncResourcePin.decode(String text) {
    final map = jsonDecode(text) as Map<String, dynamic>;
    final result = SyncResourcePin(
      map['projectId'] as String,
      map['kind'] as String,
      map['resourceId'] as String,
    );
    if (result.encode() != text) {
      throw const FormatException('Noncanonical resource pin.');
    }
    return result;
  }
}
