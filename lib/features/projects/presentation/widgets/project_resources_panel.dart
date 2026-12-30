import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/features/resources/presentation/resource_file_opener.dart';
import 'project_resource_browser.dart';

class ProjectResourcesPanel extends StatefulWidget {
  const ProjectResourcesPanel({
    super.key,
    required this.api,
    required this.projectId,
    required this.onOpenNote,
    this.onOpenCanvas,
    this.attachments,
    this.pickFiles,
  });

  final ProjectResourcesApi api;
  final String projectId;
  final Future<void> Function(ProjectResource) onOpenNote;
  final Future<void> Function(BuildContext, String)? onOpenCanvas;
  final CanvasAttachmentsApi? attachments;
  final Future<List<XFile>> Function()? pickFiles;

  @override
  State<ProjectResourcesPanel> createState() => _ProjectResourcesPanelState();
}

class _ProjectResourcesPanelState extends State<ProjectResourcesPanel> {
  final _cache = CanvasAttachmentCache();
  StreamSubscription<void>? _subscription;
  List<ProjectResource> _items = const [];
  Set<String> _pinned = {};
  String? _error;
  bool _loading = true;
  bool _busy = false;
  bool _dropping = false;
  int _request = 0;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(ProjectResourcesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.api != oldWidget.api ||
        widget.projectId != oldWidget.projectId) {
      unawaited(_subscription?.cancel());
      _generation++;
      _cache.clear();
      _items = const [];
      _pinned = {};
      _loading = true;
      _busy = false;
      _error = null;
      _subscribe();
    }
  }

  void _subscribe() {
    final generation = _generation;
    _subscription = widget.api.watchResources().listen(
      (_) {
        if (mounted && generation == _generation) unawaited(_reload());
      },
      onError: (Object error) {
        if (mounted && generation == _generation) {
          setState(() => _error = error.toString());
        }
      },
    );
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final request = ++_request;
    try {
      final items = await widget.api.resourcesForProject(widget.projectId);
      final pinned = await widget.api.pinnedResourceIds(widget.projectId);
      if (mounted && request == _request) {
        setState(() {
          _items = items;
          _pinned = pinned;
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _request++;
    unawaited(_subscription?.cancel());
    _cache.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final generation = _generation;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && generation == _generation) await _reload();
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _import(List<XFile> files) async {
    final api = widget.api;
    final projectId = widget.projectId;
    final generation = _generation;
    var tooLarge = false;
    for (final file in files) {
      if (!mounted || generation != _generation) return;
      final bytes = await file.readAsBytes();
      if (!mounted || generation != _generation) return;
      await api.importResource(
        projectId,
        file.name,
        bytes,
        originalPath: file.path,
      );
      tooLarge = tooLarge || bytes.length > 32 * 1024 * 1024;
    }
    if (tooLarge && mounted && generation == _generation) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.resourceSyncLimit)));
    }
  }

  Future<void> _chooseResource() async {
    final api = widget.api;
    final projectId = widget.projectId;
    final generation = _generation;
    final resources = (await api.availableResources())
        .where((resource) => !resource.projectIds.contains(projectId))
        .toList();
    if (!mounted || generation != _generation) return;
    var query = '';
    final selected = await showDialog<ProjectResource>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final choices = resources
              .where(
                (resource) =>
                    resource.title.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
          return AlertDialog(
            title: Text(context.l10n.resourceLinkExisting),
            content: SizedBox(
              width: 520,
              height: MediaQuery.sizeOf(context).height * .55,
              child: Column(
                children: [
                  TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: context.l10n.resourceSearch,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) => update(() => query = value),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: choices.length,
                      itemBuilder: (context, i) => ListTile(
                        leading: Icon(_icon(choices[i])),
                        title: Text(choices[i].title),
                        subtitle: Text(
                          choices[i].path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        enabled: choices[i].available,
                        onTap: () => Navigator.pop(context, choices[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.close),
              ),
            ],
          );
        },
      ),
    );
    if (selected != null && mounted && generation == _generation) {
      await api.attachResource(projectId, selected);
    }
  }

  IconData _icon(ProjectResource resource) => switch (resource.kind) {
    ResourceKind.note => Icons.description_outlined,
    ResourceKind.link => Icons.link_rounded,
    ResourceKind.canvas => Icons.account_tree_outlined,
    ResourceKind.file => switch (resource.fileType) {
      ResourceFileType.image => Icons.image_outlined,
      ResourceFileType.table => Icons.table_chart_outlined,
      ResourceFileType.video => Icons.movie_outlined,
      ResourceFileType.other => Icons.insert_drive_file_outlined,
    },
  };

  Future<void> _open(ProjectResource resource) async {
    if (resource.kind == ResourceKind.link) {
      final url = resource.externalUrl;
      if (url == null ||
          !LinkMetadata.validUrl(url) ||
          !await launchUrl(
            Uri.parse(url),
            mode: LaunchMode.externalApplication,
          )) {
        throw StateError('Could not open link.');
      }
    } else if (resource.kind == ResourceKind.note) {
      await widget.onOpenNote(resource);
    } else if (resource.kind == ResourceKind.canvas) {
      await widget.onOpenCanvas?.call(context, resource.id);
    } else if ((resource.fileType == ResourceFileType.image ||
            resource.fileType == ResourceFileType.table) &&
        widget.attachments != null) {
      await showCanvasAttachment(
        context,
        name: resource.title,
        path: resource.path,
        read: widget.attachments!.readAttachment,
        cache: _cache,
        linked: resource.linked,
      );
    } else if (!await openResourceFile(resource.path)) {
      throw StateError('Не удалось открыть ${resource.title}');
    }
  }

  Future<void> _action(String action, [ProjectResource? item]) {
    final api = widget.api;
    final projectId = widget.projectId;
    final generation = _generation;
    return _run(() async {
      switch (action) {
        case 'import':
        case 'image':
        case 'table':
          final files =
              await (widget.pickFiles?.call() ??
                  openFiles(
                    acceptedTypeGroups: switch (action) {
                      'image' => [
                        const XTypeGroup(
                          label: 'Images',
                          extensions: [
                            'png',
                            'jpg',
                            'jpeg',
                            'webp',
                            'gif',
                            'bmp',
                          ],
                        ),
                      ],
                      'table' => [
                        const XTypeGroup(
                          label: 'Tables',
                          extensions: ['csv', 'xlsx', 'xls'],
                        ),
                      ],
                      _ => const [],
                    },
                  ));
          if (mounted && generation == _generation) await _import(files);
        case 'link':
          await _chooseResource();
        case 'create':
          final canvas = await api.createProjectCanvas(projectId);
          if (mounted && generation == _generation) {
            await widget.onOpenCanvas?.call(context, canvas.id);
          }
        case 'note':
          final title = await _noteTitle();
          if (title == null || !mounted || generation != _generation) return;
          final note = await api.createProjectNote(projectId, title);
          if (mounted && generation == _generation) {
            await widget.onOpenNote(note);
          }
        case 'pin':
          await api.setResourcePinned(
            projectId,
            item!,
            !_pinned.contains(item.key),
          );
        case 'copy':
          await api.copyResource(projectId, item!);
        case 'detach':
          await api.detachResource(projectId, item!);
        case 'extend':
          await api.extendProjectCanvas(projectId, item!.id);
        case 'open':
          await _open(item!);
      }
    });
  }

  Future<String?> _noteTitle() => showDialog<String>(
    context: context,
    builder: (_) => const _ResourceNoteTitleDialog(),
  );

  @override
  Widget build(BuildContext context) => DropTarget(
    onDragEntered: (_) => setState(() => _dropping = true),
    onDragExited: (_) => setState(() => _dropping = false),
    onDragDone: (details) {
      setState(() => _dropping = false);
      unawaited(_run(() => _import(details.files)));
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: _dropping
            ? Border.all(color: context.colors.primary, width: 2)
            : null,
      ),
      child: ProjectResourceBrowser(
        key: ValueKey(widget.projectId),
        items: _items,
        pinned: _pinned,
        busy: _busy,
        loading: _loading,
        error: _error,
        attachments: widget.attachments,
        cache: _cache,
        onAction: _action,
      ),
    ),
  );
}

class _ResourceNoteTitleDialog extends StatefulWidget {
  const _ResourceNoteTitleDialog();
  @override
  State<_ResourceNoteTitleDialog> createState() =>
      _ResourceNoteTitleDialogState();
}

class _ResourceNoteTitleDialogState extends State<_ResourceNoteTitleDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.resourceNewNote),
    content: SizedBox(
      width: 360,
      child: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: context.l10n.resourceNoteTitle),
        onSubmitted: (value) {
          if (value.trim().isNotEmpty) {
            Navigator.pop(context, value.trim());
          }
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.close),
      ),
      FilledButton(
        onPressed: () {
          if (controller.text.trim().isNotEmpty) {
            Navigator.pop(context, controller.text.trim());
          }
        },
        child: Text(context.l10n.create),
      ),
    ],
  );
}
