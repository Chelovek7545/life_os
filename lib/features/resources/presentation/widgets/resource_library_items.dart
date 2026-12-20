import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:file_selector/file_selector.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:resources_plugin/resources_plugin.dart';
import 'package:rxdart/rxdart.dart';

import 'library_item.dart';
import 'link_editor_dialog.dart';
import 'markdown_folder_dialog.dart';
import 'resource_card.dart';
import 'resource_trash_dialog.dart';

enum _FileAction { path, delete }

/// Owns link updates and attachment previews for the shared library gallery.
class ResourceLibraryItems extends StatefulWidget {
  const ResourceLibraryItems({
    super.key,
    required this.viewModel,
    required this.onOpenNote,
    required this.onOpenLinks,
    required this.builder,
    this.beforeDeleteFolder,
    this.onFolderRenamed,
    this.onFolderDeleted,
  });
  final ResourcesViewModel viewModel;
  final Future<void> Function(VaultNote) onOpenNote;
  final Future<void> Function(LinkNote?) onOpenLinks;
  final Future<bool> Function(String)? beforeDeleteFolder;
  final void Function(String previous, String next)? onFolderRenamed;
  final void Function(String path)? onFolderDeleted;
  final Widget Function(
    BuildContext,
    List<LibraryItem>,
    List<Widget>,
    LibraryTrashAction?,
    List<String>,
    Map<LibraryFilter, LibraryFolderSource>,
  )
  builder;

  @override
  State<ResourceLibraryItems> createState() => _ResourceLibraryItemsState();
}

class _ResourceLibraryItemsState extends State<ResourceLibraryItems> {
  final _cache = CanvasAttachmentCache();
  ResourcesViewModel get model => widget.viewModel;
  late Stream<LinksState>? _linksStream = model.linksApi?.watchLinks();
  Stream<bool>? _trashStatus;
  String? _trashStoragePath;
  List<LibraryItem>? _cachedItems;
  ResourcesViewModel? _cachedModel;
  List<CanvasAttachment>? _cachedAttachments;
  LinksState? _cachedLinks;
  List<VaultNote>? _cachedLocal, _cachedObsidian;
  List<NoteDocument>? _cachedStickers;
  Locale? _cachedLocale;
  bool? _cachedShowObsidian;

