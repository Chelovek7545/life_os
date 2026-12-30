import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:projects_api/projects_api.dart';
import 'package:url_launcher/url_launcher.dart';

import 'link_editor_dialog.dart';
import 'note_properties_panel.dart';

class LinksPanel extends StatefulWidget {
  const LinksPanel({
    super.key,
    required this.api,
    required this.notes,
    required this.onOpenNote,
    this.projects,
    this.tagSuggestions,
    this.initialSelectedPath,
    this.detailsOnly = false,
    this.onClose,
  });
  final LinksLibraryApi api;
  final VaultState notes;
  final ProjectsQueries? projects;
  final Future<void> Function(VaultNote) onOpenNote;
  final List<String> Function()? tagSuggestions;
  final String? initialSelectedPath;
  final bool detailsOnly;
  final VoidCallback? onClose;
  @override
  State<LinksPanel> createState() => _LinksPanelState();
}

class _LinksPanelState extends State<LinksPanel> {
  late Stream<LinksState> _stream = widget.api.watchLinks();
  final _search = TextEditingController();
  String? _directory;
  late String? _selected = widget.initialSelectedPath;
  bool _gallery = false,
      _alphabetical = false,
      _favorites = false,
      _busy = false;
  @override
  void didUpdateWidget(LinksPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _stream = widget.api.watchLinks();
      _directory = null;
      _selected = null;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(LinkNote link, LinkMetadata next) => _run(() async {
    await widget.api.updateLink(link, next);
  });
  Future<void> _edit(String directory, [LinkNote? original]) async {
    final link = await showLinkEditor(
      context,
      original: original,
      onSave: (metadata) => original == null
          ? widget.api.createLink(directory, metadata)
          : widget.api.updateLink(original, metadata),
    );
    if (mounted && link != null) setState(() => _selected = link.path);
  }

  Future<String?> _folderName() async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.linkFolder),
          content: TextField(
            autofocus: true,
            controller: controller,
            onSubmitted: (v) {
              if (v.trim().isNotEmpty) Navigator.pop(context, v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  Navigator.pop(context, controller.text);
                }
              },
              child: Text(context.l10n.create),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _delete(LinkNote link) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.linkDeleteTitle),
        content: Text(context.l10n.linkDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() async {
        await widget.api.deleteLink(link);
        if (mounted && widget.detailsOnly) widget.onClose?.call();
      });
    }
  }

  Future<void> _move(LinkNote link, LinksState state) async {
    final directory = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.linkMove),
        children: [
          for (final directory in state.directories)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, directory),
              child: Text(
                p.equals(directory, state.rootPath)
                    ? context.l10n.libraryLinks
                    : p.relative(directory, from: state.rootPath),
              ),
            ),
        ],
      ),
    );
    if (directory != null) {
      await _run(() async {
        final path = await widget.api.moveLink(link, directory);
        if (mounted) {
          setState(() {
            _directory = directory;
            _selected = path;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<LinksState>(
    stream: _stream,
    initialData: widget.api.linksState,
    builder: (context, snapshot) {
      final state = snapshot.data ?? LinksState();
      final directory =
          _directory != null && state.directories.contains(_directory)
          ? _directory!
          : state.rootPath;
      final selected = state.links
          .where((e) => e.path == _selected)
          .firstOrNull;
      final content = LayoutBuilder(
        builder: (context, constraints) {
          if (widget.detailsOnly) {
            return selected != null
                ? _details(selected, state, directory)
                : Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          tooltip: context.l10n.close,
                          onPressed: widget.onClose,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                      Expanded(
                        child: Center(child: Text(context.l10n.nothingFound)),
                      ),
                    ],
                  );
          }
          final split = constraints.maxWidth >= 860;
          if (!split && selected != null) {
            return _details(selected, state, directory);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _browser(state, directory)),
              if (selected != null) ...[
                VerticalDivider(width: 1, color: context.colors.borderGlass),
                SizedBox(
                  width: (constraints.maxWidth * .4).clamp(340, 430),
                  child: _details(selected, state, directory),
                ),
              ],
            ],
          );
        },
      );
      final panel = Material(
        key: const ValueKey('library-links-panel'),
        color: context.colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: context.colors.borderGlass),
        ),
        child: widget.onClose == null
            ? SizedBox(height: 680, child: content)
            : content,
      );
      if (widget.onClose == null) return panel;
      final active = TickerMode.valuesOf(context).enabled;
      return PopScope<void>(
        canPop: !active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && active) widget.onClose?.call();
        },
        child: ExcludeFocus(
          excluding: !active,
          child: Focus(autofocus: true, child: panel),
        ),
      );
    },
  );

  Widget _browser(LinksState state, String directory) {
    final query = _search.text.trim().toLowerCase();
    final links =
        state.links.where((link) {
          final data = link.metadata;
          return (query.isNotEmpty
                  ? p.isWithin(directory, link.path)
                  : p.equals(p.dirname(link.path), directory)) &&
              (!_favorites || data?.favorite == true) &&
              ('${link.relativePath} ${data?.title ?? ''} ${data?.url ?? ''} ${data?.description ?? ''} ${data?.tags.join(' ') ?? ''}')
                  .toLowerCase()
                  .contains(query);
        }).toList()..sort(
          (a, b) => _alphabetical
              ? _title(a).compareTo(_title(b))
              : b.modifiedAt.compareTo(a.modifiedAt),
        );
    final folders = query.isEmpty
        ? state.directories
              .where(
                (d) =>
                    !p.equals(d, directory) &&
                    p.equals(p.dirname(d), directory),
              )
              .toList()
        : <String>[];
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(
              children: [
                Icon(Icons.link_rounded, color: context.colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.libraryLinks,
                        style: context.typography.headlineLgMobile.copyWith(
                          fontFamilyFallback: const ['Inter'],
                          color: context.colors.onSurface,
                        ),
                      ),
                      Text(
                        context.l10n.linksSubtitle,
                        style: context.typography.bodySm.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.refreshNotes,
                  onPressed: () => _run(widget.api.refreshLinks),
                  icon: const Icon(Icons.refresh_rounded),
                ),
                PopupMenuButton<String>(
                  tooltip: context.l10n.newLink,
                  icon: Icon(Icons.add_rounded, color: context.colors.primary),
                  onSelected: (action) async {
                    if (action == 'link') {
                      await _edit(directory);
                    } else {
                      final name = await _folderName();
                      if (name != null) {
                        await _run(() async {
                          await widget.api.createLinksFolder(directory, name);
                        });
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'link',
                      child: _menuLabel(Icons.add_link, context.l10n.newLink),
                    ),
                    PopupMenuItem(
                      value: 'folder',
                      child: _menuLabel(
                        Icons.create_new_folder_outlined,
                        context.l10n.linkFolder,
                      ),
                    ),
                  ],
                ),
                if (widget.onClose != null)
                  IconButton(
                    tooltip: context.l10n.close,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (!p.equals(directory, state.rootPath))
                  IconButton(
                    tooltip: context.l10n.back,
                    onPressed: () => setState(() {
                      _directory = p.dirname(directory);
                      _selected = null;
                    }),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  ),
                Expanded(
                  child: Text(
                    p.equals(directory, state.rootPath)
                        ? 'Links'
                        : p.relative(directory, from: state.rootPath),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodySm,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.linkFavorite,
                  isSelected: _favorites,
                  onPressed: () => setState(() => _favorites = !_favorites),
                  icon: Icon(
                    _favorites
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _favorites ? context.colors.primary : null,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: context.l10n.linkSearch,
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('links-view-toggle'),
                  tooltip: _gallery
                      ? context.l10n.linkList
                      : context.l10n.linkGallery,
                  onPressed: () => setState(() => _gallery = !_gallery),
                  icon: Icon(
                    _gallery
                        ? Icons.view_list_outlined
                        : Icons.grid_view_rounded,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.sortCanvasesByName,
                  onPressed: () =>
                      setState(() => _alphabetical = !_alphabetical),
                  icon: Icon(
                    _alphabetical
                        ? Icons.sort_by_alpha
                        : Icons.schedule_rounded,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.colors.borderGlass),
          if (_busy || state.loading)
            const LinearProgressIndicator(minHeight: 2),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                state.error!,
                style: TextStyle(color: context.colors.primary),
              ),
            ),
          Expanded(
            child: folders.isEmpty && links.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.linkEmpty,
                      style: context.typography.bodySm,
                    ),
                  )
                : _gallery
                ? GridView.builder(
                    key: const ValueKey('links-gallery'),
                    padding: const EdgeInsets.all(12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: ((constraints.maxWidth - 24) / 300)
                          .floor()
                          .clamp(1, 8)
                          .toInt(),
                      mainAxisExtent:
                          MediaQuery.textScalerOf(context).scale(150) + 60,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                    ),
                    itemCount: folders.length + links.length,
                    itemBuilder: (_, i) => i < folders.length
                        ? _folder(folders[i])
                        : _tile(
                            links[i - folders.length],
                            state,
                            gallery: true,
                          ),
                  )
                : ListView.separated(
                    key: const ValueKey('links-list'),
                    padding: const EdgeInsets.all(12),
                    itemCount: folders.length + links.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => i < folders.length
                        ? _folder(folders[i])
                        : _tile(links[i - folders.length], state),
                  ),
          ),
        ],
      ),
    );
  }

  String _title(LinkNote note) => note.metadata?.title.isNotEmpty == true
      ? note.metadata!.title
      : p.basenameWithoutExtension(note.path);
  Widget _folder(String path) => DragTarget<LinkNote>(
    onWillAcceptWithDetails: (_) => !_busy,
    onAcceptWithDetails: (details) => unawaited(
      _run(() async {
        await widget.api.moveLink(details.data, path);
      }),
    ),
    builder: (_, candidates, _) => _surface(
      selected: candidates.isNotEmpty,
      child: InkWell(
        onTap: () => setState(() {
          _directory = path;
          _selected = null;
        }),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.folder_outlined, color: context.colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p.basename(path),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 18),
            ],
          ),
        ),
      ),
    ),
  );
  Widget _surface({required Widget child, bool selected = false}) => Material(
    color: selected
        ? context.colors.primaryContainer.withValues(alpha: .12)
        : context.colors.surfaceContainerLow,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: selected
            ? context.colors.primaryContainer
            : context.colors.borderGlass,
      ),
    ),
    child: child,
  );
  Widget _tile(LinkNote link, LinksState state, {bool gallery = false}) {
    final data = link.metadata;
    final card = _surface(
      selected: link.path == _selected,
      child: InkWell(
        key: ValueKey('link-item-${link.relativePath}'),
        onTap: () => setState(() => _selected = link.path),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _siteIcon(data),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title(link),
                          maxLines: gallery ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodySm.copyWith(
                            color: context.colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          data?.uri.host ?? context.l10n.linkInvalid,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodySm.copyWith(
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (data != null)
                    IconButton(
                      tooltip: context.l10n.linkFavorite,
                      visualDensity: VisualDensity.compact,
                      onPressed: _busy
                          ? null
                          : () => _save(
                              link,
                              data.copyWith(favorite: !data.favorite),
                            ),
                      icon: Icon(
                        data.favorite
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 19,
                        color: data.favorite
                            ? context.colors.primaryContainer
                            : context.colors.onSurfaceVariant,
                      ),
                    ),
                  _actions(link, state),
                ],
              ),
              if (gallery && data?.description.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    data!.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodySm.copyWith(fontSize: 12),
                  ),
                ),
              if (data?.tags.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final tag in data!.tags.take(gallery ? 3 : 5))
                        _tag(tag),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                DateFormat.yMMMd(
                  context.l10n.localeName,
                ).add_Hm().format(link.modifiedAt.toLocal()),
                style: context.typography.bodySm.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
    return Draggable<LinkNote>(
      data: link,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 260,
          child: _surface(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_title(link)),
            ),
          ),
        ),
      ),
      child: card,
    );
  }

  Widget _tag(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    constraints: const BoxConstraints(maxWidth: 180),
    decoration: BoxDecoration(
      color: context.colors.surfaceBright,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: context.colors.borderGlass),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.typography.bodySm.copyWith(fontSize: 11),
    ),
  );
  Widget _siteIcon(LinkMetadata? data) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: context.colors.primary.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Center(
      child: data == null
          ? const Icon(Icons.link_off_rounded, size: 20)
          : Text(
              data.uri.host.substring(0, 1).toUpperCase(),
              style: context.typography.headlineLgMobile.copyWith(fontSize: 21),
            ),
    ),
  );
  Widget _menuLabel(IconData icon, String label) => Row(
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 12),
      Flexible(child: Text(label)),
    ],
  );
  Widget _actions(LinkNote link, LinksState state) => PopupMenuButton<String>(
    tooltip: context.l10n.moreActions,
    icon: const Icon(Icons.more_vert_rounded, size: 18),
    onSelected: (action) {
      if (action == 'edit') {
        unawaited(_edit(p.dirname(link.path), link));
      }
      if (action == 'move') {
        unawaited(_move(link, state));
      }
      if (action == 'delete') {
        unawaited(_delete(link));
      }
    },
    itemBuilder: (_) => [
      if (link.metadata != null)
        PopupMenuItem(
          value: 'edit',
          child: _menuLabel(Icons.edit_outlined, context.l10n.linkEdit),
        ),
      PopupMenuItem(
        value: 'move',
        child: _menuLabel(
          Icons.drive_file_move_outlined,
          context.l10n.linkMove,
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: _menuLabel(Icons.delete_outline_rounded, context.l10n.delete),
      ),
    ],
  );

  Widget _details(LinkNote link, LinksState state, String directory) {
    final data = link.metadata;
    return Column(
      key: const ValueKey('link-details'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
          child: Row(
            children: [
              Icon(
                Icons.link_rounded,
                size: 18,
                color: context.colors.onSurfaceVariant,
              ),
              const Spacer(),
              if (data != null)
                IconButton(
                  tooltip: context.l10n.linkFavorite,
                  onPressed: _busy
                      ? null
                      : () => _save(
                          link,
                          data.copyWith(favorite: !data.favorite),
                        ),
                  icon: Icon(
                    data.favorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: data.favorite
                        ? context.colors.primaryContainer
                        : context.colors.onSurfaceVariant,
                  ),
                ),
              _actions(link, state),
              IconButton(
                key: const ValueKey('link-details-close'),
                tooltip: context.l10n.close,
                onPressed: widget.detailsOnly
                    ? widget.onClose
                    : () => setState(() => _selected = null),
                icon: const Icon(Icons.close_rounded, size: 19),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: data == null
                  ? [
                      Text(context.l10n.linkInvalid),
                      SelectableText(link.error ?? ''),
                    ]
                  : [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _siteIcon(data),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _title(link),
                                  style: context.typography.headlineLgMobile
                                      .copyWith(
                                        fontSize: 20,
                                        fontFamilyFallback: const ['Inter'],
                                        color: context.colors.onSurface,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  data.uri.host,
                                  style: context.typography.bodySm,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      _surface(
                        child: data.previewImage.isNotEmpty
                            ? Image.network(
                                data.previewImage,
                                height: 190,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _previewFallback(data),
                              )
                            : _previewFallback(data),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    context.colors.primaryContainer,
                                foregroundColor: context.colors.surfaceDim,
                              ),
                              onPressed: () => _run(() async {
                                if (!await launchUrl(
                                  data.uri,
                                  mode: LaunchMode.externalApplication,
                                )) {
                                  throw StateError('Could not open link.');
                                }
                              }),
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 17,
                              ),
                              label: Text(context.l10n.linkOpen),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: context.l10n.linkCopy,
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: data.url),
                              );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(context.l10n.linkCopied),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.link_rounded),
                          ),
                        ],
                      ),
                      if (data.description.isNotEmpty) ...[
                        Text(
                          context.l10n.linkDescription,
                          style: context.typography.bodySm,
                        ),
                        SelectableText(
                          data.description,
                          style: context.typography.bodySm.copyWith(
                            color: context.colors.onSurface,
                          ),
                        ),
                      ],
                      NotePropertiesPanel(
                        key: ValueKey('link-properties-${link.path}'),
                        scrollable: false,
                        content: '---\n${data.toYaml()}---\n',
                        projects: widget.projects,
                        modifiedAt: data.modifiedAt ?? link.modifiedAt,
                        tagSuggestions: () => {
                          ...state.tags,
                          ...?widget.tagSuggestions?.call(),
                        }.toList()..sort(),
                        onChanged: _busy
                            ? null
                            : (source) {
                                final props = NoteProperties.parse(source);
                                unawaited(
                                  _save(
                                    link,
                                    data.copyWith(
                                      tags: props.tags,
                                      projects: props.projects,
                                    ),
                                  ),
                                );
                              },
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${context.l10n.linkRelatedNotes} (${data.notes.length})',
                              style: context.typography.bodySm,
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.linkChooseNotes,
                            onPressed: _busy ? null : () => _chooseNotes(link),
                            icon: const Icon(Icons.add_rounded, size: 18),
                          ),
                        ],
                      ),
                      for (final path in data.notes) _relatedNote(path),
                      Divider(height: 1, color: context.colors.borderGlass),
                      Text(
                        '${context.l10n.linkAdded} · ${DateFormat.yMMMd(context.l10n.localeName).format((data.createdAt ?? link.modifiedAt).toLocal())}',
                        style: context.typography.bodySm,
                      ),
                    ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _previewFallback(LinkMetadata data) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      spacing: 12,
      children: [
        Icon(Icons.language_rounded, size: 48, color: context.colors.primary),
        Text(
          data.uri.host,
          style: context.typography.bodyMd,
          textAlign: TextAlign.center,
        ),
        Text(
          data.url,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodySm.copyWith(fontSize: 12),
        ),
      ],
    ),
  );
  String _notePath(VaultNote note) => p.posix.joinAll(
    p.split(p.relative(note.absolutePath, from: widget.notes.vaultPath)),
  );
  Widget _relatedNote(String path) {
    final note = widget.notes.notes
        .where((note) => _notePath(note).toLowerCase() == path.toLowerCase())
        .firstOrNull;
    return _surface(
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.description_outlined, size: 18),
        title: Text(
          note?.title ?? path,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: note == null ? Text(context.l10n.linkUnavailableNote) : null,
        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
        onTap: note == null ? null : () => widget.onOpenNote(note),
      ),
    );
  }

  Future<void> _chooseNotes(LinkNote link) async {
    final selected = {...link.metadata!.notes};
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.l10n.linkChooseNotes),
          content: SizedBox(
            width: 420,
            height: 360,
            child: ListView(
              children: [
                for (final note in widget.notes.notes)
                  CheckboxListTile(
                    value: selected.any(
                      (path) =>
                          path.toLowerCase() == _notePath(note).toLowerCase(),
                    ),
                    title: Text(note.title),
                    subtitle: Text(_notePath(note)),
                    onChanged: (v) => setDialogState(() {
                      if (v == true) {
                        selected.add(_notePath(note));
                      } else {
                        selected.removeWhere(
                          (path) =>
                              path.toLowerCase() ==
                              _notePath(note).toLowerCase(),
                        );
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected.toList()),
              child: Text(context.l10n.save),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await _save(link, link.metadata!.copyWith(notes: result));
    }
  }
}
