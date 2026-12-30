import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_visuals.dart'
    show CanvasThumbnail;
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'project_resource_view_controls.dart';

enum _Category { all, notes, canvases, images, tables, documents, other }

class ProjectResourceBrowser extends StatefulWidget {
  const ProjectResourceBrowser({
    super.key,
    required this.items,
    required this.pinned,
    required this.onAction,
    required this.cache,
    this.attachments,
    this.busy = false,
    this.loading = false,
    this.error,
  });

  final List<ProjectResource> items;
  final Set<String> pinned;
  final Future<void> Function(String, [ProjectResource?]) onAction;
  final CanvasAttachmentCache cache;
  final CanvasAttachmentsApi? attachments;
  final bool busy, loading;
  final String? error;

  @override
  State<ProjectResourceBrowser> createState() => _ProjectResourceBrowserState();
}

class _ProjectResourceBrowserState extends State<ProjectResourceBrowser> {
  _Category _category = _Category.all;
  final _localView = ProjectResourceViewController();
  ProjectResourceViewController get _view =>
      ProjectResourceViewScope.maybeOf(context) ?? _localView;
  ProjectResourceSort get _sort => _view.sort;
  bool get _grid => _view.grid;
  String _query = '';
  String? _tag;
  bool _showPinned = true;
  bool _showSidebar = true;
  final _headerSizeKey = GlobalKey();
  double _headerHeight = 0;
  bool _headerMeasureQueued = false;

  @override
  void dispose() {
    _localView.dispose();
    super.dispose();
  }

