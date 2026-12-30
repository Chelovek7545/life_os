part of 'markdown_notes_panel.dart';

extension _ResourceLibraryBrowser on _MarkdownNotesPanelState {
  LibraryFolderSource? get _source => widget.libraryFolders[_kind];
  String get _root => _kind == LibraryFilter.notes
      ? widget.state.vaultPath
      : _source?.root ?? '';
  String get _folder =>
      _directory != null &&
          (p.equals(_root, _directory!) || p.isWithin(_root, _directory!))
      ? _directory!
      : _root;
  Set<String> get _browserDirectories {
    if (_kind == LibraryFilter.notes) return _directories;
    final list = _source?.directories ?? const <String>[];
    if (!identical(list, _sourceDirectoryList) ||
        _sourceDirectoryRoot != _root) {
      _sourceDirectoryList = list;
      _sourceDirectoryRoot = _root;
      _sourceDirectorySet = list.toSet();
    }
    return _sourceDirectorySet;
  }

  void _navigate(
    LibraryFilter kind,
    String? directory, {
    bool remember = true,
  }) {
    _update(() {
      if (remember) {
        _back.add((kind: _kind, directory: _directory));
        if (_back.length > 100) _back.removeAt(0);
        _forward.clear();
      }
      _kind = kind;
      final root = kind == LibraryFilter.notes
          ? widget.state.vaultPath
          : widget.libraryFolders[kind]?.root;
      _directory =
          kind == LibraryFilter.all ||
              directory == null ||
              root != null && p.equals(root, directory)
          ? null
          : p.normalize(directory);
      _selectedPath = null;
    });
    final open = widget.libraryFolders[kind]?.onOpen;
    if (open != null) unawaited(open().catchError((Object _) {}));
  }

  void _history(bool back) {
    final source = back ? _back : _forward;
    final target = back ? _forward : _back;
    if (source.isEmpty) return;
    target.add((kind: _kind, directory: _directory));
    final location = source.removeLast();
    _navigate(location.kind, location.directory, remember: false);
  }

