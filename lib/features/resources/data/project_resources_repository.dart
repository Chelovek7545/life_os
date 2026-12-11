import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:graph_api/graph_api.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:life_os/core/utils/canvas_attachment_codec.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:lifegraph_plugin/canvas_document.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:plugin_runtime/plugin_runtime.dart';

import 'resource_links_store.dart';
import 'project_resource_pins_store.dart';

class ProjectResourcesRepository implements ProjectResourcesApi, AppPlugin {
  ProjectResourcesRepository({
    required this.links,
    required this.storage,
    required this.pulse,
  });

  final ResourceLinksStore links;
  final GraphStorageRepository storage;
  final PulseScreenViewModel Function() pulse;
  final _changes = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Future<void> _operations = Future.value();
  bool _accepting = false;
  String? _scope;
  final _properties = NotePropertiesIndex();
  bool _cleanupQueued = false;
  bool _hasCleanupJobs = false;

  @override
  String get id => 'project.resources';
  @override
  Set<String> get dependencies => {'graph.storage', 'lifegraph.screen'};

  @override
  Future<void> start() async {
    _accepting = true;
    void changed(dynamic _) {
      if (_accepting && !_changes.isClosed) _changes.add(null);
    }

    _subscriptions.add(links.watch().listen(changed));
    _subscriptions.add(
      storage.watch().listen((state) {
        changed(state);
        if (_accepting) {
          unawaited(
            _enqueue(() async {}).catchError((Object error, StackTrace stack) {
              if (!_changes.isClosed) _changes.addError(error, stack);
            }),
          );
        }
        _scheduleCleanup();
      }),
    );
    _subscriptions.add(storage.watchAttachments().listen(changed));
    _subscriptions.add(storage.watchLinks().listen(changed));
    try {
      await storage.refreshLinks();
    } catch (_) {
      // An unavailable Links folder must not stop projects or the rest of Library.
    }
    _subscriptions.add(pulse().canvasesStream.listen(changed));
    _subscriptions.add(
      links.watchCleanup().listen((jobs) {
        _hasCleanupJobs = jobs.isNotEmpty;
        _scheduleCleanup();
      }),
    );
  }

  void _scheduleCleanup() {
    if (!_accepting || !_hasCleanupJobs || _cleanupQueued) return;
    _cleanupQueued = true;
    unawaited(
      _enqueue(_cleanup)
          .catchError((Object error, StackTrace stack) {
            if (!_changes.isClosed) _changes.addError(error, stack);
          })
          .whenComplete(() => _cleanupQueued = false),
    );
  }