  void _measureHeader() {
    if (_headerMeasureQueued) return;
    _headerMeasureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _headerMeasureQueued = false;
      if (!mounted) return;
      final box = _headerSizeKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize && box.size.height != _headerHeight) {
        setState(() => _headerHeight = box.size.height);
      }
    });
  }

  _Category _type(ProjectResource r) => switch (r.kind) {
    ResourceKind.note => _Category.notes,
    ResourceKind.link => _Category.other,
    ResourceKind.canvas => _Category.canvases,
    ResourceKind.file => switch (r.fileType) {
      ResourceFileType.image => _Category.images,
      ResourceFileType.table => _Category.tables,
      _ =>
        p.extension(r.path).toLowerCase() == '.pdf'
            ? _Category.documents
            : _Category.other,
    },
  };

  String _label(_Category c) => switch (c) {
    _Category.all => context.l10n.resourceAll,
    _Category.notes => context.l10n.resourceCategoryNotes,
    _Category.canvases => context.l10n.resourceCategoryCanvases,
    _Category.images => context.l10n.resourceCategoryImages,
    _Category.tables => context.l10n.resourceCategoryTables,
    _Category.documents => context.l10n.resourceCategoryDocuments,
    _Category.other => context.l10n.resourceCategoryOther,
  };

  IconData _categoryIcon(_Category c) => switch (c) {
    _Category.all => Icons.grid_view_outlined,
    _Category.notes => Icons.description_outlined,
    _Category.canvases => Icons.share_outlined,
    _Category.images => Icons.image_outlined,
    _Category.tables => Icons.table_chart_outlined,
    _Category.documents => Icons.picture_as_pdf_outlined,
    _Category.other => Icons.folder_open_outlined,
  };

  int _count(_Category c) => c == _Category.all
      ? widget.items.length
      : widget.items.where((r) => _type(r) == c).length;

  List<ProjectResource> get _filtered {
    final query = _query.trim().toLowerCase();
    final result = widget.items
        .where(
          (r) =>
              (_category == _Category.all || _type(r) == _category) &&
              (_tag == null || r.tags.contains(_tag)) &&
              (query.isEmpty ||
                  r.title.toLowerCase().contains(query) ||
                  r.tags.any((t) => t.toLowerCase().contains(query))),
        )
        .toList();
    result.sort((a, b) {
      final primary = switch (_sort) {
        ProjectResourceSort.updated =>
          (b.modifiedAt ?? DateTime(1970)).compareTo(
            a.modifiedAt ?? DateTime(1970),
          ),
        ProjectResourceSort.name => 0,
        ProjectResourceSort.type => _type(a).index.compareTo(_type(b).index),
      };
      return primary != 0
          ? primary
          : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return result;
  }

  List<String> get _tags =>
      widget.items.expand((r) => r.tags).toSet().toList()..sort();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _view,
    builder: (context, _) => _layout(context),
  );

  Widget _layout(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 700;
      _measureHeader();
      return Padding(
        padding: EdgeInsets.all(wide ? 16 : 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide && _showSidebar) ...[
              SizedBox(width: 176, child: _sidebar()),
              const SizedBox(width: 20),
            ],
            Expanded(
              child: LayoutBuilder(
                builder: (context, content) => Stack(
                  children: [
                    Positioned.fill(child: _content(content.maxWidth)),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: _headerHeight + 24,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          key: const ValueKey('resources.header.gradient'),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                context.colors.surface.withValues(alpha: .45),
                                context.colors.surface.withValues(alpha: .72),
                                context.colors.surface.withValues(alpha: 0),
                              ],
                              stops: const [0, .65, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.topCenter,
                      child:
                          NotificationListener<SizeChangedLayoutNotification>(
                            onNotification: (_) {
                              _measureHeader();
                              return false;
                            },
                            child: SizeChangedLayoutNotifier(
                              key: _headerSizeKey,
                              child: _header(wide),
                            ),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _header(bool wide) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _toolbar(),
      if (!wide && _showSidebar) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: math.max(38, MediaQuery.textScalerOf(context).scale(12) + 18),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _Category.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final c = _Category.values[i];
              return _filterChip(
                '${_label(c)}  ${_count(c)}',
                _category == c,
                () => setState(() => _category = c),
                icon: _categoryIcon(c),
              );
            },
          ),
        ),
        if (_tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: math.max(
              32,
              MediaQuery.textScalerOf(context).scale(12) + 18,
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _tags.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) => _tagChip(_tags[i]),
            ),
          ),
        ],
      ],
      const SizedBox(height: 12),
      if (widget.loading || widget.busy)
        const LinearProgressIndicator(minHeight: 2),
      if (widget.error case final error?)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
  Widget _sidebar() => Container(
    decoration: _surface(context, 24),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    child: ListView(
      children: [
        for (final c in _Category.values)
          Padding(padding: const EdgeInsets.only(bottom: 4), child: _navRow(c)),
        if (_tags.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Divider(height: 1, color: context.colors.borderGlass),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.sell_outlined,
                  size: 19,
                  color: context.colors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Text(
                  context.l10n.noteTagsLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          for (final tag in _tags)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _tagChip(tag),
                    ),
                  ),
                  Text(
                    '${widget.items.where((r) => r.tags.contains(tag)).length}',
                    style: _muted(context),
                  ),
                ],
              ),
            ),
        ],
      ],
    ),
  );

  Widget _navRow(_Category c) => Material(
    color: _category == c
        ? context.colors.primary.withValues(alpha: .13)
        : Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: _category == c
            ? context.colors.primary.withValues(alpha: .22)
            : Colors.transparent,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _category = c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
        child: Row(
          children: [
            Icon(
              _categoryIcon(c),
              size: 21,
              color: context.colors.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(_label(c), style: const TextStyle(fontSize: 13)),
            ),
            const SizedBox(width: 4),
            Text('${_count(c)}', style: _muted(context)),
          ],
        ),
      ),
    ),
  );

  Widget _filterChip(
    String label,
    bool selected,
    VoidCallback onTap, {
    IconData? icon,
  }) => Material(
    color: selected
        ? context.colors.primary.withValues(alpha: .12)
        : context.colors.surfaceGlass,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected
            ? context.colors.primary.withValues(alpha: .3)
            : context.colors.borderGlass,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: selected
                      ? context.colors.primary
                      : context.colors.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tagChip(String tag) => _filterChip(
    '# $tag',
    _tag == tag,
    () => setState(() => _tag = _tag == tag ? null : tag),
  );

  Widget _toolbar() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: _surface(context, 12),
            child: IconButton(
              key: const ValueKey('resources.sidebar.toggle'),
              tooltip: _showSidebar
                  ? context.l10n.resourceHideSidebar
                  : context.l10n.resourceShowSidebar,
              onPressed: () => setState(() => _showSidebar = !_showSidebar),
              icon: Icon(
                _showSidebar ? Icons.menu_open : Icons.view_sidebar_outlined,
                size: 20,
              ),
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _searchBackdrop(
              TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: context.l10n.resourceSearch,
                  isDense: true,
                  prefixIcon: Icon(
                    Icons.search,
                    size: 21,
                    color: context.colors.onSurfaceVariant,
                  ),
                  filled: true,
                  fillColor: context.colors.surfaceBright.withValues(
                    alpha: .64,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: context.colors.inputBorderGlass,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: context.colors.primary),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _addMenu(),
        ],
      ),
      if (ProjectResourceViewScope.maybeOf(context) == null) ...[
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ProjectResourceViewControls(controller: _localView, size: 40),
        ),
      ],
    ],
  );
  Widget _searchBackdrop(Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: ValueListenableBuilder<bool>(
      valueListenable: SettingsService.hasBlur,
      builder: (context, blur, child) => BackdropFilter(
        key: const ValueKey('resources.search.blur'),
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        enabled: blur,
        child: child,
      ),
      child: child,
    ),
  );

  Widget _addMenu() => PopupMenuButton<String>(
    key: const ValueKey('resource.add'),
    enabled: !widget.busy,
    tooltip: context.l10n.resourceAddFile,
    onSelected: (action) => widget.onAction(action),
    color: context.colors.surfaceContainer,
    surfaceTintColor: Colors.transparent,
    elevation: 10,
    menuPadding: const EdgeInsets.all(6),
    position: PopupMenuPosition.under,
    offset: const Offset(0, 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.colors.borderGlass),
    ),
    itemBuilder: (_) => [
      _addMenuItem(
        'note',
        Icons.description_outlined,
        context.l10n.resourceNewNote,
      ),
      _addMenuItem(
        'create',
        Icons.share_outlined,
        context.l10n.resourceNewCanvas,
      ),
      const PopupMenuDivider(),
      _addMenuItem(
        'image',
        Icons.image_outlined,
        context.l10n.resourceAddImage,
      ),
      _addMenuItem(
        'table',
        Icons.table_chart_outlined,
        context.l10n.resourceAddTable,
      ),
      _addMenuItem(
        'import',
        Icons.file_upload_outlined,
        context.l10n.resourceAddFile,
      ),
      const PopupMenuDivider(),
      _addMenuItem(
        'link',
        Icons.add_link_outlined,
        context.l10n.resourceLinkExisting,
      ),
    ],
    child: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          colors: context.colors.usesOriginalDarkAccent
              ? const [Color(0xFFDDA271), Color(0xFFB8734B)]
              : context.colors.vibrantGradient.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: context.colors.primary.withValues(alpha: .4)),
      ),
      child: Icon(
        Icons.add,
        color: context.colors.usesOriginalDarkAccent
            ? context.colors.surfaceDim
            : context.colors.onAccentFill,
        size: 25,
      ),
    ),
  );

  PopupMenuItem<String> _addMenuItem(
    String value,
    IconData icon,
    String label,
  ) => PopupMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 20, color: context.colors.onSurfaceVariant),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: context.colors.onSurface),
          ),
        ),
      ],
    ),
  );

  Widget _content(double width) {
    final items = _filtered;
    final pinned = items.where((r) => widget.pinned.contains(r.key)).toList();
    final rest = items.where((r) => !widget.pinned.contains(r.key)).toList();
    return CustomScrollView(
      key: const PageStorageKey('project.resource.cards'),
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: _headerHeight + 8)),

        if (pinned.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _showPinned = !_showPinned),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.push_pin_outlined,
                      size: 19,
                      color: context.colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.l10n.resourcePinned,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      _showPinned
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_showPinned || _query.isNotEmpty || _tag != null)
            _cards(pinned, width, pinned: true),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _label(_category),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text('${items.length}', style: _muted(context)),
              ],
            ),
          ),
        ),
        if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _categoryIcon(_category),
                      size: 36,
                      color: context.colors.onSurfaceVariant.withValues(
                        alpha: .5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.items.isEmpty
                          ? context.l10n.projectNoResources
                          : context.l10n.resourceNoMatches,
                      textAlign: TextAlign.center,
                      style: _muted(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (rest.isNotEmpty) _cards(rest, width),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _cards(
    List<ProjectResource> items,
    double width, {
    bool pinned = false,
  }) {
    Widget card(ProjectResource r) => _ResourceCard(
      key: ValueKey(r.key),
      resource: r,
      icon: _categoryIcon(_type(r)),
      typeLabel: _label(_type(r)),
      pinned: widget.pinned.contains(r.key),
      list: !_grid,
      busy: widget.busy,
      cache: widget.cache,
      attachments: widget.attachments,
      onAction: (action) => widget.onAction(action, r),
    );
    if (!_grid) {
      return SliverList.separated(
        itemCount: items.length,
        itemBuilder: (_, i) => card(items[i]),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
      );
    }
    final count = math.max(
      1,
      math.min(
        pinned ? 2 : 4,
        ((width + 12) / (width >= 680 ? 240 : 190)).floor(),
      ),
    );
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SliverGrid.builder(
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: count,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent:
            (pinned && items.every((r) => r.tags.isEmpty) ? 210 : 244) +
            math.max(0, textScale - 1) * 110,
      ),
      itemBuilder: (_, i) => card(items[i]),
    );
  }
}