  Future<void> _browserCreateFolder([LibraryFilter? collection]) async {
    var kind = collection ?? _kind;
    if (kind == LibraryFilter.all) {
      final selected = await showDialog<LibraryFilter>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.l10n.newNotesFolder),
          children: [
            for (final entry in [
              LibraryFilter.notes,
              LibraryFilter.links,
              LibraryFilter.other,
            ])
              if (entry == LibraryFilter.notes
                  ? widget.onCreateFolder != null
                  : widget.libraryFolders[entry]?.createFolder != null)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, entry),
                  child: ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(
                      entry == LibraryFilter.other
                          ? context.l10n.canvasFiles
                          : _label(entry),
                    ),
                  ),
                ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      kind = selected;
    }
    final source = widget.libraryFolders[kind];
    final root = kind == LibraryFilter.notes
        ? widget.state.vaultPath
        : source?.root ?? '';
    final create = kind == LibraryFilter.notes
        ? widget.onCreateFolder
        : source?.createFolder;
    if (create == null || root.isEmpty || !mounted) return;
    final parent = kind == _kind ? _folder : root;
    final path = await showCreateMarkdownFolderDialog(
      context,
      onCreate: (name) => create(parent, name),
    );
    if (path != null && mounted) _navigate(kind, parent);
  }

  String _label(LibraryFilter kind) => switch (kind) {
    LibraryFilter.all => 'All',
    LibraryFilter.notes => 'Notes',
    LibraryFilter.tables => 'Tables',
    LibraryFilter.photo => 'Photo',
    LibraryFilter.links => 'Links',
    LibraryFilter.other => 'Other',
    LibraryFilter.obsidian => 'Obsidian',
  };
  IconData _icon(LibraryFilter kind) => switch (kind) {
    LibraryFilter.all => Icons.done_all_rounded,
    LibraryFilter.notes => Icons.description_outlined,
    LibraryFilter.tables => Icons.table_chart_outlined,
    LibraryFilter.photo => Icons.image_outlined,
    LibraryFilter.links => Icons.link_rounded,
    LibraryFilter.other => Icons.layers_outlined,
    LibraryFilter.obsidian => Icons.account_tree_outlined,
  };

  Future<void> _addResource(LibraryFilter kind) async {
    if (kind == LibraryFilter.notes) {
      await _create(
        directory: _kind == LibraryFilter.notes
            ? _folder
            : widget.state.vaultPath,
      );
    } else {
      final source = widget.libraryFolders[kind];
      if (source != null) {
        await source.createItem?.call(kind == _kind ? _folder : source.root);
      }
    }
  }

  Widget _newResourceButton() {
    if (!widget.libraryFolders.values.any(
      (source) => source.createItem != null,
    )) {
      return IconButton.filled(
        key: const ValueKey('markdown-create'),
        tooltip: context.l10n.resourceNewNote,
        style: IconButton.styleFrom(backgroundColor: context.colors.accentFill),
        onPressed: widget.onCreate == null || _creating
            ? null
            : () => _addResource(LibraryFilter.notes),
        icon: Icon(Icons.add, color: context.colors.onAccentFill),
      );
    }
    return PopupMenuButton<LibraryFilter>(
      key: const ValueKey('library-create-resource'),
      tooltip: context.l10n.libraryAddResource,
      onSelected: _addResource,
      itemBuilder: (_) => [
        if (widget.onCreate != null)
          PopupMenuItem(
            value: LibraryFilter.notes,
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(context.l10n.resourceNewNote),
            ),
          ),
        if (widget.libraryFolders[LibraryFilter.links]?.createItem != null)
          PopupMenuItem(
            value: LibraryFilter.links,
            child: ListTile(
              leading: const Icon(Icons.add_link),
              title: Text(context.l10n.newLink),
            ),
          ),
        if (widget.libraryFolders[LibraryFilter.other]?.createItem != null)
          PopupMenuItem(
            value: _kind == LibraryFilter.photo || _kind == LibraryFilter.tables
                ? _kind
                : LibraryFilter.other,
            child: ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: Text(context.l10n.resourceUpload),
            ),
          ),
      ],
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: context.colors.accentFill,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: context.colors.primaryContainer.withValues(alpha: .16),
              blurRadius: 16,
            ),
          ],
        ),
        child: Icon(
          Icons.add,
          color: context.colors.isDark
              ? Colors.white
              : context.colors.onAccentFill,
          size: 28,
        ),
      ),
    );
  }

  Widget _browserHeader(double width) {
    final wide = width >= 1050;
    final title = Row(
      children: [
        HeaderGlass(
          radius: 16,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: context.colors.primaryContainer.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.folder_outlined,
              color: context.colors.primaryContainer,
              size: 29,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.resourceNotes,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: _ink(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.librarySubtitle,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _muted(context)),
              ),
            ],
          ),
        ),
      ],
    );
    final search = HeaderGlass(
      key: const ValueKey('library-search-glass'),
      radius: 0,
      child: TextField(
        key: const ValueKey('markdown-search'),
        controller: _search,
        style: TextStyle(color: _ink(context)),
        onChanged: (_) => _update(() {}),
        decoration: InputDecoration(
          hintText: context.l10n.librarySearchHint,
          hintStyle: TextStyle(color: _muted(context)),
          isDense: true,
          filled: true,
          fillColor: context.colors.inputGlass,
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 22,
            color: _muted(context),
          ),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: context.l10n.clearSearch,
                  onPressed: () => _update(_search.clear),
                  icon: const Icon(Icons.close, size: 18),
                ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: context.colors.borderGlass),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: context.colors.borderGlass),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: context.colors.primaryContainer),
          ),
        ),
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HeaderGlass(
          child: IconButton.outlined(
            key: const ValueKey('library-create-folder'),
            tooltip: context.l10n.newNotesFolder,
            onPressed:
                (_kind == LibraryFilter.all
                    ? widget.onCreateFolder == null &&
                          !widget.libraryFolders.values.any(
                            (source) => source.createFolder != null,
                          )
                    : _kind == LibraryFilter.notes
                    ? widget.onCreateFolder == null
                    : _source?.createFolder == null)
                ? null
                : _browserCreateFolder,
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ),
        const SizedBox(width: 10),
        _newResourceButton(),
      ],
    );
    final categories = <Widget>[
      for (final kind in [
        LibraryFilter.all,
        LibraryFilter.notes,
        LibraryFilter.tables,
        LibraryFilter.photo,
        LibraryFilter.links,
        LibraryFilter.other,
        if (widget.libraryFolders.containsKey(LibraryFilter.obsidian))
          LibraryFilter.obsidian,
      ])
        HeaderGlass(
          child: ChoiceChip(
            key: ValueKey('library-filter-${kind.name}'),
            selected: _kind == kind,
            label: Text(_label(kind)),
            avatar: kind == LibraryFilter.obsidian
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset(
                      'assets/icons/obsidian.png',
                      width: 18,
                      height: 18,
                      excludeFromSemantics: true,
                    ),
                  )
                : Icon(
                    _icon(kind),
                    size: 18,
                    color: _kind == kind
                        ? context.colors.primaryContainer
                        : _muted(context),
                  ),
            labelStyle: TextStyle(color: _ink(context)),
            showCheckmark: false,
            shape: const StadiumBorder(),
            side: BorderSide(
              color: _kind == kind
                  ? context.colors.primaryContainer
                  : context.colors.borderGlass,
            ),
            selectedColor: context.colors.primaryContainer.withValues(
              alpha: .20,
            ),
            backgroundColor: context.colors.surfaceContainerLow.withValues(
              alpha: .72,
            ),
            onSelected: (_) => _navigate(kind, null),
          ),
        ),
      if (widget.libraryTrash case final trash?)
        HeaderGlass(
          child: StreamBuilder<bool>(
            stream: trash.nonempty,
            builder: (context, snapshot) {
              final nonempty = snapshot.data ?? false;
              return ActionChip(
                key: const ValueKey('resource-trash-open'),
                tooltip: context.l10n.resourceTrash,
                label: const Text('Trash'),
                avatar: Icon(
                  nonempty
                      ? Icons.delete_rounded
                      : Icons.delete_outline_rounded,
                  size: 18,
                  color: nonempty
                      ? context.colors.primaryContainer
                      : _muted(context),
                ),
                labelStyle: TextStyle(color: _ink(context)),
                shape: const StadiumBorder(),
                side: BorderSide(color: context.colors.borderGlass),
                backgroundColor: context.colors.surfaceContainerLow.withValues(
                  alpha: .72,
                ),
                onPressed: trash.onOpen,
              );
            },
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 24),
              SizedBox(width: 300, child: search),
              const SizedBox(width: 12),
              actions,
            ],
          )
        else ...[
          title,
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 10),
              actions,
            ],
          ),
        ],
        const SizedBox(height: 22),
        if (width < 700)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: category,
                  ),
              ],
            ),
          )
        else
          Wrap(spacing: 10, runSpacing: 10, children: categories),
        const SizedBox(height: 20),
        _browserToolbar(width),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _toolFrame(Widget child, {Key? key}) => HeaderGlass(
    child: Material(
      key: key,
      color: context.colors.surfaceBright.withValues(alpha: .72),
      shape: StadiumBorder(
        side: BorderSide(color: context.colors.inputBorderGlass),
      ),
      clipBehavior: Clip.antiAlias,
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: _ink(context),
            minimumSize: const Size(42, 42),
          ),
        ),
        child: child,
      ),
    ),
  );

  Widget _browserToolbar(double width) {
    final navigation = _toolFrame(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('library-back'),
            tooltip: context.l10n.back,
            onPressed: _back.isEmpty ? null : () => _history(true),
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            key: const ValueKey('library-forward'),
            tooltip: context.l10n.libraryForward,
            onPressed: _forward.isEmpty ? null : () => _history(false),
            icon: const Icon(Icons.chevron_right),
          ),
          IconButton(
            key: const ValueKey('library-up'),
            tooltip: context.l10n.libraryUp,
            onPressed: _kind == LibraryFilter.all || p.equals(_folder, _root)
                ? null
                : () => _navigate(_kind, p.dirname(_folder)),
            icon: const Icon(Icons.arrow_upward_rounded, size: 20),
          ),
        ],
      ),
    );
    final path = HeaderGlass(
      key: const ValueKey('library-path-glass'),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: context.colors.isDark
              ? Colors.black.withValues(alpha: .16)
              : context.colors.inputGlass,
          border: Border.all(
            color: (context.colors.isDark
                ? const Color(0xFF3A3838)
                : context.colors.inputBorderGlass),
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(Icons.folder_outlined, color: _muted(context), size: 21),
            const SizedBox(width: 10),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _browserBreadcrumb(
                      _root,
                      _kind == LibraryFilter.all
                          ? context.l10n.resourceAll
                          : _label(_kind),
                      root: true,
                    ),
                    if (_kind != LibraryFilter.all && !p.equals(_folder, _root))
                      for (final segment in _breadcrumbPaths()) ...[
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: _muted(context),
                        ),
                        _browserBreadcrumb(segment, p.basename(segment)),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final tools = Wrap(
      key: const ValueKey('library-tools'),
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final action in widget.libraryActions.take(1)) _toolFrame(action),
        if (widget.libraryActions.length > 1)
          _toolFrame(widget.libraryActions.last),
        _toolFrame(
          PopupMenuButton<String>(
            tooltip: context.l10n.resourceSort,
            initialValue: _librarySort,
            onSelected: (value) => _update(() => _librarySort = value),
            itemBuilder: (_) => [
              for (final value in ['updated', 'name', 'type'])
                CheckedPopupMenuItem(
                  value: value,
                  checked: value == _librarySort,
                  child: Text(_sortLabel(value)),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert, size: 20, color: _muted(context)),
                  if (width >= 500) ...[
                    const SizedBox(width: 6),
                    Text(
                      _sortLabel(_librarySort),
                      style: TextStyle(color: _ink(context)),
                    ),
                    Icon(Icons.expand_more, size: 18, color: _muted(context)),
                  ],
                ],
              ),
            ),
          ),
        ),
        _toolFrame(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const ValueKey('library-grid'),
                tooltip: context.l10n.resourceGridView,
                isSelected: !_libraryList,
                selectedIcon: Icon(
                  Icons.grid_view_rounded,
                  color: context.colors.primaryContainer,
                ),
                onPressed: () => _update(() => _libraryList = false),
                icon: const Icon(Icons.grid_view_rounded),
              ),
              Container(
                width: 1,
                height: 22,
                color: context.colors.inputBorderGlass,
              ),
              IconButton(
                key: const ValueKey('library-list'),
                tooltip: context.l10n.resourceListView,
                isSelected: _libraryList,
                selectedIcon: Icon(
                  Icons.view_list_outlined,
                  color: context.colors.primaryContainer,
                ),
                onPressed: () => _update(() => _libraryList = true),
                icon: const Icon(Icons.view_list_outlined),
              ),
            ],
          ),
        ),
        ..._propertyFilterControls(width < 700 ? (width - 8) / 2 : width),
      ],
    );
    // Filters and actions share a single wrapping toolbar on every window width.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            navigation,
            const SizedBox(width: 10),
            Expanded(child: path),
          ],
        ),
        const SizedBox(height: 12),
        tools,
      ],
    );
  }

  List<String> _breadcrumbPaths() {
    var current = _root;
    return [
      for (final part in p.split(p.relative(_folder, from: _root)))
        current = p.join(current, part),
    ];
  }

  Widget _browserBreadcrumb(String path, String label, {bool root = false}) =>
      _browserDropTarget(
        path,
        builder: (accepting) => TextButton(
          key: root
              ? const ValueKey('library-root')
              : ValueKey('library-path:$path'),
          style: TextButton.styleFrom(
            foregroundColor: accepting
                ? context.colors.primaryContainer
                : _ink(context),
            disabledForegroundColor: _ink(context),
            backgroundColor: accepting
                ? context.colors.primaryContainer.withValues(alpha: .16)
                : null,
          ),
          onPressed: _kind == LibraryFilter.all
              ? null
              : () => _navigate(_kind, root ? null : path),
          child: Text(label),
        ),
      );

  String _sortLabel(String value) => switch (value) {
    'name' => context.l10n.resourceSortName,
    'type' => context.l10n.resourceSortType,
    _ => context.l10n.resourceSortUpdated,
  };

  Widget _buildLibraryBrowser(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final recursive =
        query.isNotEmpty || _tagFilter != null || _projectFilter != null;
    bool matches(
      String search,
      List<String> tags,
      List<String> projects,
      String? directory,
    ) =>
        search.toLowerCase().contains(query) &&
        (_tagFilter == null || tags.contains(_tagFilter)) &&
        (_projectFilter == null || projects.contains(_projectFilter)) &&
        (_kind == LibraryFilter.all ||
            (directory == null
                ? p.equals(_folder, _root)
                : p.equals(directory, _folder) ||
                      recursive && p.isWithin(_folder, directory)));
    final entries = <({VaultNote? note, LibraryItem? item})>[
      if (_kind == LibraryFilter.all || _kind == LibraryFilter.notes)
        for (final note in widget.state.notes)
          if (matches(
            '${note.title} ${note.relativePath} ${note.content}',
            _properties.properties(note).tags,
            _properties.properties(note).projects,
            p.dirname(note.absolutePath),
          ))
            (note: note, item: null),
      for (final item in widget.libraryItems!)
        if (((_kind == LibraryFilter.all &&
                    item.kind != LibraryFilter.obsidian) ||
                item.kind == _kind) &&
            matches(item.searchText, item.tags, item.projects, item.directory))
          (note: null, item: item),
    ];
    String title(({VaultNote? note, LibraryItem? item}) e) =>
        e.note?.title ?? e.item!.title;
    entries.sort(
      (a, b) => switch (_librarySort) {
        'name' => title(a).toLowerCase().compareTo(title(b).toLowerCase()),
        'type' =>
          (a.item?.kind.index ?? LibraryFilter.notes.index).compareTo(
                    b.item?.kind.index ?? LibraryFilter.notes.index,
                  ) !=
                  0
              ? (a.item?.kind.index ?? LibraryFilter.notes.index).compareTo(
                  b.item?.kind.index ?? LibraryFilter.notes.index,
                )
              : title(a).compareTo(title(b)),
        _ => (b.note?.modifiedAt ?? b.item!.modifiedAt).compareTo(
          a.note?.modifiedAt ?? a.item!.modifiedAt,
        ),
      },
    );
    final folders = _kind == LibraryFilter.all
        ? <String>[]
        : (_browserDirectories
              .where(
                (path) => (query.isEmpty
                    ? p.equals(p.dirname(path), _folder)
                    : p.isWithin(_folder, path) &&
                          p.basename(path).toLowerCase().contains(query)),
              )
              .toList()
            ..sort(
              (a, b) => p
                  .basename(a)
                  .toLowerCase()
                  .compareTo(p.basename(b).toLowerCase()),
            ));
    _folderCounts.clear();
    _folderChildCounts.clear();
    if (folders.isNotEmpty) {
      void count(String directory) {
        var current = p.normalize(directory);
        while (p.isWithin(_root, current)) {
          _folderCounts.update(
            current,
            (value) => value + 1,
            ifAbsent: () => 1,
          );
          current = p.dirname(current);
        }
      }

      if (_kind == LibraryFilter.notes) {
        for (final note in widget.state.notes) {
          count(p.dirname(note.absolutePath));
        }
      } else {
        for (final item in widget.libraryItems!) {
          if (item.kind == _kind && item.directory != null) {
            count(item.directory!);
          }
        }
      }
      for (final directory in _browserDirectories) {
        _folderChildCounts.update(
          p.normalize(p.dirname(directory)),
          (value) => value + 1,
          ifAbsent: () => 1,
        );
      }
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = math.max(1, (width / 285).floor());
        return ScrollTooltipGuard(
          controller: _libraryScroll,
          child: CustomScrollView(
            key: const ValueKey('markdown-gallery'),
            controller: _libraryScroll,
            slivers: [
              PinnedHeaderSliver(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Match the Canvases panel: one stationary gradient behind the
                    // transparent header, extending 24 dp below its actual height.
                    Positioned.fill(
                      bottom: -24,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          key: const ValueKey('library-header-gradient'),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                context.colors.surfaceDim,
                                context.colors.surfaceDim.withValues(
                                  alpha: .85,
                                ),
                                context.colors.surfaceDim.withValues(
                                  alpha: .48,
                                ),
                                context.colors.surfaceDim.withValues(alpha: 0),
                              ],
                              stops: const [0, .35, .76, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    BackdropGroup(
                      child: ConstrainedBox(
                        key: const ValueKey('library-header-surface'),
                        constraints: BoxConstraints(
                          maxHeight: math.max(120, constraints.maxHeight * .68),
                        ),
                        child: ScrollConfiguration(
                          behavior: const MaterialScrollBehavior(),
                          child: SingleChildScrollView(
                            primary: false,
                            child: KeyedSubtree(
                              key: const ValueKey('library-header'),
                              child: _browserHeader(width),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.state.isLoading || _source?.isLoading == true)
                const SliverToBoxAdapter(child: LinearProgressIndicator()),
              for (final error in [
                ...widget.libraryMessages,
                ?_source?.error,
                if (widget.state.error != null) widget.state.error!,
              ])
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(error),
                  ),
                ),
              if (folders.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 20),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: math.max(
                        88,
                        MediaQuery.textScalerOf(context).scale(16) * 1.6 +
                            MediaQuery.textScalerOf(context).scale(12) * 1.5 +
                            44,
                      ),
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _browserFolder(folders[index]),
                      childCount: folders.length,
                    ),
                  ),
                ),
              if (entries.isEmpty && folders.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: Text(context.l10n.resourceNoMatches)),
                  ),
                ),
              if (_libraryList)
                SliverList.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => SizedBox(
                    height:
                        92 *
                        MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.7),
                    child: _browserEntry(entries[index]),
                  ),
                )
              else
                SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent:
                        250 *
                        MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _browserEntry(entries[index]),
                    childCount: entries.length,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    );
  }

  Widget _browserFolder(String path) {
    final count = _folderCounts[p.normalize(path)] ?? 0;
    Widget surface(bool accepting) => _MarkdownFolderCard(
      key: ValueKey(path),
      path: path,
      dropHighlighted: accepting,
      compact: true,
      count: count,
      countLabel: _kind == LibraryFilter.notes
          ? null
          : context.l10n.libraryItemCount(count),
      folderCount: _folderChildCounts[p.normalize(path)] ?? 0,
      onOpen: () => _navigate(_kind, path),
      onContextMenu:
          _source?.renameFolder == null && _source?.deleteFolder == null
          ? null
          : (position) => _folderMenu(path, position),
    );
    return _browserDropTarget(path, builder: surface);
  }

  Future<void> _folderMenu(String path, Offset position) async {
    final source = _source;
    if (_organizing || source == null) return;
    final box =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final point = box.globalToLocal(position);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromSize(point & Size.zero, box.size),
      items: [
        if (source.renameFolder != null)
          PopupMenuItem(
            value: 'rename',
            child: ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: Text(context.l10n.resourceRenameFolder),
            ),
          ),
        if (source.deleteFolder != null)
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(context.l10n.resourceDeleteFolder),
            ),
          ),
      ],
    );
    if (action == null || !mounted) return;
    _update(() => _organizing = true);
    try {
      if (action == 'rename') {
        final next = await showCreateMarkdownFolderDialog(
          context,
          initialName: p.basename(path),
          onCreate: (name) => source.renameFolder!(path, name),
        );
        if (next != null && mounted) {
          String? rebase(String? value) => value == null
              ? null
              : p.equals(value, path)
              ? next
              : p.isWithin(path, value)
              ? p.join(next, p.relative(value, from: path))
              : value;
          _update(() {
            _directory = rebase(_directory);
            _selectedPath = rebase(_selectedPath);
            for (final history in [_back, _forward]) {
              for (var index = 0; index < history.length; index++) {
                final entry = history[index];
                history[index] = (
                  kind: entry.kind,
                  directory: rebase(entry.directory),
                );
              }
            }
          });
        }
      } else {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(context.l10n.resourceDeleteFolder),
            content: Text(
              context.l10n.resourceDeleteFolderPrompt(p.basename(path)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                key: const ValueKey('resource-folder-delete-confirm'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l10n.delete),
              ),
            ],
          ),
        );
        if (confirmed == true && await source.deleteFolder!(path) && mounted) {
          _update(() {
            _back.removeWhere(
              (entry) =>
                  entry.directory != null &&
                  (p.equals(path, entry.directory!) ||
                      p.isWithin(path, entry.directory!)),
            );
            _forward.removeWhere(
              (entry) =>
                  entry.directory != null &&
                  (p.equals(path, entry.directory!) ||
                      p.isWithin(path, entry.directory!)),
            );
          });
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.resourceFolderError(error.toString())),
          ),
        );
      }
    } finally {
      if (mounted) _update(() => _organizing = false);
    }
  }

  bool _canDropItem(LibraryItem item, String directory) =>
      _kind != LibraryFilter.all &&
      _root.isNotEmpty &&
      !_organizing &&
      item.onMove != null &&
      item.directory != null &&
      !p.equals(item.directory!, directory) &&
      (p.equals(_root, item.directory!) ||
          p.isWithin(_root, item.directory!)) &&
      (p.equals(_root, directory) ||
          _browserDirectories.any((path) => p.equals(path, directory))) &&
      (widget.libraryItems?.any((current) => current.id == item.id) ?? false);

  Future<void> _dropItem(LibraryItem item, String directory) async {
    if (!_canDropItem(item, directory)) return;
    _update(() => _organizing = true);
    try {
      await item.onMove!(directory);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) _update(() => _organizing = false);
    }
  }

  Widget _browserDropTarget(
    String path, {
    required Widget Function(bool) builder,
  }) => _kind == LibraryFilter.notes
      ? _folderDropTarget(path, builder: builder)
      : DragTarget<LibraryItem>(
          onWillAcceptWithDetails: (details) =>
              _canDropItem(details.data, path),
          onAcceptWithDetails: (details) => _dropItem(details.data, path),
          builder: (_, candidates, _) => builder(candidates.isNotEmpty),
        );

  Widget _browserEntry(({VaultNote? note, LibraryItem? item}) entry) {
    if (entry.item case final item?) {
      final card = KeyedSubtree(
        key: ValueKey(item.id),
        child: (_libraryList ? item.listBuilder ?? item.builder : item.builder)(
          context,
        ),
      );
      if (item.onMove == null) return card;
      return _LibraryItemDraggable(
        data: item,
        maxSimultaneousDrags: _organizing ? 0 : 1,
        feedback: Material(
          type: MaterialType.transparency,
          child: Container(
            width: 220,
            padding: const EdgeInsets.all(16),
            decoration: _tileDecoration(context, true),
            child: Row(
              children: [
                Icon(
                  _icon(item.kind),
                  size: 22,
                  color: context.colors.primaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodyMd.copyWith(
                      color: _ink(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: .35, child: card),
        child: card,
      );
    }
    final note = entry.note!;
    final menu = PopupMenuButton<String>(
      tooltip: context.l10n.noteActions,
      icon: const Icon(Icons.more_horiz, size: 20),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            _open(note, editing: true);
          case 'rename':
            _rename(note);
          case 'move':
            _move(note);
          case 'delete':
            _delete(note);
          case 'path':
            Clipboard.setData(ClipboardData(text: note.absolutePath));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(context.l10n.edit)),
        if (widget.onRename != null)
          PopupMenuItem(value: 'rename', child: Text(context.l10n.rename)),
        if (widget.onMove != null)
          PopupMenuItem(
            value: 'move',
            child: Text(context.l10n.moveNoteToFolder),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'path',
          child: Row(
            children: [
              const Icon(Icons.content_copy_outlined, size: 18),
              const SizedBox(width: 10),
              Text(context.l10n.copyPath),
            ],
          ),
        ),
        if (widget.onDelete != null)
          PopupMenuItem(value: 'delete', child: Text(context.l10n.deleteNote)),
      ],
    );
    final card = _libraryList
        ? ResourceCard(
            key: ValueKey(note.absolutePath),
            title: note.title,
            label: 'Note',
            icon: Icons.description_outlined,
            modifiedAt: note.modifiedAt,
            tags: _properties.properties(note).tags,
            selected: _selectedPath == note.absolutePath,
            onTap: () => _open(note, editing: false),
            preview: _MarkdownPreview(text: note.content),
            list: _libraryList,
            menu: menu,
          )
        : _MarkdownFileCard(
            key: ValueKey(note.absolutePath),
            note: note,
            root: widget.state.vaultPath,
            tags: _properties.properties(note).tags,
            selected: _selectedPath == note.absolutePath,
            onOpen: ({required editing}) => _open(note, editing: editing),
            onRename: widget.onRename == null ? null : () => _rename(note),
            onMove: widget.onMove == null ? null : () => _move(note),
            onDelete: widget.onDelete == null || _deleting
                ? null
                : () => _delete(note),
          );
    return _MarkdownNoteDraggable(
      data: note,
      maxSimultaneousDrags: widget.onMove != null && !_organizing ? 1 : 0,
      feedback: _MarkdownNoteDragPreview(note: note),
      childWhenDragging: Opacity(opacity: .35, child: card),
      child: card,
    );
  }
}
