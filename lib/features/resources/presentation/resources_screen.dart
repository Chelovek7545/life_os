import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:projects_api/projects_api.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'widgets/markdown_note_editor.dart';
import 'widgets/markdown_notes_panel.dart';
import 'widgets/resource_library_items.dart';
import 'widgets/links_panel.dart';
import 'widgets/resource_panel_resize_handle.dart';
import 'resource_file_opener.dart';
import 'package:resources_plugin/resources_plugin.dart' show ResourcesViewModel;

class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({super.key, required this.viewModel, this.projects});
  final ResourcesViewModel viewModel;
  final ProjectsQueries? projects;

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  List<VaultNote> _linkNotes(ResourcesViewModel model) => [
    ...model.graphMarkdownState.notes,
    if (SettingsService.showLibraryObsidianVault.value)
      ...?model.obsidianState?.notes,
  ];
  Future<void> _openLocalLink(String path) async {
    final note = _linkNotes(
      widget.viewModel,
    ).where((note) => p.equals(note.absolutePath, path)).firstOrNull;
    if (note != null) {
      await _openNote(note);
    } else if (!await openResourceFile(path)) {
      throw StateError('File unavailable');
    }
  }

  GlobalKey<MarkdownNoteEditorState> _editorKey = GlobalKey();
  ({
    String title,
    String path,
    String content,
    bool editing,
    bool readOnly,
    DateTime? modifiedAt,
    ResourcesViewModel model,
    Future<String> Function(String title, String text)? create,
  })?
  _document;
  ({LinksLibraryApi api, String? path})? _links;
  double? _panelWidth;
  bool _opening = false;

  Future<void> _closePanel() async {
    final current = _editorKey.currentState;
    if (_document != null && current != null) {
      await current.dismiss();
    } else {
      setState(() {
        _document = null;
        _links = null;
      });
    }
  }

  Future<void> _openLinks(LinkNote? link) async {
    final api = widget.viewModel.linksApi;
    if (_opening || api == null) return;
    _opening = true;
    try {
      final current = _editorKey.currentState;
      if (current != null && !await current.requestClose()) return;
      if (!mounted) return;
      setState(() {
        _document = null;
        _links = (api: api, path: link?.path);
      });
    } finally {
      _opening = false;
    }
  }

  Future<String> _renameNote(String path, String title) async {
    final model = widget.viewModel;
    final next = await model.renameMarkdownNote(path, title);
    if (mounted &&
        identical(_document?.model, model) &&
        _editorKey.currentState?.path == path) {
      _editorKey.currentState?.updatePath(next);
    }
    return next;
  }

  Future<void> _deleteNote(VaultNote note) async {
    final current = _editorKey.currentState;
    if (current?.path == note.absolutePath && !await current!.requestClose()) {
      return;
    }
    if (!mounted) return;
    await widget.viewModel.deleteMarkdownNote(note.absolutePath);
  }

  Future<void> _openNote(VaultNote note, {bool editing = false}) async {
    if (_opening) return;
    if (_editorKey.currentState?.path == note.absolutePath) {
      if (editing) _editorKey.currentState?.startEditing();
      return;
    }
    _opening = true;
    final model = widget.viewModel;
    try {
      String content;
      var readOnly = false;
      try {
        content = await model.readNoteContent(note.absolutePath);
      } catch (_) {
        content = note.content;
        readOnly = true;
      }
      if (!mounted) return;
      final current = _editorKey.currentState;
      if (current != null && !await current.requestClose()) return;
      if (!mounted) return;
      setState(() {
        _editorKey = GlobalKey();
        _links = null;
        _document = (
          title: p.basenameWithoutExtension(note.absolutePath),
          path: note.absolutePath,
          content: content,
          editing: editing,
          readOnly: readOnly,
          modifiedAt: note.modifiedAt,
          model: model,
          create: null,
        );
      });
    } finally {
      _opening = false;
    }
  }

  Future<VaultNote?> _createNote(String? directory) async {
    if (_opening) return null;
    _opening = true;
    final model = widget.viewModel;
    try {
      final current = _editorKey.currentState;
      if (current != null && !await current.requestClose()) return null;
      if (!mounted) return null;
      final folder = directory ?? model.graphMarkdownState.vaultPath;
      setState(() {
        _editorKey = GlobalKey();
        _links = null;
        _document = (
          title: '',
          path: p.join(folder, '.new-note.md'),
          content: '',
          editing: true,
          readOnly: false,
          modifiedAt: null,
          model: model,
          create: (title, text) async => (await model.createMarkdownNote(
            title,
            text,
            directory: folder,
          )).absolutePath,
        );
      });
    } finally {
      _opening = false;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.viewModel,
      SettingsService.showLibraryObsidianVault,
    ]),
    builder: (context, _) {
      final model = widget.viewModel;
      return ResourceLibraryItems(
        key: ObjectKey(model),
        viewModel: model,
        onOpenNote: _openNote,
        onOpenLinks: _openLinks,
        beforeDeleteFolder: (path) async {
          if (_document != null &&
              p.isWithin(
                path,
                _editorKey.currentState?.path ?? _document!.path,
              )) {
            return await _editorKey.currentState?.requestClose() ?? true;
          }
          return true;
        },
        onFolderRenamed: (previous, next) {
          final editor = _editorKey.currentState;
          if (editor != null && p.isWithin(previous, editor.path)) {
            editor.updatePath(
              p.join(next, p.relative(editor.path, from: previous)),
            );
          }
          final links = _links;
          if (links?.path != null && p.isWithin(previous, links!.path!)) {
            setState(
              () => _links = (
                api: links.api,
                path: p.join(next, p.relative(links.path!, from: previous)),
              ),
            );
          }
        },
        onFolderDeleted: (path) => setState(() {
          if (_document != null &&
              p.isWithin(
                path,
                _editorKey.currentState?.path ?? _document!.path,
              )) {
            _document = null;
          }
          if (_links?.path != null && p.isWithin(path, _links!.path!)) {
            _links = null;
          }
        }),
        builder: (context, items, actions, trash, messages, folders) {
          final gallery = ScrollConfiguration(
            behavior: AppScrollBehavior(
              fadeExtent: 56,
              fadeColor: context.colors.surfaceDim,
              fadeStart: false,
              stretchOverscroll: false,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: MarkdownNotesPanel(
                handleSystemBack: _document == null && _links == null,
                projects: widget.projects,
                state: model.graphMarkdownState,
                libraryItems: items,
                libraryFolders: folders,
                libraryActions: actions,
                libraryTrash: trash,
                libraryMessages: messages,
                onRename: model.canRenameMarkdown ? _renameNote : null,
                onDelete: model.canDeleteMarkdown ? _deleteNote : null,
                onCreateFolder: model.canOrganizeMarkdown
                    ? model.createMarkdownFolder
                    : null,
                onMove: model.canOrganizeMarkdown
                    ? model.moveMarkdownNote
                    : null,
                onOpen: (note, {required editing}) =>
                    _openNote(note, editing: editing),
                onCreate: model.canCreateMarkdown ? _createNote : null,
              ),
            ),
          );
          return LayoutBuilder(
            builder: (context, constraints) {
              final document = _document;
              final links = _links;
              final hasPanel = document != null || links != null;
              final wide = constraints.maxWidth >= 900;
              final galleryWidth = (constraints.maxWidth * .30).clamp(
                300.0,
                420.0,
              );
              final maxPanelWidth = (constraints.maxWidth - 340).clamp(
                360.0,
                double.infinity,
              );
              final panelWidth = wide
                  ? (_panelWidth ?? constraints.maxWidth - galleryWidth - 28)
                        .clamp(360.0, maxPanelWidth)
                  : constraints.maxWidth - 32;
              return CallbackShortcuts(
                bindings: {
                  if (hasPanel)
                    const SingleActivator(LogicalKeyboardKey.escape):
                        _closePanel,
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      right: hasPanel && wide ? panelWidth + 12 : 0,
                      child: Offstage(
                        offstage: hasPanel && !wide,
                        child: gallery,
                      ),
                    ),
                    if (hasPanel)
                      Positioned(
                        top: 16,
                        right: 16,
                        bottom: 16,
                        width: panelWidth,
                        child: document != null
                            ? MarkdownNoteEditor(
                                key: _editorKey,
                                embedded: true,
                                title: document.title,
                                path: document.path,
                                initialContent: document.content,
                                startEditing: document.editing,
                                modifiedAt: document.modifiedAt,
                                tagSuggestions: () => document.model.noteTags,
                                projects: widget.projects,
                                links: document.model.linksApi,
                                pathChanges: document.model.notePathChanges,
                                noteSuggestions: () =>
                                    _linkNotes(document.model),
                                fileSuggestions: () async {
                                  await document.model.refreshAttachments();
                                  return document.model.attachments;
                                },
                                onOpenLocalLink: _openLocalLink,
                                onClosed: () =>
                                    setState(() => _document = null),
                                onRename:
                                    document.readOnly ||
                                        !document.model.canRenameMarkdown
                                    ? null
                                    : document.model.renameMarkdownNote,
                                onSave: document.readOnly
                                    ? null
                                    : document.model.updateNoteContent,
                                onCreate: document.create,
                                createTitleExists: document.create == null
                                    ? null
                                    : (title) => document.model
                                          .markdownNoteTitleExistsInFolder(
                                            p.dirname(document.path),
                                            title,
                                          ),
                              )
                            : LinksPanel(
                                key: ValueKey((links!.api, links.path)),
                                api: links.api,
                                initialSelectedPath: links.path,
                                detailsOnly: links.path != null,
                                onClose: _closePanel,
                                notes: model.graphMarkdownState,
                                projects: widget.projects,
                                tagSuggestions: () => model.noteTags,
                                onOpenNote: _openNote,
                              ),
                      ),
                    if (hasPanel && wide)
                      Positioned(
                        top: 16,
                        bottom: 16,
                        right: panelWidth + 10,
                        width: 12,
                        child: ResourcePanelResizeHandle(
                          width: panelWidth,
                          minimum: 360,
                          maximum: maxPanelWidth,
                          onResize: (width) =>
                              setState(() => _panelWidth = width),
                          onReset: () => setState(() => _panelWidth = null),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

Future<void> openFileNoteEditor(
  BuildContext context,
  ResourcesViewModel viewModel,
  String title,
  String path, {
  String? cachedContent,
  bool startEditing = false,
  ProjectsQueries? projects,
}) async {
  String content;
  var readOnly = false;
  try {
    content = await viewModel.readNoteContent(path);
  } catch (error) {
    if (!context.mounted) return;
    if (cachedContent == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.noteOpenError(error.toString()))),
      );
      return;
    }
    content = cachedContent;
    readOnly = true;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => MarkdownNoteEditor(
      title: title,
      path: path,
      initialContent: content,
      modifiedAt: viewModel.vaultNotes
          .where((note) => p.equals(note.absolutePath, path))
          .firstOrNull
          ?.modifiedAt,
      startEditing: startEditing,
      tagSuggestions: () => viewModel.noteTags,
      projects: projects,
      links: viewModel.linksApi,
      pathChanges: viewModel.notePathChanges,
      noteSuggestions: () => [
        ...viewModel.graphMarkdownState.notes,
        if (SettingsService.showLibraryObsidianVault.value)
          ...?viewModel.obsidianState?.notes,
      ],
      fileSuggestions: () async {
        await viewModel.refreshAttachments();
        return viewModel.attachments;
      },
      onOpenLocalLink: (path) async {
        final note = [
          ...viewModel.graphMarkdownState.notes,
          ...?viewModel.obsidianState?.notes,
        ].where((note) => p.equals(note.absolutePath, path)).firstOrNull;
        if (note != null && context.mounted) {
          await openFileNoteEditor(
            context,
            viewModel,
            note.title,
            note.absolutePath,
            projects: projects,
          );
        } else if (!await openResourceFile(path)) {
          throw StateError('File unavailable');
        }
      },
      onRename: readOnly || !viewModel.canRenameMarkdown
          ? null
          : viewModel.renameMarkdownNote,
      onSave: readOnly ? null : viewModel.updateNoteContent,
    ),
  );
}