  @override
  void didUpdateWidget(ResourceLibraryItems oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != model) {
      _cache.clear();
      _linksStream = model.linksApi?.watchLinks();
      _trashStatus = null;
    }
  }

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    _cache.clear();
    try {
      await Future.wait([
        if (model.hasVault) model.refreshVault(),
        model.refreshAttachments(),
        if (model.linksApi case final api?) api.refreshLinks(),
      ]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.vaultRefreshError)));
      }
    }
  }

  Future<void> _path(CanvasAttachment file) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.syncFieldPath),
      content: SelectableText(file.path),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: file.path));
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(context.l10n.copyPath),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.close),
        ),
      ],
    ),
  );

  Future<void> _openTrash(CanvasAttachmentTrashApi api) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ResourceTrashDialog(api: api),
    );
    if (mounted) _cache.clear();
  }

  LibraryTrashAction? _trashAction() {
    final api = model.attachmentTrashApi;
    final storage = model.attachmentsApi;
    if (api == null || storage == null) return null;
    final path = storage.attachmentsPath;
    if (_trashStatus == null || path != _trashStoragePath) {
      _trashStoragePath = path;
      _trashStatus = storage
          .watchAttachments()
          .startWith(null)
          .asyncMap((_) => api.hasTrashedAttachments())
          .distinct();
    }
    return (nonempty: _trashStatus!, onOpen: () => _openTrash(api));
  }

  Future<void> _fileMenu(CanvasAttachment file, Offset position) async {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final point = overlay.globalToLocal(position);
    final action = await showMenu<_FileAction>(
      context: context,
      position: RelativeRect.fromSize(point & Size.zero, overlay.size),
      items: _fileActions(context, file),
    );
    if (action != null && mounted) await _runFileAction(file, action);
  }

  List<PopupMenuEntry<_FileAction>> _fileActions(
    BuildContext context,
    CanvasAttachment file,
  ) => [
    PopupMenuItem(
      value: _FileAction.path,
      child: Text(context.l10n.syncFieldPath),
    ),
    if (model.attachmentDeleteApi != null)
      PopupMenuItem(
        value: _FileAction.delete,
        child: Text(
          file.linked
              ? context.l10n.resourceDeleteFileLink
              : context.l10n.deleteFile,
        ),
      ),
  ];

  Widget _fileActionsButton(CanvasAttachment file) =>
      PopupMenuButton<_FileAction>(
        tooltip: context.l10n.moreActions,
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.more_horiz, size: 20),
        itemBuilder: (context) => _fileActions(context, file),
        onSelected: (action) => _runFileAction(file, action),
      );

  Future<void> _runFileAction(CanvasAttachment file, _FileAction action) async {
    if (action == _FileAction.path) return _path(file);
    final owner = model;
    final api = owner.attachmentDeleteApi;
    if (api == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        return AlertDialog(
          title: Text(
            file.linked ? l10n.resourceDeleteFileLink : l10n.deleteFile,
          ),
          content: Text(
            file.linked
                ? l10n.resourceDeleteFileLinkPrompt(file.name)
                : l10n.resourceDeleteFilePrompt(file.name),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const ValueKey('resource-file-delete-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted || model != owner) return;
    try {
      await api.deleteAttachment(file);
      if (mounted && model == owner) {
        _cache.clear();
        await owner.refreshAttachments();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.resourceDeleteFileError(error.toString()),
            ),
          ),
        );
      }
    }
  }

  String _linkTitle(LinkNote link) {
    final title = link.metadata?.title.trim() ?? '';
    return title.isEmpty ? p.basenameWithoutExtension(link.path) : title;
  }

  Future<void> _createLink(LinksLibraryApi api, String directory) async {
    final link = await showLinkEditor(
      context,
      onSave: (metadata) => api.createLink(directory, metadata),
    );
    if (mounted && link != null) await widget.onOpenLinks(link);
  }

  Future<void> _import(String directory) async {
    final api = model.attachmentFoldersApi;
    if (api == null) return;
    final selected = await openFiles();
    try {
      for (final file in selected) {
        await api.importAttachmentToFolder(
          directory,
          file.name,
          await file.readAsBytes(),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      await model.refreshAttachments();
    }
  }

  Future<void> _moveLink(LinksLibraryApi api, LinkNote link) async {
    final directory = await showMarkdownFolderPicker(
      context,
      root: api.linksState.rootPath,
      directories: api.linksState.directories,
      current: p.dirname(link.path),
    );
    if (directory == null) return;
    try {
      await api.moveLink(link, directory);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Map<LibraryFilter, LibraryFolderSource> _folders(LinksState? links) {
    final attachments = model.attachmentsApi;
    final folders = model.attachmentFoldersApi;
    final management = model.folderManagementApi;
    Future<String> rename(
      ResourceFolderKind kind,
      String path,
      String name,
    ) async {
      final next = await management!.renameResourceFolder(kind, path, name);
      widget.onFolderRenamed?.call(path, next);
      _cache.clear();
      await model.refreshAttachments();
      return next;
    }

    Future<bool> remove(ResourceFolderKind kind, String path) async {
      if (widget.beforeDeleteFolder != null &&
          !await widget.beforeDeleteFolder!(path)) {
        return false;
      }
      await management!.deleteResourceFolder(kind, path);
      widget.onFolderDeleted?.call(path);
      _cache.clear();
      await model.refreshAttachments();
      return true;
    }

    return {
      if (management != null)
        LibraryFilter.notes: LibraryFolderSource(
          root: model.graphMarkdownState.vaultPath,
          directories: model.graphMarkdownState.directories,
          renameFolder: (path, name) =>
              rename(ResourceFolderKind.notes, path, name),
          deleteFolder: (path) => remove(ResourceFolderKind.notes, path),
        ),
      if (attachments != null)
        for (final kind in [
          LibraryFilter.tables,
          LibraryFilter.photo,
          LibraryFilter.other,
        ])
          kind: LibraryFolderSource(
            root: attachments.attachmentsPath,
            directories: model.attachmentDirectories,
            createFolder: folders == null
                ? null
                : (parent, name) async {
                    final path = await folders.createAttachmentFolder(
                      parent,
                      name,
                    );
                    await model.refreshAttachments();
                    return path;
                  },
            createItem: folders == null ? null : _import,
            renameFolder: management == null
                ? null
                : (path, name) =>
                      rename(ResourceFolderKind.attachments, path, name),
            deleteFolder: management == null
                ? null
                : (path) => remove(ResourceFolderKind.attachments, path),
          ),
      if (model.linksApi case final api?)
        LibraryFilter.links: LibraryFolderSource(
          root: links?.rootPath ?? '',
          directories: links?.directories ?? [],
          createFolder: api.createLinksFolder,
          createItem: (directory) => _createLink(api, directory),
          renameFolder: management == null
              ? null
              : (path, name) => rename(ResourceFolderKind.links, path, name),
          deleteFolder: management == null
              ? null
              : (path) => remove(ResourceFolderKind.links, path),
        ),
    };
  }

  List<LibraryItem> _items(LinksState? links, bool showObsidian) {
    final storage = model.attachmentsApi;
    final local = model.graphMarkdownState.notes;
    final obsidian = model.obsidianState?.notes ?? const <VaultNote>[];
    final stickers = model.getAllNotes();
    final locale = Localizations.localeOf(context);
    if (_cachedItems != null &&
        identical(model, _cachedModel) &&
        identical(model.attachments, _cachedAttachments) &&
        identical(links, _cachedLinks) &&
        listEquals(local, _cachedLocal) &&
        listEquals(obsidian, _cachedObsidian) &&
        listEquals(stickers, _cachedStickers) &&
        locale == _cachedLocale &&
        showObsidian == _cachedShowObsidian) {
      return _cachedItems!;
    }
    _cachedModel = model;
    _cachedAttachments = model.attachments;
    _cachedLinks = links;
    _cachedLocal = local;
    _cachedObsidian = obsidian;
    _cachedStickers = stickers;
    _cachedLocale = locale;
    _cachedShowObsidian = showObsidian;
    final localPaths = local
        .map((note) => p.normalize(note.absolutePath))
        .toSet();
    final properties = NotePropertiesIndex();
    properties.replace(obsidian);
    return _cachedItems = [
      for (final file in model.attachments)
        LibraryItem(
          id: 'attachment:${file.libraryPath ?? file.path}',
          onMove: model.attachmentMoveApi == null
              ? null
              : (directory) async {
                  await model.attachmentMoveApi!.moveAttachment(
                    file,
                    directory,
                  );
                  _cache.clear();
                  await model.refreshAttachments();
                },
          directory:
              file.directory ??
              (file.linked ? storage?.attachmentsPath : p.dirname(file.path)),
          title: file.name,
          searchText: file.name,
          modifiedAt: file.modifiedAt,
          kind: switch (file.kind) {
            CanvasAttachmentKind.image => LibraryFilter.photo,
            CanvasAttachmentKind.spreadsheet => LibraryFilter.tables,
            CanvasAttachmentKind.unsupported => LibraryFilter.other,
          },
          builder: (context) => _LibraryCard(
            modifiedAt: file.modifiedAt,
            label: file.kind == CanvasAttachmentKind.image
                ? 'Photo'
                : file.kind == CanvasAttachmentKind.spreadsheet
                ? 'Table'
                : 'File',
            title: file.name,
            subtitle: file.linked ? file.path : context.l10n.canvasFiles,
            icon: switch (file.kind) {
              CanvasAttachmentKind.image => Icons.image_outlined,
              CanvasAttachmentKind.spreadsheet => Icons.table_chart_outlined,
              CanvasAttachmentKind.unsupported =>
                Icons.insert_drive_file_outlined,
            },
            onLongPress: () => _path(file),
            onSecondaryTap: (position) => _fileMenu(file, position),
            menu: _fileActionsButton(file),
            onTap: storage == null
                ? null
                : () => showCanvasAttachment(
                    context,
                    name: file.name,
                    path: file.path,
                    read: storage.readAttachment,
                    linked: file.linked,
                    cache: _cache,
                    modifiedAt: file.modifiedAt,
                  ),
            preview: storage == null
                ? null
                : IgnorePointer(
                    child: CanvasAttachmentPreview(
                      key: ValueKey(file.path),
                      path: file.path,
                      read: storage.readAttachment,
                      linked: file.linked,
                      cache: _cache,
                      modifiedAt: file.modifiedAt,
                    ),
                  ),
          ),
          listBuilder: (context) => _LibraryCard(
            title: file.name,
            subtitle: file.linked
                ? file.path
                : p.extension(file.name).toUpperCase(),
            modifiedAt: file.modifiedAt,
            label: 'File',
            list: true,
            icon: file.kind == CanvasAttachmentKind.image
                ? Icons.image_outlined
                : Icons.insert_drive_file_outlined,
            onTap: storage == null
                ? null
                : () => showCanvasAttachment(
                    context,
                    name: file.name,
                    path: file.path,
                    read: storage.readAttachment,
                    linked: file.linked,
                    cache: _cache,
                    modifiedAt: file.modifiedAt,
                  ),
            onLongPress: () => _path(file),
            onSecondaryTap: (position) => _fileMenu(file, position),
            menu: _fileActionsButton(file),
          ),
        ),
      for (final link in links?.links ?? <LinkNote>[])
        LibraryItem(
          id: 'link:${link.path}',
          onMove: (directory) async {
            await model.linksApi!.moveLink(link, directory);
          },
          directory: p.dirname(link.path),
          title: _linkTitle(link),
          searchText:
              '${link.relativePath} ${link.metadata?.title ?? ''} '
              '${link.metadata?.url ?? ''} ${link.metadata?.description ?? ''} '
              '${link.metadata?.tags.join(' ') ?? ''}',
          modifiedAt: link.modifiedAt,
          kind: LibraryFilter.links,
          tags: link.metadata?.tags ?? const [],
          projects: link.metadata?.projects ?? const [],
          builder: (context) => _LibraryCard(
            modifiedAt: link.modifiedAt,
            label: 'Link',
            tags: link.metadata?.tags ?? [],
            menu: _linkMenu(link),
            title: _linkTitle(link),
            subtitle: link.metadata?.url ?? link.error ?? '',
            text: link.metadata?.description ?? link.error ?? '',
            icon: Icons.link_rounded,
            favorite: link.metadata?.favorite == true,
            onTap: () => widget.onOpenLinks(link),
          ),
          listBuilder: (context) => _LibraryCard(
            title: _linkTitle(link),
            subtitle: link.metadata?.url ?? '',
            label: 'Link',
            modifiedAt: link.modifiedAt,
            icon: Icons.link_rounded,
            list: true,
            menu: _linkMenu(link),
            onTap: () => widget.onOpenLinks(link),
          ),
        ),
      if (showObsidian)
        for (final note in obsidian)
          if (!localPaths.contains(p.normalize(note.absolutePath)))
            LibraryItem(
              id: 'obsidian:${note.absolutePath}',
              title: note.title,
              searchText: '${note.title} ${note.relativePath} ${note.content}',
              modifiedAt: note.modifiedAt,
              kind: LibraryFilter.obsidian,
              directory: p.dirname(note.absolutePath),
              tags: properties.properties(note).tags,
              projects: properties.properties(note).projects,
              builder: (context) => _LibraryCard(
                modifiedAt: note.modifiedAt,
                label: 'Note',
                tags: properties.properties(note).tags,
                title: note.title,
                subtitle: context.l10n.obsidianVault,
                text: note.content,
                icon: Icons.account_tree_outlined,
                onTap: () => widget.onOpenNote(note),
              ),
              listBuilder: (context) => _LibraryCard(
                title: note.title,
                subtitle: context.l10n.obsidianVault,
                label: 'Note',
                modifiedAt: note.modifiedAt,
                icon: Icons.description_outlined,
                list: true,
                onTap: () => widget.onOpenNote(note),
              ),
            ),
      for (final note in stickers)
        if (note.source == null)
          LibraryItem(
            id: 'sticker:${note.id}',
            title: context.l10n.graphStickersAllSpheres,
            searchText: note.text,
            modifiedAt: DateTime.fromMillisecondsSinceEpoch(0),
            kind: LibraryFilter.notes,
            builder: (context) => _LibraryCard(
              modifiedAt: DateTime.fromMillisecondsSinceEpoch(0),
              label: 'Note',
              title: context.l10n.graphStickersAllSpheres,
              subtitle: '',
              text: note.text,
              icon: Icons.sticky_note_2_outlined,
            ),
            listBuilder: (context) => _LibraryCard(
              title: note.text,
              subtitle: context.l10n.graphStickersAllSpheres,
              label: 'Note',
              modifiedAt: DateTime.fromMillisecondsSinceEpoch(0),
              icon: Icons.sticky_note_2_outlined,
              list: true,
            ),
          ),
    ];
  }

  Widget _linkMenu(LinkNote link) => PopupMenuButton<String>(
    tooltip: context.l10n.noteActions,
    icon: const Icon(Icons.more_horiz, size: 20),
    onSelected: (_) => _moveLink(model.linksApi!, link),
    itemBuilder: (_) => [
      PopupMenuItem(value: 'move', child: Text(context.l10n.linkMove)),
    ],
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<LinksState>(
    stream: _linksStream,
    initialData: model.linksApi?.linksState,
    builder: (context, snapshot) {
      final showObsidian = SettingsService.showLibraryObsidianVault.value;
      final obsidian = model.obsidianState;
      return widget.builder(
        context,
        _items(snapshot.data, showObsidian),
        [
          IconButton(
            tooltip: context.l10n.refreshNotes,
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          if (model.linksApi case final api?) ...[
            IconButton(
              tooltip: context.l10n.newLink,
              onPressed: api.linksState.rootPath.isEmpty
                  ? null
                  : () async {
                      final link = await showLinkEditor(
                        context,
                        onSave: (metadata) =>
                            api.createLink(api.linksState.rootPath, metadata),
                      );
                      if (mounted && link != null) {
                        await widget.onOpenLinks(link);
                      }
                    },
              icon: const Icon(Icons.add_link),
            ),
          ],
          if (model.linksApi != null)
            IconButton(
              tooltip: context.l10n.libraryLinks,
              onPressed: () => widget.onOpenLinks(null),
              icon: const Icon(Icons.folder_open_outlined),
            ),
        ],
        _trashAction(),
        [?model.attachmentError, ?snapshot.data?.error],
        {
          ..._folders(snapshot.data),
          if (showObsidian && obsidian != null)
            LibraryFilter.obsidian: LibraryFolderSource(
              root: obsidian.vaultPath,
              directories: obsidian.directories,
              isLoading: obsidian.isLoading,
              error: obsidian.error,
              onOpen: model.loadObsidianLibrary,
            ),
        },
      );
    },
  );
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.modifiedAt,
    required this.label,
    this.text = '',
    this.preview,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.favorite = false,
    this.list = false,
    this.tags = const [],
    this.menu,
  });
  final String title, subtitle, text, label;
  final DateTime modifiedAt;
  final IconData icon;
  final Widget? preview, menu;
  final VoidCallback? onTap, onLongPress;
  final ValueChanged<Offset>? onSecondaryTap;
  final bool favorite, list;
  final List<String> tags;
  @override
  Widget build(BuildContext context) => ResourceCard(
    title: title,
    label: label,
    subtitle: subtitle,
    icon: favorite ? Icons.star_outline : icon,
    modifiedAt: modifiedAt,
    tags: tags,
    list: list,
    menu:
        menu ??
        (onLongPress == null
            ? null
            : IconButton(
                tooltip: context.l10n.syncFieldPath,
                onPressed: onLongPress,
                icon: const Icon(Icons.more_horiz, size: 20),
              )),
    onTap: onTap,
    onLongPress: onLongPress,
    onSecondaryTap: onSecondaryTap,
    preview:
        preview ??
        (text.isEmpty
            ? null
            : Text(
                text,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              )),
  );
}
