import 'dart:typed_data';

enum CanvasAttachmentKind { image, spreadsheet, unsupported }

CanvasAttachmentKind? canvasAttachmentKind(String name) {
  final value = name.toLowerCase();
  if (['.png', '.jpg', '.jpeg', '.gif', '.webp', '.bmp'].any(value.endsWith)) {
    return CanvasAttachmentKind.image;
  }
  if (value.endsWith('.xlsx') ||
      value.endsWith('.xls') ||
      value.endsWith('.csv')) {
    return CanvasAttachmentKind.spreadsheet;
  }
  return null;
}

class CanvasAttachment {
  const CanvasAttachment({
    required this.path,
    required this.name,
    required this.kind,
    required this.modifiedAt,
    this.linked = false,
  });

  final String path;
  final String name;
  final CanvasAttachmentKind kind;
  final DateTime modifiedAt;
  final bool linked;
}

abstract interface class CanvasAttachmentsApi {
  String get attachmentsPath;
  Future<List<CanvasAttachment>> listAttachments();
  Stream<void> watchAttachments();
  Future<CanvasAttachment> importAttachment(String name, Uint8List bytes);
  Future<CanvasAttachment> linkAttachment(String name, String path);
  Future<Uint8List> readAttachment(String path);
}