TextStyle _muted(BuildContext context) => TextStyle(
  fontSize: 12,
  color: context.colors.isDark
      ? const Color(0xFFA8A09D)
      : context.colors.onSurfaceVariant,
);
BoxDecoration _surface(BuildContext context, double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: context.colors.borderGlass),
  gradient: LinearGradient(
    colors: context.colors.isDark
        ? const [Color(0xFF211F1F), Color(0xFF171616)]
        : [context.colors.surface, context.colors.surfaceContainerLow],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);

class _ResourceCard extends StatefulWidget {
  const _ResourceCard({
    super.key,
    required this.resource,
    required this.icon,
    required this.typeLabel,
    required this.pinned,
    required this.list,
    required this.busy,
    required this.cache,
    required this.onAction,
    this.attachments,
  });
  final ProjectResource resource;
  final IconData icon;
  final String typeLabel;
  final bool pinned, list, busy;
  final CanvasAttachmentCache cache;
  final CanvasAttachmentsApi? attachments;
  final Future<void> Function(String) onAction;
  @override
  State<_ResourceCard> createState() => _ResourceCardState();
}

class _ResourceCardState extends State<_ResourceCard> {
  bool _hover = false;
  bool get _hasPreview =>
      widget.resource.kind == ResourceKind.canvas ||
      (widget.resource.kind == ResourceKind.file &&
          !widget.resource.linked &&
          (widget.resource.fileType == ResourceFileType.image ||
              widget.resource.fileType == ResourceFileType.table));

