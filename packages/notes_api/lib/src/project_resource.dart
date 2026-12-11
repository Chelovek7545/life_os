import 'dart:typed_data';

enum ResourceFileType { table, image, video, other }

enum ResourceKind { file, note, canvas, link }

class ResourceLink {
  const ResourceLink({
    required this.entityId,
    required this.entityType,
    required this.fileType,
    required this.filePath,
  });

  final String entityId;
  final String entityType;
  final ResourceFileType fileType;
  final String filePath;
}

class ProjectResource {
  const ProjectResource({
    required this.id,
    required this.kind,
    required this.title,
    required this.path,
    this.fileType = ResourceFileType.other,
    this.projectIds = const [],
    this.available = true,
    this.linked = false,
    this.tags = const [],
    this.modifiedAt,
    this.previewText,
    this.canvasPreview,
    this.externalUrl,
  });

  final String id;
  final ResourceKind kind;
  final String title;
  final String path;
  final ResourceFileType fileType;
  final List<String> projectIds;
  final bool available;
  final bool linked;
  final List<String> tags;
  final DateTime? modifiedAt;
  final String? previewText;
  final Map<String, dynamic>? canvasPreview;
  final String? externalUrl;
  String get key => '${kind.name}:$id';
}

abstract interface class ProjectResourcesApi {
  Stream<void> watchResources();
  Future<List<ProjectResource>> resourcesForProject(String projectId);
  Future<List<ProjectResource>> availableResources();
  Future<void> attachResource(String projectId, ProjectResource resource);
  Future<void> detachResource(String projectId, ProjectResource resource);
  Future<ProjectResource> importResource(
    String projectId,
    String name,
    Uint8List bytes, {
    String? originalPath,
  });
  Future<ProjectResource> copyResource(
    String projectId,
    ProjectResource resource,
  );
  Future<ProjectResource> createProjectCanvas(String projectId);
  Future<ProjectResource> createProjectNote(String projectId, String title);
  Future<Set<String>> pinnedResourceIds(String projectId);
  Future<void> setResourcePinned(
    String projectId,
    ProjectResource resource,
    bool pinned,
  );
  Future<void> extendProjectCanvas(String projectId, String canvasId);
}
