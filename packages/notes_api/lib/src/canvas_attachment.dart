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
    this.directory,
    this.libraryPath,
  });

  final String path;
  final String name;
  final CanvasAttachmentKind kind;
  final DateTime modifiedAt;
  final bool linked;

  /// Library location, including for references to files outside the library.
  final String? directory;

  /// Metadata path for an external reference, otherwise the physical file path.
  final String? libraryPath;
}

class CanvasAttachmentLibrary {
  const CanvasAttachmentLibrary({
    required this.files,
    required this.directories,
  });
  final List<CanvasAttachment> files;
  final List<String> directories;
}

/// Optional folder support; existing attachment providers remain compatible.
abstract interface class CanvasAttachmentFoldersApi {
  Future<CanvasAttachmentLibrary> readAttachmentLibrary();
  Future<String> createAttachmentFolder(String parent, String name);
  Future<CanvasAttachment> importAttachmentToFolder(
    String directory,
    String name,
    Uint8List bytes,
  );
}

abstract interface class CanvasAttachmentMoveApi {
  Future<CanvasAttachment> moveAttachment(
    CanvasAttachment file,
    String directory,
  );
}

enum ResourceFolderKind { notes, links, attachments }

abstract interface class ResourceFolderManagementApi {
  Future<String> renameResourceFolder(
    ResourceFolderKind kind,
    String path,
    String name,
  );

  /// Removes the folder from its collection, retaining a recovery copy in Backups.
  Future<String> deleteResourceFolder(ResourceFolderKind kind, String path);
}

abstract interface class CanvasAttachmentsApi {
  String get attachmentsPath;
  Future<List<CanvasAttachment>> listAttachments();
  Stream<void> watchAttachments();
  Future<CanvasAttachment> importAttachment(String name, Uint8List bytes);
  Future<CanvasAttachment> linkAttachment(String name, String path);
  Future<Uint8List> readAttachment(String path);
}