  @override
  Future<void> stop() async {
    _accepting = false;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _operations;
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    if (!_accepting) return Future.error(StateError('Ресурсы закрыты.'));
    final result = _operations.then((_) async {
      if (storage.attachmentsPath.isNotEmpty) await _activateScope();
      return action();
    });
    _operations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> flush() async => _operations;

  Future<T> withResourceSync<T>(Future<T> Function() action) =>
      _enqueue(() async {
        final result = await action();
        _changes.add(null);
        return result;
      });

  Future<void> reconcileLocal() => _enqueue(() async {
    if (storage.attachmentsPath.isEmpty) return;
    await _activateScope();
    await _cleanup();
  });

  @override
  Stream<void> watchResources() => _changes.stream;

  ResourceFileType fileType(String path) {
    final extension = p.extension(path).toLowerCase();
    if (canvasAttachmentKind(path) == CanvasAttachmentKind.image) {
      return ResourceFileType.image;
    }
    if (canvasAttachmentKind(path) == CanvasAttachmentKind.spreadsheet) {
      return ResourceFileType.table;
    }
    return {'.mp4', '.webm', '.mov', '.mkv', '.avi', '.m4v'}.contains(extension)
        ? ResourceFileType.video
        : ResourceFileType.other;
  }

  Future<void> _activateScope() async {
    final active = links.scope;
    final previous = _scope;
    if (previous != null && previous != active) await links.rebase(previous);
    _scope = active;
  }

  Future<List<ProjectResource>> _available() async {
    if (storage.attachmentsPath.isEmpty) return [];
    await _activateScope();
    final attachments = await storage.listAttachments();
    final modified = {
      for (final item in attachments)
        links.storedPath(item.path): item.modifiedAt,
    };
    final registered = await links.files();
    final allLinks = await links.links();
    _properties.replace(storage.graphMarkdownState.notes);
    final items = <ProjectResource>[
      for (final link in storage.linksState.links)
        if (link.metadata case final data?)
          ProjectResource(
            id: data.id.isEmpty ? 'link:${link.relativePath}' : data.id,
            kind: ResourceKind.link,
            title: data.title,
            path: link.path,
            externalUrl: data.url,
            projectIds: data.projects,
            tags: data.tags,
            modifiedAt: link.modifiedAt,
            previewText: data.description,
          ),
      for (final file in registered)
        ProjectResource(
          id: file.id,
          kind: ResourceKind.file,
          title: p.basename(links.resolvePath(file.localPath)),
          path: links.resolvePath(file.localPath),
          fileType: links.type(file.fileType),
          projectIds: [
            for (final link in allLinks)
              if (link.entityType == 'project' &&
                  link.filePath == file.localPath)
                link.entityId,
          ],
          available:
              await storage.files.type(links.resolvePath(file.localPath)) ==
              FileSystemEntityType.file,
          linked: !p.isWithin(links.scope, links.resolvePath(file.localPath)),
          modifiedAt: modified[file.localPath],
        ),
      for (final attachment in attachments)
        if (!registered.any(
          (file) => file.localPath == links.storedPath(attachment.path),
        ))
          ProjectResource(
            id: 'unregistered:${attachment.path}',
            kind: ResourceKind.file,
            title: attachment.name,
            path: attachment.path,
            fileType: fileType(attachment.path),
            linked: attachment.linked,
            modifiedAt: attachment.modifiedAt,
          ),
      for (final note in storage.graphMarkdownState.notes)
        ProjectResource(
          id: note.absolutePath,
          kind: ResourceKind.note,
          title: note.title,
          path: note.absolutePath,
          projectIds: _properties.properties(note).projects,
          tags: _properties.properties(note).tags,
          modifiedAt: note.modifiedAt,
          previewText: _properties.properties(note).body,
        ),
      for (final canvas in pulse().canvases)
        ProjectResource(
          id: canvas.id,
          kind: ResourceKind.canvas,
          title: canvas.title,
          path: (await storage.openCatalogCanvas(canvas.id)).path,
          projectIds: canvas.projectIds,
          modifiedAt: canvas.updatedAt,
          canvasPreview: canvas.preview.data,
        ),
    ];
    items.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return items;
  }

  @override
  Future<List<ProjectResource>> availableResources() => _enqueue(_available);

  @override
  Future<List<ProjectResource>> resourcesForProject(String projectId) =>
      _enqueue(
        () async => (await _available())
            .where((resource) => resource.projectIds.contains(projectId))
            .toList(),
      );

  Future<void> _setMembership(
    String projectId,
    ProjectResource item,
    bool attach,
  ) async {
    if (attach) await links.checkProject(projectId);
    if (item.kind == ResourceKind.file) {
      final file = attach && item.id.startsWith('unregistered:')
          ? await links.register(item.path, item.fileType)
          : await links.file(item.id);
      if (file == null) throw StateError('Файл больше недоступен.');
      if (attach) {
        await links.attach(projectId, file);
      } else {
        await links.detach(projectId, file.localPath);
      }
    } else if (item.kind == ResourceKind.link) {
      final link = storage.linksState.links
          .where((e) => p.equals(e.path, item.path))
          .firstOrNull;
      if (link?.metadata == null) throw StateError('Link is unavailable.');
      final ids = {...link!.metadata!.projects};
      if (attach) {
        ids.add(projectId);
      } else {
        ids.remove(projectId);
      }
      await storage.updateLink(
        link,
        link.metadata!.copyWith(projects: ids.toList()),
      );
    } else if (item.kind == ResourceKind.note) {
      if (!storage.graphMarkdownState.notes.any(
        (note) => p.equals(note.absolutePath, item.path),
      )) {
        throw StateError('Заметка больше недоступна в папке Notes.');
      }
      await storage.setNoteProject(item.path, projectId, attach);
    } else {
      if (!pulse().canvases.any((canvas) => canvas.id == item.id)) {
        throw StateError('Канвас больше недоступен.');
      }
      await pulse().editCanvasDocument(item.id, (document, _) {
        final metadata = Map<String, dynamic>.from(
          document['pulse'] as Map? ?? {},
        );
        final ids = (metadata['projects'] as List? ?? [])
            .whereType<String>()
            .toSet();
        if (attach) {
          ids.add(projectId);
        } else {
          ids.remove(projectId);
        }
        metadata['projects'] = ids.toList();
        document['pulse'] = metadata;
      });
    }
    _changes.add(null);
  }

  @override
  Future<void> attachResource(String projectId, ProjectResource resource) =>
      _enqueue(() => _setMembership(projectId, resource, true));
  @override
  Future<void> detachResource(String projectId, ProjectResource resource) =>
      _enqueue(() => _setMembership(projectId, resource, false));

  @override
  Future<ProjectResource> importResource(
    String projectId,
    String name,
    Uint8List bytes, {
    String? originalPath,
  }) => _enqueue(() async {
    await links.checkProject(projectId);
    final type = fileType(name);
    final previewable = await canPreviewCanvasAttachment(name, bytes);
    final attachment = previewable || type == ResourceFileType.video
        ? await storage.importAttachment(name, bytes)
        : originalPath != null && originalPath.isNotEmpty
        ? await storage.linkAttachment(name, originalPath)
        : throw const FormatException(
            'Недопустимые данные: исходный путь недоступен.',
          );
    final file = await links.register(attachment.path, fileType(name));
    await links.attach(projectId, file);
    _changes.add(null);
    return ProjectResource(
      id: file.id,
      kind: ResourceKind.file,
      title: attachment.name,
      path: attachment.path,
      fileType: links.type(file.fileType),
      projectIds: [projectId],
      linked: attachment.linked,
    );
  });

  @override
  Future<ProjectResource> copyResource(
    String projectId,
    ProjectResource resource,
  ) => _enqueue(() async {
    await links.checkProject(projectId);
    if (resource.kind == ResourceKind.canvas) {
      final canvas = await pulse().copyCanvas(
        resource.id,
        projectId: projectId,
      );
      return ProjectResource(
        id: canvas.id,
        kind: ResourceKind.canvas,
        title: canvas.title,
        path: (await storage.openCatalogCanvas(canvas.id)).path,
        projectIds: [projectId],
      );
    }
    if (resource.kind == ResourceKind.note) {
      final text = await storage.readContent(resource.path);
      final note = await storage.createNote(
        '${resource.title} — копия',
        NoteProperties.parse(text).withProjects([projectId]),
      );
      return ProjectResource(
        id: note.absolutePath,
        kind: ResourceKind.note,
        title: note.title,
        path: note.absolutePath,
        projectIds: [projectId],
      );
    }
    if (resource.kind == ResourceKind.link) {
      final original = storage.linksState.links.firstWhere(
        (e) => p.equals(e.path, resource.path),
      );
      final copied = await storage.createLink(
        p.dirname(original.path),
        original.metadata!.copyWith(
          id: '',
          title: '${resource.title} — копия',
          projects: [projectId],
        ),
      );
      return (await _available()).firstWhere((e) => e.path == copied.path);
    }
    final source = await links.file(resource.id);
    if (source == null) throw StateError('Ресурс больше недоступен.');
    final sourcePath = links.resolvePath(source.localPath);
    final bytes = p.isWithin(links.scope, sourcePath)
        ? await storage.readAttachment(sourcePath)
        : await (storage.files as VaultBinaryFiles).readBytes(sourcePath);
    final file = await storage.importAttachment(p.basename(sourcePath), bytes);
    final registered = await links.register(file.path, resource.fileType);
    await links.attach(projectId, registered);
    _changes.add(null);
    return ProjectResource(
      id: registered.id,
      kind: ResourceKind.file,
      title: file.name,
      path: file.path,
      fileType: resource.fileType,
      projectIds: [projectId],
    );
  });

  @override
  Future<ProjectResource> createProjectCanvas(
    String projectId,
  ) => _enqueue(() async {
    await links.checkProject(projectId);
    final model = pulse();
    final structure = CanvasStructure(await model.canvasSources(), projectId);
    final project = structure.root ?? (throw StateError('Проект недоступен.'));
    final canvas = await model.createCanvas(
      title: project.title,
      sourceId: projectId,
      selectedIds: structure.nodes.map((node) => node.id).toSet(),
      projectIds: [projectId],
    );
    await _extend(projectId, canvas.id);
    return ProjectResource(
      id: canvas.id,
      kind: ResourceKind.canvas,
      title: canvas.title,
      path: (await storage.openCatalogCanvas(canvas.id)).path,
      projectIds: [projectId],
    );
  });

  @override
  Future<ProjectResource> createProjectNote(String projectId, String title) =>
      _enqueue(() async {
        await links.checkProject(projectId);
        final note = await storage.createNote(
          title,
          NoteProperties.parse('').withProjects([projectId]),
        );
        return ProjectResource(
          id: note.absolutePath,
          kind: ResourceKind.note,
          title: note.title,
          path: note.absolutePath,
          projectIds: [projectId],
          modifiedAt: note.modifiedAt,
        );
      });

  late final _pins = ProjectResourcePinsStore(storage);

  String _pinKey(ProjectResource resource) => resource.kind == ResourceKind.note
      ? 'note:${links.storedPath(resource.path)}'
      : resource.key;

  @override
  Future<Set<String>> pinnedResourceIds(String projectId) => _enqueue(() async {
    final pins = await _pins.read(projectId);
    return {
      for (final key in pins)
        key.startsWith('note:')
            ? 'note:${links.resolvePath(key.substring(5))}'
            : key,
    };
  });

  @override
  Future<void> setResourcePinned(
    String projectId,
    ProjectResource resource,
    bool pinned,
  ) => _enqueue(() async {
    await links.checkProject(projectId);
    await _pins.set(projectId, _pinKey(resource), pinned);
    _changes.add(null);
  });

  @override
  Future<void> extendProjectCanvas(String projectId, String canvasId) =>
      _enqueue(() => _extend(projectId, canvasId));

  Future<void> _extend(String projectId, String canvasId) async {
    await links.checkProject(projectId);
    final model = pulse();
    final structure = CanvasStructure(await model.canvasSources(), projectId);
    final branch = structure.selected(
      structure.nodes.map((node) => node.id).toSet(),
    );
    final resources = (await _available())
        .where(
          (item) =>
              item.projectIds.contains(projectId) &&
              !(item.kind == ResourceKind.canvas && item.id == canvasId),
        )
        .toList();
    await model.editCanvasDocument(canvasId, (document, session) {
      final nodes = (document['nodes'] as List).cast<Map<String, dynamic>>();
      final edges = (document['edges'] as List).cast<Map<String, dynamic>>();
      final ids = nodes.map((node) => node['id']).toSet();
      final right =
          nodes.fold<double>(
            1000,
            (v, n) => math.max(
              v,
              (n['x'] as num).toDouble() + (n['width'] as num).toDouble(),
            ),
          ) +
          100;
      var y = nodes.isEmpty ? 1000.0 : (nodes.first['y'] as num).toDouble();
      final entities = <CanvasEntity>[];
      for (final node in branch) {
        final existing = nodes
            .where((n) => n['id'] == 'pulse:${node.id}')
            .firstOrNull;
        final size = model.nodePresentations.sizeFor(node.kind);
        entities.add(
          CanvasEntity(
            node: node,
            position: GraphPoint(
              existing == null ? right : (existing['x'] as num).toDouble(),
              existing == null ? y : (existing['y'] as num).toDouble(),
            ),
            width: existing == null
                ? size.width
                : (existing['width'] as num).toDouble(),
            height: existing == null
                ? size.height
                : (existing['height'] as num).toDouble(),
          ),
        );
        if (existing == null) y += size.height + 36;
      }
      final notes = <CanvasNote>[];
      for (final resource in resources) {
        final resourceId = 'resource:${resource.kind.name}:${resource.id}';
        if (ids.contains('note:$resourceId') ||
            nodes.any(
              (n) =>
                  n['type'] == 'file' &&
                  n['file'] == session.notePath(resource.path),
            )) {
          continue;
        }
        notes.add(
          CanvasNote(
            document: NoteDocument(
              id: resourceId,
              text: resource.kind == ResourceKind.link
                  ? '${resource.title}\n${resource.externalUrl}'
                  : resource.title,
              source: resource.kind == ResourceKind.link
                  ? null
                  : NoteReference(
                      sourceId: switch (resource.kind) {
                        ResourceKind.note => 'obsidian',
                        ResourceKind.canvas => 'canvas',
                        ResourceKind.link => 'link',
                        ResourceKind.file =>
                          p.isWithin(links.scope, resource.path)
                              ? 'attachment'
                              : 'attachment-link',
                      },
                      path: resource.path,
                    ),
            ),
            x: right + 380,
            y: y,
            width: 360,
            height: 260,
            index: nodes.length + notes.length,
          ),
        );
        y += 300;
      }
      final generated = createCanvasDocument(
        entities: entities,
        notes: notes,
        filePath: session.notePath,
        metadata: const {},
      );
      nodes.addAll(
        (generated['nodes'] as List)
            .cast<Map<String, Object?>>()
            .where((node) => ids.add(node['id']))
            .map((node) => Map<String, dynamic>.from(node)),
      );
      final edgeIds = edges.map((edge) => edge['id']).toSet();
      edges.addAll(
        (generated['edges'] as List)
            .cast<Map<String, Object?>>()
            .where((edge) => edgeIds.add(edge['id']))
            .map((edge) => Map<String, dynamic>.from(edge)),
      );
      document['nodes'] = nodes;
      document['edges'] = edges;
    });
  }

  Future<void> _cleanup() async {
    if (storage.attachmentsPath.isEmpty) return;
    final jobs = await links.database
        .select(links.database.resourceCleanupJobs)
        .get();
    for (final job in jobs) {
      for (final item in await _available()) {
        if (item.kind != ResourceKind.file &&
            item.projectIds.contains(job.projectId)) {
          await _setMembership(job.projectId, item, false);
        }
      }
      await _pins.clear(job.projectId);
      await links.completeCleanup(job.projectId);
    }
  }
}