  Widget _preview() {
    final r = widget.resource;
    if (r.canvasPreview case final data?) {
      return CanvasThumbnail.document(CanvasBoardDocument(jsonEncode(data)));
    }
    if (r.kind == ResourceKind.file &&
        widget.attachments != null &&
        !r.linked) {
      return IgnorePointer(
        child: CanvasAttachmentPreview(
          path: r.path,
          read: widget.attachments!.readAttachment,
          cache: widget.cache,
          modifiedAt: r.modifiedAt,
          imageFit: BoxFit.cover,
        ),
      );
    }
    return Center(
      child: Icon(
        widget.icon,
        size: 38,
        color: context.colors.onSurfaceVariant.withValues(alpha: .65),
      ),
    );
  }

  Widget _menu(BuildContext context) => PopupMenuButton<String>(
    enabled: !widget.busy,
    color: context.colors.surfaceContainer,
    surfaceTintColor: Colors.transparent,
    elevation: 10,
    menuPadding: const EdgeInsets.all(6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.colors.borderGlass),
    ),
    position: PopupMenuPosition.under,
    onSelected: widget.onAction,
    tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
    icon: Icon(
      Icons.more_vert,
      size: 20,
      color: context.colors.onSurfaceVariant,
    ),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'pin',
        child: _menuLabel(
          Icons.push_pin_outlined,
          widget.pinned ? context.l10n.resourceUnpin : context.l10n.resourcePin,
        ),
      ),
      if (widget.resource.kind == ResourceKind.canvas)
        PopupMenuItem(
          value: 'extend',
          child: _menuLabel(
            Icons.account_tree_outlined,
            context.l10n.resourceExtendCanvas,
          ),
        ),
      if (widget.resource.available)
        PopupMenuItem(
          value: 'copy',
          child: _menuLabel(Icons.copy_outlined, context.l10n.resourceCopy),
        ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'detach',
        child: _menuLabel(
          Icons.link_off_outlined,
          context.l10n.resourceDetach,
          destructive: true,
        ),
      ),
    ],
  );

  Widget _menuLabel(IconData icon, String label, {bool destructive = false}) =>
      Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: destructive
                ? (context.colors.isDark
                      ? const Color(0xFFED857A)
                      : Theme.of(context).colorScheme.error)
                : context.colors.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: destructive
                    ? (context.colors.isDark
                          ? const Color(0xFFED857A)
                          : Theme.of(context).colorScheme.error)
                    : context.colors.onSurface,
              ),
            ),
          ),
        ],
      );

  String _metadata(BuildContext context) {
    if (!widget.resource.available) return context.l10n.resourceUnavailable;
    final date = widget.resource.modifiedAt;
    return date == null
        ? widget.typeLabel
        : '${widget.typeLabel} · ${MaterialLocalizations.of(context).formatShortDate(date)}';
  }

  Widget _tags() => Wrap(
    spacing: 5,
    runSpacing: 4,
    children: [
      for (final tag in widget.resource.tags.take(2))
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: context.colors.secondary.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '# $tag',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: context.colors.secondary),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final r = widget.resource;
    final title = Text(
      r.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 14,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: context.colors.onSurface,
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: _surface(context, 16).copyWith(border: null),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hover
                ? context.colors.primary.withValues(alpha: .35)
                : context.colors.borderGlass,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.busy || !r.available
                ? null
                : () => widget.onAction('open'),
            child: widget.list
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 70,
                          height: 64,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: _preview(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              if (r.tags.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                _tags(),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                _metadata(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _muted(context),
                              ),
                            ],
                          ),
                        ),
                        if (widget.pinned)
                          Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.push_pin,
                              size: 15,
                              color: context.colors.primary,
                            ),
                          ),
                        _menu(context),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_hasPreview)
                        SizedBox(
                          height: 105,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _preview(),
                              Positioned(
                                left: 10,
                                top: 10,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: context.colors.surface.withValues(
                                      alpha: .8,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: context.colors.borderGlass,
                                    ),
                                  ),
                                  child: Icon(
                                    widget.icon,
                                    size: 18,
                                    color: context.colors.onSurface,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: _menu(context),
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 0, 0),
                          child: Row(
                            children: [
                              Icon(
                                widget.icon,
                                size: 26,
                                color: r.path.toLowerCase().endsWith('.pdf')
                                    ? (context.colors.isDark
                                          ? const Color(0xFFED857A)
                                          : Theme.of(context).colorScheme.error)
                                    : context.colors.onSurfaceVariant,
                              ),
                              const Spacer(),
                              _menu(context),
                            ],
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              if (r.tags.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                _tags(),
                              ],
                              if (!_hasPreview &&
                                  r.tags.isEmpty &&
                                  r.previewText?.trim().isNotEmpty == true) ...[
                                const SizedBox(height: 8),
                                Flexible(
                                  child: Text(
                                    r.previewText!.trim(),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: _muted(
                                      context,
                                    ).copyWith(height: 1.45),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _metadata(context),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _muted(context),
                                    ),
                                  ),
                                  if (widget.pinned)
                                    Tooltip(
                                      message: context.l10n.resourceUnpin,
                                      child: InkWell(
                                        onTap: widget.busy
                                            ? null
                                            : () => widget.onAction('pin'),
                                        child: Padding(
                                          padding: EdgeInsets.only(left: 8),
                                          child: Icon(
                                            Icons.push_pin,
                                            size: 17,
                                            color: context.colors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
