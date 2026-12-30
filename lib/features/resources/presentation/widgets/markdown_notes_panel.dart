import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/core/ui/scroll/scroll_tooltip_guard.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:path/path.dart' as p;
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'markdown_note_rename_dialog.dart';
import 'markdown_folder_dialog.dart';
import 'library_item.dart';
import 'resource_card.dart';

part 'resource_library_browser.dart';

Color _ink(BuildContext context) =>
    context.colors.isDark ? const Color(0xFFF4F3F2) : context.colors.onSurface;
Color _muted(BuildContext context) => context.colors.isDark
    ? const Color(0xFFB5B2B2)
    : context.colors.onSurfaceVariant;

BoxDecoration _tileDecoration(BuildContext context, bool highlighted) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: highlighted
            ? context.colors.primaryContainer
            : context.colors.neutralInk.withValues(alpha: .065),
        width: highlighted ? 1.2 : 1,
      ),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors:
            (!context.colors.isDark ||
                (highlighted && !context.colors.usesOriginalDarkAccent))
            ? [
                Color.alphaBlend(
                  context.colors.primaryContainer.withValues(
                    alpha: highlighted ? .10 : .025,
                  ),
                  context.colors.surface,
                ),
                context.colors.surfaceContainerLow,
                context.colors.surface,
              ]
            : highlighted
            ? [
                const Color(0xFF512A1C),
                const Color(0xFF171719),
                const Color(0xFF121214),
              ]
            : [
                const Color(0xFF242324),
                const Color(0xFF19191B),
                const Color(0xFF121214),
              ],
      ),
      boxShadow: [
        BoxShadow(
          color: highlighted
              ? context.colors.primaryContainer.withValues(alpha: .1)
              : Colors.black.withValues(alpha: .1),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
    );

class MarkdownNotesPanel extends StatefulWidget {
  const MarkdownNotesPanel({
    super.key,
    required this.state,
    required this.onOpen,
    this.onCreate,
    this.onRename,
    this.onDelete,
    this.onCreateFolder,
    this.onMove,
    this.projects,
    this.libraryItems,
    this.libraryActions = const [],
    this.libraryTrash,
    this.libraryMessages = const [],
    this.libraryFolders = const {},
    this.handleSystemBack = true,
  });
  final VaultState state;
  final ProjectsQueries? projects;
  final List<LibraryItem>? libraryItems;
  final List<Widget> libraryActions;
  final LibraryTrashAction? libraryTrash;
  final List<String> libraryMessages;
  final Map<LibraryFilter, LibraryFolderSource> libraryFolders;

  /// Disabled by a host while an embedded editor owns system Back.
  final bool handleSystemBack;
  final Future<void> Function(VaultNote, {required bool editing}) onOpen;
  final Future<VaultNote?> Function(String directory)? onCreate;
  final Future<String> Function(String directory, String name)? onCreateFolder;
  final Future<String> Function(String path, String directory)? onMove;
  final Future<String> Function(String path, String title)? onRename;
  final Future<void> Function(VaultNote)? onDelete;

  @override
  State<MarkdownNotesPanel> createState() => _MarkdownNotesPanelState();
}

class _MarkdownNotesPanelState extends State<MarkdownNotesPanel> {
  final _properties = NotePropertiesIndex();
  String? _tagFilter;
  String? _projectFilter;
  LibraryFilter _kind = LibraryFilter.all;
  bool get _showNotes =>
      _kind == LibraryFilter.all || _kind == LibraryFilter.notes;
  StreamSubscription<List<Project>>? _projectsSubscription;
  final _projectNames = <String, String>{};
  final _checkedProjects = <String>{};
  final _loadingProjects = <String>{};
  final _projectErrors = <String>{};
  int _projectsGeneration = 0;

  Iterable<String> get _referencedProjects => {
    ...widget.state.notes.expand(
      (note) => _properties.properties(note).projects,
    ),
    ...?widget.libraryItems?.expand((item) => item.projects),
  };

  void _watchProjects() {
    unawaited(_projectsSubscription?.cancel());
    _projectsGeneration++;
    _projectNames.clear();
    _checkedProjects.clear();
    _loadingProjects.clear();
    _projectErrors.clear();
    _projectsSubscription = widget.projects?.watchAllProjects().listen(
      (projects) {
        if (!mounted) return;
        setState(() {
          _projectsGeneration++;
          _projectNames
            ..clear()
            ..addEntries(projects.map((p) => MapEntry(p.id, p.name)));
          _checkedProjects.clear();
          _loadingProjects.clear();
          _projectErrors.clear();
          _resolveProjectNames();
        });
      },
      onError: (Object _) {
        if (mounted) setState(_resolveProjectNames);
      },
    );
    _resolveProjectNames();
  }

  void _resolveProjectNames() {
    final projects = widget.projects;
    if (projects == null) return;
    final generation = _projectsGeneration;
    for (final id in _referencedProjects) {
      if (_projectNames.containsKey(id) || !_checkedProjects.add(id)) continue;
      _loadingProjects.add(id);
      unawaited(() async {
        Project? project;
        var failed = false;
        try {
          project = await projects.getProjectById(id);
        } catch (_) {
          failed = true;
        }
        if (!mounted || generation != _projectsGeneration) return;
        setState(() {
          _loadingProjects.remove(id);
          if (project != null) _projectNames[id] = project.name;
          if (failed) _projectErrors.add(id);
        });
      }());
    }
  }

  @override
  void initState() {
    super.initState();
    _properties.replace(widget.state.notes);
    _watchProjects();
  }

  final _search = TextEditingController();
  final _libraryScroll = ScrollController();
  Set<String>? _noteDirectories;
  List<String>? _sourceDirectoryList;
  String? _sourceDirectoryRoot;
  Set<String> _sourceDirectorySet = {};
  final _folderCounts = <String, int>{};
  final _folderChildCounts = <String, int>{};
  String? _selectedPath;
  String? _directory;
  bool _creating = false;
  bool _opening = false;
  bool _renaming = false;
  bool _deleting = false;
  bool _organizing = false;
  bool _libraryList = false;
  String _librarySort = 'updated';
  final _back = <({LibraryFilter kind, String? directory})>[];
  final _forward = <({LibraryFilter kind, String? directory})>[];
  void _update(VoidCallback change) => setState(change);

  Set<String> get _directories {
    if (_noteDirectories != null) return _noteDirectories!;
    final root = widget.state.vaultPath;
    final result = <String>{};
    if (root.isEmpty) return result;
    for (final path in widget.state.directories) {
      if (p.isWithin(root, path)) result.add(p.normalize(path));
    }
    for (final note in widget.state.notes) {
      var parent = p.dirname(note.absolutePath);
      while (p.isWithin(root, parent)) {
        result.add(p.normalize(parent));
        parent = p.dirname(parent);
      }
    }
    return _noteDirectories = result;
  }

  String get _currentDirectory => _directory ?? widget.state.vaultPath;

  @override
  void didUpdateWidget(covariant MarkdownNotesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_kind == LibraryFilter.obsidian &&
        !widget.libraryFolders.containsKey(LibraryFilter.obsidian)) {
      _kind = LibraryFilter.all;
      _directory = null;
      _selectedPath = null;
    }
    final obsidian = widget.libraryFolders[LibraryFilter.obsidian];
    if (_kind == LibraryFilter.obsidian &&
        obsidian != null &&
        oldWidget.libraryFolders[LibraryFilter.obsidian]?.root !=
            obsidian.root) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _kind == LibraryFilter.obsidian &&
            widget.libraryFolders[LibraryFilter.obsidian]?.root ==
                obsidian.root) {
          final open = obsidian.onOpen;
          if (open != null) unawaited(open().catchError((Object _) {}));
        }
      });
    }
    if (!listEquals(oldWidget.state.notes, widget.state.notes)) {
      _properties.replace(widget.state.notes);
    }
    if (oldWidget.state.vaultPath != widget.state.vaultPath ||
        !listEquals(oldWidget.state.notes, widget.state.notes) ||
        !listEquals(oldWidget.state.directories, widget.state.directories)) {
      _noteDirectories = null;
    }
    if (oldWidget.projects != widget.projects) {
      _watchProjects();
    } else {
      _resolveProjectNames();
    }
    if (!p.equals(oldWidget.state.vaultPath, widget.state.vaultPath) ||
        (!widget.state.isLoading &&
            (widget.libraryItems == null || _kind == LibraryFilter.notes) &&
            _directory != null &&
            !_directories.contains(_directory))) {
      _directory = null;
      _selectedPath = null;
      _tagFilter = null;
      _projectFilter = null;
    }
  }

  void _openFolder(String path) => setState(() {
    _directory = p.equals(path, widget.state.vaultPath)
        ? null
        : p.normalize(path);
    _selectedPath = null;
    _search.clear();
  });

  Future<void> _createFolder() async {
    final create = widget.onCreateFolder;
    if (create == null || _organizing) return;
    _organizing = true;
    final parent = _currentDirectory;
    try {
      await showCreateMarkdownFolderDialog(
        context,
        onCreate: (name) => create(parent, name),
      );
    } finally {
      _organizing = false;
    }
  }

  bool _canDrop(VaultNote note, String directory) =>
      widget.onMove != null &&
      !_organizing &&
      !p.equals(p.dirname(note.absolutePath), directory) &&
      (p.equals(directory, widget.state.vaultPath) ||
          _directories.contains(p.normalize(directory))) &&
      widget.state.notes.any(
        (current) => p.equals(current.absolutePath, note.absolutePath),
      );

  Widget _folderDropTarget(
    String directory, {
    required Widget Function(bool accepting) builder,
  }) => DragTarget<VaultNote>(
    onWillAcceptWithDetails: (details) => _canDrop(details.data, directory),
    onAcceptWithDetails: (details) => _move(details.data, directory: directory),
    builder: (_, candidates, _) => builder(candidates.isNotEmpty),
  );

  Widget _folderBreadcrumb(String path, String label, {bool root = false}) =>
      _folderDropTarget(
        path,
        builder: (accepting) {
          final onPressed = p.equals(path, _currentDirectory)
              ? null
              : () => _openFolder(path);
          final style = accepting
              ? TextButton.styleFrom(
                  backgroundColor: context.colors.accentFill.withValues(
                    alpha: .16,
                  ),
                  foregroundColor: context.colors.primaryContainer,
                )
              : null;
          return root
              ? GlassPanel(
                  hasBlur: false,
                  child: TextButton.icon(
                    key: const ValueKey('markdown-folder-root'),
                    onPressed: onPressed,
                    style: style,
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: Text(label),
                  ),
                )
              : GlassPanel(
                  hasBlur: false,
                  child: TextButton(
                    onPressed: onPressed,
                    style: style,
                    child: Text(label),
                  ),
                );
        },
      );

  Future<void> _move(VaultNote note, {String? directory}) async {
    final move = widget.onMove;
    if (move == null ||
        _organizing ||
        (directory != null && !_canDrop(note, directory))) {
      return;
    }
    setState(() => _organizing = true);
    try {
      final destination =
          directory ??
          await showMarkdownFolderPicker(
            context,
            root: widget.state.vaultPath,
            directories: _directories,
            current: p.dirname(note.absolutePath),
          );
      if (destination == null || !mounted) return;
      final path = await move(note.absolutePath, destination);
      if (mounted) setState(() => _selectedPath = path);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is MarkdownNoteNameConflict
                  ? context.l10n.noteNameConflict
                  : context.l10n.noteMoveError(error.toString()),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _organizing = false);
    }
  }

  Future<void> _rename(VaultNote note) async {
    final rename = widget.onRename;
    if (rename == null || _renaming) return;
    _renaming = true;
    try {
      final path = await showMarkdownNoteRenameDialog(
        context,
        title: p.basenameWithoutExtension(note.absolutePath),
        onRename: (title) => rename(note.absolutePath, title),
      );
      if (mounted && path != null) setState(() => _selectedPath = path);
    } finally {
      _renaming = false;
    }
  }

  Future<void> _delete(VaultNote note) async {
    final delete = widget.onDelete;
    if (delete == null || _deleting) return;
    setState(() => _deleting = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.deleteNoteQuestion),
          content: Text(
            context.l10n.deleteNoteDescription(p.basename(note.absolutePath)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              key: const ValueKey('markdown-delete-confirm'),
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(context.l10n.deleteFile),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await delete(note);
      if (mounted) {
        setState(() {
          if (_selectedPath == note.absolutePath) _selectedPath = null;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.noteDeleteError(error.toString())),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  void dispose() {
    _libraryScroll.dispose();
    unawaited(_projectsSubscription?.cancel());
    _search.dispose();
    super.dispose();
  }

  Future<void> _create({String? directory}) async {
    final create = widget.onCreate;
    if (create == null || _creating) return;
    setState(() => _creating = true);
    try {
      final note = await create(directory ?? _currentDirectory);
      if (mounted && note != null) {
        _search.clear();
        setState(() => _selectedPath = note.absolutePath);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.noteCreateError(error.toString())),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _open(VaultNote note, {required bool editing}) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _selectedPath = note.absolutePath;
    });
    try {
      await widget.onOpen(note, editing: editing);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.libraryItems != null) {
      final active =
          widget.handleSystemBack && TickerMode.valuesOf(context).enabled;
      return PopScope<void>(
        canPop: !active || _back.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && active && _back.isNotEmpty) _history(true);
        },
        child: _buildLibraryBrowser(context),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final files = <String, VaultNote>{
      for (final note in widget.state.notes) note.absolutePath: note,
    };
    final notes =
        files.values
            .where(
              (note) =>
                  _showNotes &&
                  (_tagFilter == null ||
                      _properties.properties(note).tags.contains(_tagFilter)) &&
                  (_projectFilter == null ||
                      _properties
                          .properties(note)
                          .projects
                          .contains(_projectFilter)) &&
                  (query.isEmpty && _tagFilter == null && _projectFilter == null
                      ? p.equals(
                          p.dirname(note.absolutePath),
                          _currentDirectory,
                        )
                      : p.isWithin(_currentDirectory, note.absolutePath) &&
                            '${note.title} ${note.relativePath} ${note.content}'
                                .toLowerCase()
                                .contains(query)),
            )
            .toList()
          ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final folders =
        _directories
            .where(
              (path) =>
                  _showNotes &&
                  _tagFilter == null &&
                  _projectFilter == null &&
                  (query.isEmpty
                      ? p.equals(p.dirname(path), _currentDirectory)
                      : p.isWithin(_currentDirectory, path) &&
                            p.basename(path).toLowerCase().contains(query)),
            )
            .toList()
          ..sort(
            (a, b) => p
                .basename(a)
                .toLowerCase()
                .compareTo(p.basename(b).toLowerCase()),
          );
    final extraItems = (widget.libraryItems ?? const <LibraryItem>[]).where(
      (item) =>
          _directory == null &&
          ((_kind == LibraryFilter.all &&
                  item.kind != LibraryFilter.obsidian) ||
              item.kind == _kind) &&
          (_tagFilter == null || item.tags.contains(_tagFilter)) &&
          (_projectFilter == null || item.projects.contains(_projectFilter)) &&
          item.searchText.toLowerCase().contains(query),
    );
    final resources =
        <({String path, VaultNote? note, LibraryItem? item})>[
          for (final note in notes)
            (path: note.absolutePath, note: note, item: null),
          for (final item in extraItems)
            (path: item.id, note: null, item: item),
        ]..sort(
          (a, b) => (b.note?.modifiedAt ?? b.item!.modifiedAt).compareTo(
            a.note?.modifiedAt ?? a.item!.modifiedAt,
          ),
        );
    final entries = <({String path, VaultNote? note, LibraryItem? item})>[
      for (final path in folders) (path: path, note: null, item: null),
      ...resources,
    ];
    final selected = notes.any((note) => note.absolutePath == _selectedPath)
        ? _selectedPath
        : notes.firstOrNull?.absolutePath;
    return LayoutBuilder(
      builder: (context, constraints) {
        final roomy = constraints.maxWidth >= 700;
        final padding = roomy ? 24.0 : 16.0;
        final title = Row(
          children: [
            Icon(
              Icons.edit_square,
              size: 22,
              color: context.colors.primaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.libraryItems == null
                    ? context.l10n.graphMarkdownNotes
                    : context.l10n.resourceNotes,
                style: context.typography.bodyMd.copyWith(
                  color: _ink(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        );
        final search = TextField(
          key: const ValueKey('markdown-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          style: context.typography.bodySm.copyWith(color: _ink(context)),
          decoration: InputDecoration(
            hintText: widget.libraryItems == null
                ? context.l10n.searchNotesHint
                : context.l10n.librarySearchHint,
            hintStyle: TextStyle(color: _muted(context)),
            prefixIcon: Icon(Icons.search, color: _muted(context), size: 22),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: context.l10n.clearSearch,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                  ),
            isDense: true,
            filled: true,
            fillColor: context.colors.isDark
                ? Colors.black.withValues(alpha: .16)
                : context.colors.inputGlass,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide(
                color: context.colors.isDark
                    ? const Color(0xFF3A3838)
                    : context.colors.inputBorderGlass,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide(color: context.colors.primaryContainer),
            ),
          ),
        );
        final create = Tooltip(
          message: widget.onCreate == null
              ? context.l10n.chooseNotesFolderHelp
              : context.l10n.newMarkdownNote,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: !context.colors.usesOriginalDarkAccent
                    ? (widget.onCreate == null
                          ? [
                              context.colors.surfaceContainerHigh,
                              context.colors.surfaceContainer,
                            ]
                          : context.colors.vibrantGradient.colors)
                    : widget.onCreate == null
                    ? [const Color(0xFF353232), const Color(0xFF242222)]
                    : [const Color(0xFFFF720B), const Color(0xFFAF3900)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: widget.onCreate == null
                    ? (context.colors.isDark
                          ? const Color(0xFF454141)
                          : context.colors.borderGlass)
                    : context.colors.primaryContainer,
              ),
              boxShadow: widget.onCreate == null
                  ? []
                  : [
                      BoxShadow(
                        color: context.colors.primaryContainer.withValues(
                          alpha: .2,
                        ),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
            ),
            child: SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                key: const ValueKey('markdown-create'),
                onPressed: widget.onCreate == null || _creating
                    ? null
                    : _create,
                icon: Icon(
                  Icons.add,
                  color:
                      (context.colors.usesOriginalDarkAccent ||
                                  widget.onCreate == null
                              ? _ink(context)
                              : context.colors.onAccentFill)
                          .withValues(alpha: _creating ? .5 : 1),
                  size: 27,
                ),
              ),
            ),
          ),
        );
        return Container(
          key: const ValueKey('markdown-gallery'),
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: context.colors.isDark
                  ? const [Color(0xFF171616), Color(0xFF0D0D0E)]
                  : [
                      context.colors.surface,
                      context.colors.surfaceContainerLow,
                    ],
            ),
            border: Border.all(
              color: context.colors.neutralInk.withValues(alpha: .08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (constraints.maxWidth >= 1000)
                Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 18),
                    SizedBox(width: 260, child: search),
                    const SizedBox(width: 20),
                    if (widget.onCreateFolder != null) ...[
                      IconButton(
                        tooltip: context.l10n.newNotesFolder,
                        onPressed: _createFolder,
                        icon: Icon(
                          Icons.create_new_folder_outlined,
                          color: _muted(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    create,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 12),
                    if (widget.onCreateFolder != null)
                      IconButton(
                        tooltip: context.l10n.newNotesFolder,
                        onPressed: _createFolder,
                        icon: Icon(
                          Icons.create_new_folder_outlined,
                          color: _muted(context),
                        ),
                      ),
                    create,
                  ],
                ),
              if (widget.libraryItems == null || _directory != null) ...[
                const SizedBox(height: 10),
                Tooltip(
                  message: AndroidGraphFiles.displayPath(_currentDirectory),
                  child: Text(
                    widget.state.vaultPath.isEmpty
                        ? context.l10n.notesFolderNotSelected
                        : AndroidGraphFiles.displayPath(_currentDirectory),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodySm.copyWith(
                      color: _muted(context),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              if (_showNotes && widget.state.vaultPath.isNotEmpty) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _folderBreadcrumb(
                        widget.state.vaultPath,
                        context.l10n.notesRootFolder,
                        root: true,
                      ),
                      if (_directory != null)
                        for (final (index, part)
                            in p
                                .split(
                                  p.relative(
                                    _directory!,
                                    from: widget.state.vaultPath,
                                  ),
                                )
                                .indexed) ...[
                          Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: _muted(context),
                          ),
                          _folderBreadcrumb(
                            p.joinAll([
                              widget.state.vaultPath,
                              ...p
                                  .split(
                                    p.relative(
                                      _directory!,
                                      from: widget.state.vaultPath,
                                    ),
                                  )
                                  .take(index + 1),
                            ]),
                            part,
                          ),
                        ],
                    ],
                  ),
                ),
              ],
              if (constraints.maxWidth < 1000) ...[
                const SizedBox(height: 16),
                search,
              ],
              if (widget.libraryItems != null) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (kind, label) in [
                      (LibraryFilter.all, 'All'),
                      (LibraryFilter.notes, 'Notes'),
                      (LibraryFilter.tables, 'Tables'),
                      (LibraryFilter.photo, 'Photo'),
                      (LibraryFilter.other, 'Other'),
                      (LibraryFilter.links, 'Links'),
                    ])
                      ChoiceChip(
                        key: ValueKey('library-filter-${kind.name}'),
                        label: Text(label),
                        selected: _kind == kind,
                        onSelected: (_) => setState(() {
                          _kind = kind;
                          _directory = null;
                          _selectedPath = null;
                        }),
                      ),
                    ...widget.libraryActions,
                  ],
                ),
              ],
              _propertyFilters(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: Divider(
                  height: 1,
                  color: context.colors.neutralInk.withValues(alpha: .08),
                ),
              ),
              if (widget.state.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    context.l10n.markdownReadError(widget.state.error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              for (final message in widget.libraryMessages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (widget.state.isLoading && entries.isEmpty)
                SizedBox(
                  height: 260,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: context.colors.primaryContainer,
                    ),
                  ),
                )
              else if (entries.isEmpty)
                SizedBox(
                  height: 230,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          query.isEmpty
                              ? Icons.note_alt_outlined
                              : Icons.search_off,
                          color: _muted(context),
                          size: 36,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.libraryItems != null
                              ? context.l10n.noFilesFound
                              : query.isEmpty
                              ? context.l10n.noMarkdownNotes
                              : context.l10n.nothingFound,
                          style: TextStyle(
                            color: _ink(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.libraryItems == null) ...[
                          const SizedBox(height: 8),
                          Text(
                            query.isEmpty
                                ? context.l10n.noMarkdownNotesHelp
                                : context.l10n.searchMarkdownAgainHelp,
                            textAlign: TextAlign.center,
                            style: context.typography.bodySm.copyWith(
                              color: _muted(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, grid) {
                    const baseHeight = 220.0;
                    final desiredHeight = MediaQuery.textScalerOf(
                      context,
                    ).scale(baseHeight).clamp(baseHeight, baseHeight * 1.5);
                    final columns =
                        ((grid.maxWidth + 14) / (desiredHeight + 14))
                            .floor()
                            .clamp(1, 4);
                    final rows = (entries.length / columns).ceil();
                    final maximumRowFlex =
                        (columns ~/ 2) * 5 + (columns.isOdd ? 3 : 0);
                    final single = entries.length == 1;
                    final rowWidth = single
                        ? math.min(grid.maxWidth, desiredHeight)
                        : grid.maxWidth;
                    final height = single
                        ? rowWidth
                        : math.min(
                            desiredHeight,
                            columns == 1
                                ? grid.maxWidth
                                : (grid.maxWidth - (columns - 1) * 14) *
                                      2 /
                                      maximumRowFlex,
                          );
                    return SizedBox(
                      height: (rows * (height + 14) - 14).clamp(height, 850.0),
                      child: ListView.separated(
                        primary: false,
                        padding: EdgeInsets.zero,
                        itemCount: rows,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, row) {
                          Widget card(int index) {
                            final entry = entries[index];
                            if (entry.item case final item?) {
                              return KeyedSubtree(
                                key: ValueKey(item.id),
                                child: item.builder(context),
                              );
                            }
                            final note = entry.note;
                            if (note == null) {
                              return _folderDropTarget(
                                entry.path,
                                builder: (accepting) => _MarkdownFolderCard(
                                  key: ValueKey(entry.path),
                                  path: entry.path,
                                  dropHighlighted: accepting,
                                  count: files.values
                                      .where(
                                        (note) => p.isWithin(
                                          entry.path,
                                          note.absolutePath,
                                        ),
                                      )
                                      .length,
                                  folderCount: _directories
                                      .where(
                                        (path) => p.equals(
                                          p.dirname(path),
                                          entry.path,
                                        ),
                                      )
                                      .length,
                                  onOpen: () => _openFolder(entry.path),
                                ),
                              );
                            }
                            final card = _MarkdownFileCard(
                              tags: _properties.properties(note).tags,
                              key: ValueKey(note.absolutePath),
                              note: note,
                              root: widget.state.vaultPath,
                              selected: note.absolutePath == selected,
                              onOpen: ({required editing}) =>
                                  _open(note, editing: editing),
                              onRename: widget.onRename == null
                                  ? null
                                  : () => _rename(note),
                              onMove: widget.onMove == null
                                  ? null
                                  : () => _move(note),
                              onDelete: widget.onDelete == null || _deleting
                                  ? null
                                  : () => _delete(note),
                            );
                            return _MarkdownNoteDraggable(
                              data: note,
                              maxSimultaneousDrags:
                                  widget.onMove != null && !_organizing ? 1 : 0,
                              feedback: _MarkdownNoteDragPreview(note: note),
                              childWhenDragging: Opacity(
                                opacity: .35,
                                child: card,
                              ),
                              child: Opacity(opacity: 1, child: card),
                            );
                          }

                          final index = row * columns;
                          return Align(
                            alignment: Alignment.topLeft,
                            child: SizedBox(
                              width: single ? rowWidth : null,
                              height: height,
                              child: single
                                  ? card(index)
                                  : Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var column = 0;
                                          column < columns;
                                          column++
                                        ) ...[
                                          if (column > 0)
                                            const SizedBox(width: 14),
                                          Expanded(
                                            flex: columns == 1
                                                ? 1
                                                : (row + column).isEven
                                                ? 3
                                                : 2,
                                            child:
                                                index + column < entries.length
                                                ? card(index + column)
                                                : const SizedBox.shrink(),
                                          ),
                                        ],
                                      ],
                                    ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _propertyFilters() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: _propertyFilterControls(constraints.maxWidth),
      ),
    ),
  );

  List<Widget> _propertyFilterControls(double maxWidth) {
    final metadata = widget.state.notes.map(_properties.properties).toList();
    final tags = {
      ...metadata.expand((p) => p.tags),
      ...?widget.libraryItems?.expand((item) => item.tags),
      ?_tagFilter,
    }.toList()..sort();
    final ids = {
      ...metadata.expand((p) => p.projects),
      ...?widget.libraryItems?.expand((item) => item.projects),
      ?_projectFilter,
    }.toList()..sort();
    if (tags.isEmpty && ids.isEmpty) return const [];
    final projectLabels = {
      for (final id in ids)
        id:
            _projectNames[id] ??
            (_loadingProjects.contains(id)
                ? context.l10n.noteProjectLoading
                : _projectErrors.contains(id)
                ? context.l10n.noteProjectsLoadError
                : context.l10n.noteMissingProject(id)),
    };
    final sortedIds = ids.toList()
      ..sort((a, b) => projectLabels[a]!.compareTo(projectLabels[b]!));
    return [
      if (tags.isNotEmpty)
        _NotePropertyFilter(
          key: const ValueKey('notes.tag-filter'),
          glass: widget.libraryItems != null,
          icon: Icons.sell_outlined,
          label: context.l10n.noteTagsLabel,
          allLabel: context.l10n.noteAllTags,
          value: _tagFilter,
          options: {for (final tag in tags) tag: '#$tag'},
          maxWidth: math.min(280, maxWidth),
          onChanged: (value) => setState(() => _tagFilter = value),
        ),
      if (ids.isNotEmpty)
        _NotePropertyFilter(
          key: const ValueKey('notes.project-filter'),
          glass: widget.libraryItems != null,
          icon: Icons.folder_outlined,
          label: context.l10n.projects,
          allLabel: context.l10n.allProjects,
          value: _projectFilter,
          options: {for (final id in sortedIds) id: projectLabels[id]!},
          maxWidth: math.min(280, maxWidth),
          onChanged: (value) => setState(() => _projectFilter = value),
        ),
      if (_tagFilter != null || _projectFilter != null)
        TextButton.icon(
          key: const ValueKey('notes.filters-reset'),
          style: TextButton.styleFrom(
            foregroundColor: context.colors.onSurfaceVariant,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            textStyle: context.typography.bodySm.copyWith(fontSize: 12),
            shape: const StadiumBorder(),
          ),
          icon: const Icon(Icons.restart_alt, size: 16),
          label: Text(context.l10n.reset),
          onPressed: () => setState(() {
            _tagFilter = null;
            _projectFilter = null;
          }),
        ),
    ];
  }
}

class _NotePropertyFilter extends StatelessWidget {
  const _NotePropertyFilter({
    super.key,
    required this.icon,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.options,
    required this.maxWidth,
    required this.onChanged,
    this.glass = false,
  });

  final IconData icon;
  final String label;
  final String allLabel;
  final String? value;
  final Map<String, String> options;
  final double maxWidth;
  final ValueChanged<String?> onChanged;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final active = value != null;
    final caption = options[value] ?? allLabel;
    final color = active ? context.colors.primary : context.colors.onSurface;
    final entries = options.entries.toList();
    final menuWidth = math.min(320.0, MediaQuery.sizeOf(context).width - 32);
    final textStyle = context.typography.bodySm.copyWith(
      color: color,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.4,
    );
    final control = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: PopupMenuTheme(
        data: AppMenuStyles.popupFor(context.colors),
        child: Material(
          color: active
              ? context.colors.primary.withValues(alpha: .08)
              : context.colors.surfaceBright.withValues(alpha: glass ? .72 : 1),
          shape: StadiumBorder(
            side: BorderSide(
              color: active
                  ? context.colors.primary.withValues(alpha: .35)
                  : context.colors.inputBorderGlass,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<int>(
            tooltip: '$label: $caption',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            constraints: BoxConstraints(
              minWidth: math.min(240, menuWidth),
              maxWidth: menuWidth,
            ),
            onSelected: (index) =>
                onChanged(index < 0 ? null : entries[index].key),
            itemBuilder: (_) => [
              _item(context, -1, allLabel, selected: !active, all: true),
              const PopupMenuDivider(height: 8),
              for (final (index, entry) in entries.indexed)
                _item(
                  context,
                  index,
                  entry.value,
                  selected: entry.key == value,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textStyle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.expand_more, size: 16, color: color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return glass ? HeaderGlass(child: control) : control;
  }

  PopupMenuItem<int> _item(
    BuildContext context,
    int index,
    String caption, {
    required bool selected,
    bool all = false,
  }) => PopupMenuItem(
    value: index,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? context.colors.primary.withValues(alpha: .08) : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            all ? Icons.filter_alt_off_outlined : icon,
            size: 17,
            color: selected
                ? context.colors.primary
                : context.colors.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.typography.bodySm.copyWith(
                fontSize: 13,
                height: 1.4,
                color: selected
                    ? context.colors.primary
                    : context.colors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (selected)
            Icon(Icons.check, size: 17, color: context.colors.primary)
          else
            const SizedBox(width: 17),
        ],
      ),
    ),
  );
}

class _MarkdownFolderCard extends StatefulWidget {
  const _MarkdownFolderCard({
    super.key,
    required this.path,
    required this.dropHighlighted,
    required this.count,
    required this.folderCount,
    required this.onOpen,
    this.countLabel,
    this.compact = false,
    this.onContextMenu,
  });
  final String path;
  final bool dropHighlighted;
  final int count;
  final int folderCount;
  final VoidCallback onOpen;
  final String? countLabel;
  final bool compact;
  final ValueChanged<Offset>? onContextMenu;
  @override
  State<_MarkdownFolderCard> createState() => _MarkdownFolderCardState();
}

class _MarkdownFolderCardState extends State<_MarkdownFolderCard> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onSecondaryTapUp: widget.onContextMenu == null
          ? null
          : (details) => widget.onContextMenu!(details.globalPosition),
      onLongPressStart: widget.onContextMenu == null
          ? null
          : (details) => widget.onContextMenu!(details.globalPosition),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: _tileDecoration(context, _hovered || widget.dropHighlighted)
            .copyWith(
              borderRadius: BorderRadius.circular(widget.compact ? 18 : 24),
            ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(widget.compact ? 18 : 24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: widget.compact
                  ? Row(
                      children: [
                        Icon(
                          widget.dropHighlighted
                              ? Icons.folder_open_outlined
                              : Icons.folder_outlined,
                          size: 36,
                          color: _hovered || widget.dropHighlighted
                              ? context.colors.primaryContainer
                              : context.colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.basename(widget.path),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.typography.bodyMd.copyWith(
                                  color: _ink(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.countLabel ??
                                    context.l10n.libraryItemCount(widget.count),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.typography.bodySm.copyWith(
                                  color: _muted(context),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: _muted(context),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Center(
                            child: Icon(
                              widget.dropHighlighted
                                  ? Icons.folder_open_outlined
                                  : Icons.folder_outlined,
                              size: 56,
                              color: _hovered || widget.dropHighlighted
                                  ? context.colors.primaryContainer
                                  : context.colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          p.basename(widget.path),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodyMd.copyWith(
                            color: _ink(context),
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.countLabel ??
                              (widget.count == 0 && widget.folderCount == 0
                                  ? context.l10n.emptyNotesFolder
                                  : [
                                      context.l10n.folderNoteCount(
                                        widget.count,
                                      ),
                                      if (widget.folderCount > 0)
                                        context.l10n.folderChildCount(
                                          widget.folderCount,
                                        ),
                                    ].join(' · ')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodySm.copyWith(
                            color: _muted(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MarkdownNoteDraggable extends Draggable<VaultNote> {
  const _MarkdownNoteDraggable({
    required super.data,
    required super.child,
    required super.feedback,
    required super.childWhenDragging,
    required super.maxSimultaneousDrags,
  }) : super(dragAnchorStrategy: pointerDragAnchorStrategy, rootOverlay: true);

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => _MarkdownNoteDragRecognizer()..onStart = onStart;
}

class _LibraryItemDraggable extends Draggable<LibraryItem> {
  const _LibraryItemDraggable({
    required super.data,
    required super.child,
    required super.feedback,
    required super.childWhenDragging,
    required super.maxSimultaneousDrags,
  }) : super(dragAnchorStrategy: pointerDragAnchorStrategy, rootOverlay: true);
  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => _MarkdownNoteDragRecognizer()..onStart = onStart;
}

class _MarkdownNoteDragRecognizer extends ImmediateMultiDragGestureRecognizer {
  final _longPress = DelayedMultiDragGestureRecognizer();

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.touch ||
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      _longPress.gestureSettings = gestureSettings;
      return _longPress.createNewPointerState(event);
    }
    return super.createNewPointerState(event);
  }

  @override
  void dispose() {
    _longPress.dispose();
    super.dispose();
  }
}

class _MarkdownNoteDragPreview extends StatelessWidget {
  const _MarkdownNoteDragPreview({required this.note});
  final VaultNote note;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(12, 12),
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        key: const ValueKey('markdown-note-drag-feedback'),
        width: 220,
        padding: const EdgeInsets.all(16),
        decoration: _tileDecoration(context, true),
        child: Row(
          children: [
            Icon(
              Icons.description_outlined,
              color: context.colors.primaryContainer,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p.basenameWithoutExtension(note.absolutePath),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.typography.bodyMd.copyWith(
                  color: _ink(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MarkdownFileCard extends StatefulWidget {
  const _MarkdownFileCard({
    super.key,
    required this.note,
    this.tags = const [],
    required this.root,
    required this.selected,
    required this.onOpen,
    this.onRename,
    this.onDelete,
    this.onMove,
  });
  final VaultNote note;
  final List<String> tags;
  final String root;
  final bool selected;
  final void Function({required bool editing}) onOpen;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final VoidCallback? onMove;
  @override
  State<_MarkdownFileCard> createState() => _MarkdownFileCardState();
}

class _MarkdownFileCardState extends State<_MarkdownFileCard> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final highlighted = _hovered || widget.selected;
      final relative = p.relative(widget.note.absolutePath, from: widget.root);
      final folders = p.split(relative);
      final category = folders.length > 1 ? folders.first : null;
      final title = p.basenameWithoutExtension(widget.note.absolutePath);
      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: _tileDecoration(context, highlighted),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => widget.onOpen(editing: false),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: category == null
                              ? Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _ink(context),
                                    fontSize:
                                        context.typography.bodyMd.fontSize,
                                    fontFamily:
                                        context.typography.bodyMd.fontFamily,
                                    fontWeight: FontWeight.w700,
                                    height: 1.15,
                                  ),
                                )
                              : Align(
                                  alignment: Alignment.centerLeft,
                                  child: _FolderBadge(category),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.description_outlined,
                          color: _muted(context),
                          size: 23,
                        ),
                      ],
                    ),
                    if (category != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _ink(context),
                          fontSize: context.typography.bodyMd.fontSize,
                          fontFamily: context.typography.bodyMd.fontFamily,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Expanded(
                      child: _MarkdownPreview(text: widget.note.content),
                    ),
                    if (widget.tags.isNotEmpty)
                      Text(
                        widget.tags.map((t) => '#$t').join('  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.bodySm.copyWith(
                          color: context.colors.primary,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _dateLabel(context, widget.note.modifiedAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.bodySm.copyWith(
                              color: _muted(context),
                              fontSize: 12,
                            ),
                          ),
                        ),
                        PopupMenuTheme(
                          data: AppMenuStyles.popupFor(context.colors),
                          child: PopupMenuButton<String>(
                            tooltip: context.l10n.noteActions,
                            position: PopupMenuPosition.under,
                            icon: Icon(
                              Icons.more_horiz,
                              color: context.colors.onSurfaceVariant,
                              size: 22,
                            ),
                            onSelected: (action) async {
                              if (action == 'open') {
                                widget.onOpen(editing: true);
                              } else if (action == 'rename') {
                                widget.onRename?.call();
                              } else if (action == 'delete') {
                                widget.onDelete?.call();
                              } else if (action == 'move') {
                                widget.onMove?.call();
                              } else {
                                await Clipboard.setData(
                                  ClipboardData(
                                    text: AndroidGraphFiles.displayPath(
                                      widget.note.absolutePath,
                                    ),
                                  ),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(context.l10n.pathCopied),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              _noteMenuItem(
                                'open',
                                Icons.code,
                                context.l10n.edit,
                              ),
                              if (widget.onRename != null)
                                _noteMenuItem(
                                  'rename',
                                  Icons.edit_outlined,
                                  context.l10n.rename,
                                ),
                              _noteMenuItem(
                                'path',
                                Icons.content_copy_outlined,
                                context.l10n.copyPath,
                              ),
                              if (widget.onMove != null)
                                _noteMenuItem(
                                  'move',
                                  Icons.drive_file_move_outlined,
                                  context.l10n.moveNoteToFolder,
                                ),
                              if (widget.onDelete != null) ...[
                                PopupMenuDivider(
                                  height: 9,
                                  indent: 12,
                                  endIndent: 12,
                                  color: context.colors.borderGlass,
                                ),
                                _noteMenuItem(
                                  'delete',
                                  Icons.delete_outline,
                                  context.l10n.deleteNote,
                                  danger: true,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  PopupMenuItem<String> _noteMenuItem(
    String value,
    IconData icon,
    String title, {
    bool danger = false,
  }) {
    final color = danger
        ? (context.colors.isDark
              ? const Color(0xFFFFB4AB)
              : Theme.of(context).colorScheme.error)
        : context.colors.onSurface;
    return PopupMenuItem(
      value: value,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: danger ? color : context.colors.primary),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              title,
              style: context.typography.bodySm.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderBadge extends StatelessWidget {
  const _FolderBadge(this.name);
  final String name;
  @override
  Widget build(BuildContext context) {
    final value = name.toLowerCase();
    final color = value.contains('иде') || value.contains('idea')
        ? const Color(0xFF519C32)
        : value.contains('уч') || value.contains('study')
        ? const Color(0xFFA276C6)
        : const Color(0xFF3D91B5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.colors.isDark
              ? Color.lerp(color, context.colors.neutralInk, .65)
              : context.colors.readableAccent(color),
          fontSize: context.typography.bodySm.fontSize! - 2,
          fontFamily: context.typography.bodySm.fontFamily,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MarkdownPreview extends StatelessWidget {
  const _MarkdownPreview({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final lines = const LineSplitter().convert(text);
      if (lines.firstOrNull?.trim() == '---') {
        final end = lines
            .skip(1)
            .toList()
            .indexWhere((line) => line.trim() == '---');
        if (end >= 0) lines.removeRange(0, end + 2);
      }
      final spans = <InlineSpan>[];
      for (final line
          in lines.where((line) => line.trim().isNotEmpty).take(8)) {
        if (spans.isNotEmpty) spans.add(const TextSpan(text: '\n'));
        final check = RegExp(r'^\s*[-*] \[([ xX])\]\s*(.*)$').firstMatch(line);
        final heading = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
        if (check != null) {
          final done = check[1]!.toLowerCase() == 'x';
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 7),
                child: Icon(
                  done
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank,
                  size: 17,
                  color: done
                      ? context.colors.primaryContainer
                      : _muted(context),
                ),
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: check[2],
              style: TextStyle(
                decoration: done ? TextDecoration.lineThrough : null,
                color: done ? _muted(context) : null,
              ),
            ),
          );
        } else if (heading != null) {
          spans.add(
            TextSpan(
              text: '${heading[1]}  ',
              style: TextStyle(
                color: context.colors.primaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: heading[2],
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: _ink(context),
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(text: line.replaceAll('**', '').replaceAll('`', '')),
          );
        }
      }
      final lineHeight =
          MediaQuery.textScalerOf(
            context,
          ).scale(context.typography.bodySm.fontSize!) *
          1.4;
      final maxLines = math.max(
        1,
        math.min(6, (constraints.maxHeight / lineHeight).floor()),
      );
      return ClipRect(
        child: Align(
          alignment: Alignment.topLeft,
          child: Text.rich(
            TextSpan(
              children: spans.isEmpty
                  ? [TextSpan(text: context.l10n.emptyNote)]
                  : spans,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: context.typography.bodySm.copyWith(
              color: _muted(context),
              height: 1.4,
            ),
          ),
        ),
      );
    },
  );
}

String _dateLabel(BuildContext context, DateTime date) {
  final local = date.toLocal();
  return context.l10n.noteModifiedDateTime(
    MaterialLocalizations.of(context).formatShortDate(local),
    TimeOfDay.fromDateTime(local).format(context),
  );
}
