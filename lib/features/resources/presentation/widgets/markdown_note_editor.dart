import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:file_selector/file_selector.dart' show openFile;
import 'package:life_os/core/updates/update_scope.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:life_os/core/ui/unsaved_changes_dialog.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:path/path.dart' as p;
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'note_properties_panel.dart';
import 'markdown_formatting.dart';
import 'markdown_formatting_toolbar.dart';
import 'markdown_link_dialog.dart';
import 'markdown_link_target.dart';
import 'markdown_saved_reference.dart';
import '../resource_file_opener.dart';
import 'package:url_launcher/url_launcher.dart';

import 'markdown_source_field.dart';
import 'note_widgets/markdown_widget.dart';
import 'note_widgets/widget_templates.dart';

class MarkdownNoteEditor extends StatefulWidget {
  const MarkdownNoteEditor({
    super.key,
    required this.title,
    required this.path,
    required this.initialContent,
    required this.startEditing,
    this.onRename,
    this.onSave,
    this.onCreate,
    this.createTitleExists,
    this.projects,
    this.links,
    this.noteSuggestions,
    this.fileSuggestions,
    this.onOpenLocalLink,
    this.pathChanges,
    this.modifiedAt,
    this.tagSuggestions,
    this.embedded = false,
    this.onClosed,
  });

  final String title;
  final String path;
  final String initialContent;
  final bool startEditing;
  final Future<String> Function(String path, String title)? onRename;
  final Future<void> Function(String path, String text)? onSave;

  /// Creates the file on the first save and returns its real path.
  final Future<String> Function(String title, String text)? onCreate;
  final Future<bool> Function(String title)? createTitleExists;
  final ProjectsQueries? projects;
  final LinksLibraryApi? links;
  final List<VaultNote> Function()? noteSuggestions;
  final Future<List<CanvasAttachment>> Function()? fileSuggestions;
  final Future<void> Function(String path)? onOpenLocalLink;
  final Stream<NotePathChange>? pathChanges;
  final DateTime? modifiedAt;
  final List<String> Function()? tagSuggestions;
  final bool embedded;
  final VoidCallback? onClosed;

  @override
  MarkdownNoteEditorState createState() => MarkdownNoteEditorState();
}

enum _NoteMode {
  live(Icons.edit_note),
  edit(Icons.code),
  preview(Icons.visibility_outlined),
  split(Icons.vertical_split_outlined);

  const _NoteMode(this.icon);
  final IconData icon;

  String label(BuildContext context) => switch (this) {
    live => 'Live Preview',
    edit => context.l10n.noteEditMode,
    preview => context.l10n.preview,
    split => context.l10n.noteSplitMode,
  };
}

class MarkdownNoteEditorState extends State<MarkdownNoteEditor> {
  late bool _newDocument = widget.onCreate != null;
  late final _draftTitle = TextEditingController(text: widget.title);
  final _titleFocus = FocusNode();
  bool _editingTitle = false;
  Object? _renameError;
  bool get _editable => widget.onSave != null || widget.onCreate != null;
  bool _checkingTitle = false;
  bool _nameTaken = false;
  int _titleRequest = 0;
  bool get _validTitle => _newDocument
      ? _draftTitle.text.trim().isNotEmpty && !_checkingTitle && !_nameTaken
      : !_editingTitle || _draftTitle.text.trim().isNotEmpty;

  Future<void> _titleChanged(String value) async {
    final request = ++_titleRequest;
    final check = widget.createTitleExists;
    final title = value.trim();
    setState(() {
      _checkingTitle = check != null && title.isNotEmpty;
      _nameTaken = false;
      _error = null;
    });
    if (check == null || title.isEmpty) return;
    var taken = false;
    try {
      taken = await check(title);
    } catch (_) {
      // Saving reports storage errors; a failed check must not lose the draft.
    }
    if (!mounted || request != _titleRequest) return;
    setState(() {
      _checkingTitle = false;
      _nameTaken = taken;
    });
  }

  late final _controller = MarkdownSourceController(
    text: widget.initialContent,
  );
  final _sourceFocus = FocusNode();
  var _sourceScroll = ScrollController();
  var _liveScroll = ScrollController();
  final _fullScreenOverlay = OverlayPortalController();
  bool _fullScreen = false;
  bool _movingSurface = false;
  var _previewScroll = ScrollController();
  ThemeData? _previewTheme;
  bool? _previewRoomy;
  MarkdownStyleSheet? _previewStyle;
  late String _path = widget.path;
  late String _title = widget.title;
  late var _mode = _editable ? _NoteMode.live : _NoteMode.preview;
  bool _saving = false;
  bool _renaming = false;
  bool _confirmingClose = false;
  bool _propertiesExpanded = true;
  String? _error;
  NoteProperties? _previewProperties;
  String? _lastText;
  late String _savedContent = widget.initialContent;
  StreamSubscription<LinksState>? _linksSubscription;
  StreamSubscription<NotePathChange>? _pathSubscription;
  List<NotePathChange>? _savingPathChanges;
  LinksState _linksState = LinksState();
  String _unavailableLink = 'Saved link unavailable';

  @override
  void initState() {
    super.initState();
    _lastText = _controller.text;
    _controller.addListener(_documentChanged);
    _bindLinks();
    _bindPaths();
    if (_newDocument && widget.title.isNotEmpty) _titleChanged(widget.title);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unavailableLink = context.l10n.noteSavedLinkUnavailable;
    _applyLinks(widget.links?.linksState ?? LinksState());
  }

  @override
  void didUpdateWidget(covariant MarkdownNoteEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.links != widget.links) {
      _bindLinks();
      _applyLinks(_linksState);
    }
    if (oldWidget.pathChanges != widget.pathChanges) _bindPaths();
  }

  void _bindPaths() {
    unawaited(_pathSubscription?.cancel());
    _pathSubscription = widget.pathChanges?.listen(_applyPathChange);
  }

  void _applyPathChange(NotePathChange change) {
    if (!mounted) return;
    _savingPathChanges?.add(change);
    final oldPath = _path;
    TextEditingValue rewrite(TextEditingValue value) {
      final result = rewriteLocalMarkdownLinks(
        value.text,
        notePath: oldPath,
        previousPath: change.previousPath,
        path: change.path,
      );
      return value.copyWith(
        text: result.text,
        selection: TextSelection(
          baseOffset: result.mapOffset(value.selection.baseOffset),
          extentOffset: result.mapOffset(value.selection.extentOffset),
          affinity: value.selection.affinity,
          isDirectional: value.selection.isDirectional,
        ),
        composing: value.composing.isValid
            ? TextRange(
                start: result.mapOffset(value.composing.start),
                end: result.mapOffset(value.composing.end),
              )
            : value.composing,
      );
    }

    _savedContent = rewrite(TextEditingValue(text: _savedContent)).text;
    _path = remapLocalPath(oldPath, change.previousPath, change.path);
    if (_path != oldPath) _title = p.basenameWithoutExtension(_path);
    _controller.rebasePresentation(rewrite);
    setState(() {});
  }

  void _bindLinks() {
    unawaited(_linksSubscription?.cancel());
    _linksState = widget.links?.linksState ?? LinksState();
    final api = widget.links;
    _linksSubscription = api?.watchLinks().listen(
      (state) {
        if (identical(widget.links, api)) _applyLinks(state);
      },
      onError: (Object _) {
        /* Keep the last successfully indexed snapshot. */
      },
    );
  }

  TextEditingValue _refreshCaptions(TextEditingValue value) =>
      refreshSavedLinkCaptions(value, _linksState, _unavailableLink);

  void _applyLinks(LinksState state) {
    if (!mounted) return;
    _linksState = state;
    // Both the baseline and history use the same presentation. A library rename
    // must not mark an otherwise unchanged note dirty or consume undo steps.
    _savedContent = _refreshCaptions(
      TextEditingValue(text: _savedContent),
    ).text;
    _controller.rebasePresentation(_refreshCaptions);
    setState(() {});
  }

  void _documentChanged() {
    if (_lastText == _controller.text) return;
    _lastText = _controller.text;
    _error = null;
    if (mounted) setState(() {});
  }

  NoteProperties get _properties {
    final previous = _previewProperties;
    if (previous != null && previous.source == _controller.text) {
      return previous;
    }
    return _previewProperties = NoteProperties.parse(_controller.text);
  }

  bool get _dirty =>
      (_editable &&
          (_controller.text != _savedContent ||
              (_newDocument && _draftTitle.text != widget.title))) ||
      (_editingTitle && _draftTitle.text.trim() != _title);

  String get path => _path;

  void updatePath(String path) {
    if (!p.equals(_path, path)) _applyPathChange(NotePathChange(_path, path));
  }

  void startEditing() {
    if (_editable) setState(() => _mode = _NoteMode.live);
  }

  void _toggleFullScreen() {
    if (_movingSurface) return;
    final sourceOffset = _sourceScroll.hasClients ? _sourceScroll.offset : 0.0;
    final liveOffset = _liveScroll.hasClients ? _liveScroll.offset : 0.0;
    final previewOffset = _previewScroll.hasClients
        ? _previewScroll.offset
        : 0.0;
    final restoreFocus = _sourceFocus.hasFocus;
    final restoreTitleFocus = _titleFocus.hasFocus;
    setState(() {
      _fullScreen = !_fullScreen;
      _movingSurface = true;
    });
    if (_fullScreen) {
      _fullScreenOverlay.show();
    } else {
      _fullScreenOverlay.hide();
    }
    // Let the old surface and its nested tooltip/menu portals finish detaching
    // before mounting the new surface. Reparenting active portals by GlobalKey
    // inside a LayoutBuilder can mutate the root overlay during layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sourceScroll.dispose();
      _liveScroll.dispose();
      _previewScroll.dispose();
      _sourceScroll = ScrollController(initialScrollOffset: sourceOffset);
      _liveScroll = ScrollController(initialScrollOffset: liveOffset);
      _previewScroll = ScrollController(initialScrollOffset: previewOffset);
      setState(() => _movingSurface = false);
      if (restoreTitleFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _editingTitle) _titleFocus.requestFocus();
        });
      }
      if (restoreFocus) {
        final liveController = _liveScroll;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _saving) return;
          _sourceFocus.requestFocus();
          // EditableText reveals the caret after focus attaches. Restore the
          // saved viewport after that request, rather than letting it move the
          // new full-document viewport during the surface transition.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted ||
                  !identical(_liveScroll, liveController) ||
                  !liveController.hasClients) {
                return;
              }
              final position = liveController.position;
              liveController.jumpTo(
                liveOffset.clamp(
                  position.minScrollExtent,
                  position.maxScrollExtent,
                ),
              );
            });
            WidgetsBinding.instance.scheduleFrame();
          });
        });
      }
    });
  }

  Future<void> dismiss() async {
    if (_editingTitle) {
      _cancelRename();
    } else if (_fullScreen) {
      _toggleFullScreen();
    } else {
      await requestClose();
    }
  }

  void _close() {
    if (_fullScreen) _fullScreenOverlay.hide();
    if (widget.onClosed case final close?) {
      close();
    } else {
      Navigator.pop(context);
    }
  }

  Future<bool> requestClose() async {
    if (_saving || _renaming || _confirmingClose) return false;
    if (!_dirty) {
      _close();
      return true;
    }
    _confirmingClose = true;
    try {
      final decision = await showUnsavedChangesDialog(
        context,
        saveEnabled: _validTitle,
      );
      if (!mounted) return false;
      switch (decision) {
        case UnsavedChangesDecision.save:
          return await _save(closeAfterSave: true);
        case UnsavedChangesDecision.discard:
          _close();
          return true;
        case UnsavedChangesDecision.keepEditing:
        case null:
          return false;
      }
    } finally {
      _confirmingClose = false;
    }
  }

  @override
  void dispose() {
    unawaited(_linksSubscription?.cancel());
    unawaited(_pathSubscription?.cancel());
    _controller.removeListener(_documentChanged);
    _controller.dispose();
    _draftTitle.dispose();
    _titleFocus.dispose();
    _sourceFocus.dispose();
    _sourceScroll.dispose();
    _liveScroll.dispose();
    _previewScroll.dispose();
    super.dispose();
  }

  void _startRename() {
    if (_saving || _renaming || _newDocument || widget.onRename == null) return;
    _draftTitle.value = TextEditingValue(
      text: _title,
      selection: TextSelection(baseOffset: 0, extentOffset: _title.length),
    );
    setState(() {
      _editingTitle = true;
      _renameError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingTitle) _titleFocus.requestFocus();
    });
  }

  void _cancelRename() {
    if (_renaming) return;
    _titleFocus.unfocus();
    setState(() {
      _editingTitle = false;
      _renameError = null;
    });
  }

  Future<bool> _rename() async {
    if (!_editingTitle) return true;
    final rename = widget.onRename;
    if (_saving || _renaming || rename == null || !_validTitle) return false;
    final title = _draftTitle.text.trim();
    if (title == _title) {
      _cancelRename();
      return true;
    }
    setState(() {
      _renaming = true;
      _renameError = null;
    });
    try {
      final path = await rename(_path, title);
      if (!mounted) return false;
      updatePath(path);
      _titleFocus.unfocus();
      setState(() {
        _renaming = false;
        _editingTitle = false;
      });
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _renaming = false;
        _renameError = error;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _editingTitle) _titleFocus.requestFocus();
      });
      return false;
    }
  }

  Future<bool> _save({bool closeAfterSave = false}) async {
    final save = widget.onSave;
    if (_saving || _renaming || !_validTitle) return false;
    if (_editingTitle && !await _rename()) return false;
    if (!mounted || _saving || _renaming) return false;
    if (!_editable) {
      if (closeAfterSave) _close();
      return true;
    }
    final content = _controller.text;
    final sourcePath = _path;
    final pathChanges = _savingPathChanges = <NotePathChange>[];
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_newDocument) {
        final path = await widget.onCreate!(_draftTitle.text.trim(), content);
        if (!mounted) return false;
        _path = path;
        _title = p.basenameWithoutExtension(path);
        _newDocument = false;
      } else {
        if (save == null) return false;
        await save(_path, content);
      }
      if (!mounted) return false;
      var savedContent = content;
      var savedPath = sourcePath;
      for (final change in pathChanges) {
        savedContent = rewriteLocalMarkdownLinks(
          savedContent,
          notePath: savedPath,
          previousPath: change.previousPath,
          path: change.path,
        ).text;
        savedPath = remapLocalPath(savedPath, change.previousPath, change.path);
      }
      _savingPathChanges = null;
      setState(() {
        _savedContent = _refreshCaptions(
          TextEditingValue(text: savedContent),
        ).text;
        _saving = false;
      });
      if (closeAfterSave) {
        if (_dirty) return false;
        _close();
      }
      return true;
    } catch (error) {
      _savingPathChanges = null;
      if (!mounted) return false;
      setState(() {
        _saving = false;
        _error = error is MarkdownNoteNameConflict
            ? context.l10n.noteNameConflict
            : error.toString();
      });
      return false;
    }
  }

  bool get _canSave =>
      _editable && !_saving && !_renaming && _dirty && _validTitle;

  void _saveChanges() {
    if (_canSave) unawaited(_save(closeAfterSave: !widget.embedded));
  }

  @override
  Widget build(BuildContext context) => UpdateBlocker(
    blocked: _dirty || _saving || _renaming || _newDocument,
    child: CallbackShortcuts(
      bindings: {
        for (final meta in [false, true])
          SingleActivator(
            LogicalKeyboardKey.keyS,
            control: !meta,
            meta: meta,
            includeRepeats: false,
          ): _saveChanges,
      },
      child: _buildEditor(context),
    ),
  );

  Widget _buildEditor(BuildContext context) {
    // The screen deck keeps inactive pages mounted with their tickers disabled.
    final active = !widget.embedded || TickerMode.valuesOf(context).enabled;
    final content = _movingSurface
        ? const SizedBox.expand()
        : LayoutBuilder(
            builder: (context, constraints) {
              final width = widget.embedded || _fullScreen
                  ? constraints.maxWidth
                  : math.min(1232.0, constraints.maxWidth);
              final height = widget.embedded || _fullScreen
                  ? constraints.maxHeight
                  : math.min(726.0, constraints.maxHeight);
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final roomy = width >= 1000 * textScale;
              final canSplit = width >= 840 * textScale;
              final minHeight = 560.0 * math.max(1.0, textScale);
              return SingleChildScrollView(
                primary: false,
                physics: height < minHeight
                    ? null
                    : const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: width,
                  height: math.max(height, minHeight),
                  child: _layout(context, roomy: roomy, canSplit: canSplit),
                ),
              );
            },
          );
    return PopScope<void>(
      canPop:
          !active ||
          (!_fullScreen &&
              !widget.embedded &&
              !_saving &&
              !_renaming &&
              !_editingTitle &&
              !_dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && active) dismiss();
      },
      child: ExcludeFocus(
        excluding: !active,
        child: Actions(
          actions: {
            DismissIntent: CallbackAction<DismissIntent>(
              onInvoke: (_) {
                dismiss();
                return null;
              },
            ),
          },
          child: FocusScope(
            autofocus: true,
            child: OverlayPortal(
              controller: _fullScreenOverlay,
              overlayLocation: OverlayChildLocation.rootOverlay,
              overlayChildBuilder: (context) => Positioned.fill(
                child: BlockSemantics(
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ModalBarrier(
                          dismissible: false,
                          color: Colors.black54,
                        ),
                      ),
                      Positioned.fill(
                        child: SafeArea(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              12,
                              12,
                              12 + MediaQuery.viewInsetsOf(context).bottom,
                            ),
                            child: FocusScope(
                              autofocus: true,
                              child: Material(
                                key: const ValueKey(
                                  'resource-note-fullscreen-window',
                                ),
                                color: context.colors.surface,
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(
                                    color: context.colors.borderGlass,
                                  ),
                                ),
                                child: content,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              child: _fullScreen
                  ? const SizedBox.expand()
                  : widget.embedded
                  ? Material(
                      key: const ValueKey('resource-note-side-panel'),
                      color: context.colors.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: context.colors.borderGlass),
                      ),
                      child: content,
                    )
                  : Dialog(
                      insetPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      backgroundColor: context.colors.surface,
                      surfaceTintColor: Colors.transparent,
                      elevation: 12,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: context.colors.borderGlass),
                      ),
                      child: content,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context, {
    required bool roomy,
    required bool canSplit,
  }) {
    final canEdit = _editable;
    final mode = switch (_mode) {
      _NoteMode.split when !canSplit => _NoteMode.edit,
      _ => _mode,
    };
    final padding = roomy ? 20.0 : 12.0;
    final details = _error;
    final error = details == null ? null : context.l10n.noteSaveError(details);
    final modes = _ModePicker(
      mode: mode,
      showSplit: canSplit,
      onChanged: _saving
          ? null
          : (value) {
              if (value == _NoteMode.preview) _sourceFocus.unfocus();
              setState(() => _mode = value);
            },
    );
    final close = IconButton(
      tooltip: context.l10n.close,
      onPressed: _saving ? null : requestClose,
      style: IconButton.styleFrom(
        foregroundColor: context.colors.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: context.colors.borderGlass),
        ),
      ),
      icon: const Icon(Icons.close, size: 19),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(padding, roomy ? 24 : 12, padding, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _titleBar(roomy: canSplit)),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('resource-note-fullscreen'),
                tooltip: _fullScreen
                    ? context.l10n.noteExitFullScreen
                    : context.l10n.noteEnterFullScreen,
                onPressed: _saving || _renaming || _movingSurface
                    ? null
                    : _toggleFullScreen,
                icon: Icon(
                  _fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OverflowBar(
            spacing: 12,
            overflowSpacing: 8,
            alignment: canEdit
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              if (canEdit) modes,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canEdit) _saveButton(),
                  const SizedBox(width: 8),
                  close,
                ],
              ),
            ],
          ),
          if (!canEdit) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.noteOriginalUnavailable,
              style: context.typography.bodySm,
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mode == _NoteMode.live)
                  Expanded(
                    child: _NotePane(
                      key: const ValueKey('note-live-pane'),
                      icon: Icons.edit_note,
                      label: null,
                      overlayContent: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _optionsPanel(live: true),
                          _propertiesOverlay(live: true),
                        ],
                      ),
                      overlayBuilder: (headerInset) => _liveEditor(headerInset),
                    ),
                  ),
                if (mode == _NoteMode.edit || mode == _NoteMode.split)
                  Expanded(
                    flex: 11,
                    child: ListenableBuilder(
                      listenable: _sourceFocus,
                      builder: (_, child) => _NotePane(
                        icon: Icons.code,
                        label: mode == _NoteMode.split ? 'Markdown' : null,
                        focused: _sourceFocus.hasFocus,
                        child: child!,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Column(
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: constraints.maxHeight * .6,
                              ),
                              child: SingleChildScrollView(
                                primary: false,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _optionsPanel(
                                      live: mode != _NoteMode.split,
                                    ),
                                    if (mode != _NoteMode.split)
                                      _propertiesOverlay(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: CallbackShortcuts(
                                bindings: {
                                  for (final meta in [false, true]) ...{
                                    SingleActivator(
                                      LogicalKeyboardKey.keyZ,
                                      control: !meta,
                                      meta: meta,
                                    ): () =>
                                        _format(MarkdownFormat.undo),
                                    SingleActivator(
                                      LogicalKeyboardKey.keyZ,
                                      control: !meta,
                                      meta: meta,
                                      shift: true,
                                    ): () =>
                                        _format(MarkdownFormat.redo),
                                    SingleActivator(
                                      LogicalKeyboardKey.keyY,
                                      control: !meta,
                                      meta: meta,
                                    ): () =>
                                        _format(MarkdownFormat.redo),
                                    SingleActivator(
                                      LogicalKeyboardKey.keyB,
                                      control: !meta,
                                      meta: meta,
                                    ): () =>
                                        _format(MarkdownFormat.bold),
                                    SingleActivator(
                                      LogicalKeyboardKey.keyI,
                                      control: !meta,
                                      meta: meta,
                                    ): () =>
                                        _format(MarkdownFormat.italic),
                                    SingleActivator(
                                      LogicalKeyboardKey.keyU,
                                      control: !meta,
                                      meta: meta,
                                    ): () =>
                                        _format(MarkdownFormat.underline),
                                  },
                                },
                                child: MarkdownSourceField(
                                  controller: _controller,
                                  scrollController: _sourceScroll,
                                  focus: _sourceFocus,
                                  enabled: !_saving,
                                  onChanged: (_) {},
                                  onSaveLink: widget.links == null
                                      ? null
                                      : _bookmarkLink,
                                  onOpenLink: _openLink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (mode == _NoteMode.split) const SizedBox(width: 16),
                if (mode == _NoteMode.preview || mode == _NoteMode.split)
                  Expanded(
                    flex: 10,
                    child: _NotePane(
                      key: const ValueKey('note-preview-pane'),
                      icon: Icons.visibility_outlined,
                      label: mode == _NoteMode.split
                          ? context.l10n.preview
                          : null,
                      trailing: _propertiesToggle(),
                      overlayContent: _propertiesOverlay(),
                      overlayBuilder: (headerInset) => _preview(
                        context,
                        roomy: roomy,
                        headerInset: headerInset,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.typography.bodySm.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _saveButton() {
    return FilledButton.icon(
      key: const ValueKey('resource-note-save'),
      onPressed: _canSave ? _saveChanges : null,
      style: FilledButton.styleFrom(
        backgroundColor: context.colors.accentFill,
        foregroundColor: context.colors.isDark
            ? context.colors.surfaceDim
            : context.colors.onAccentFill,
        disabledBackgroundColor: context.colors.surfaceBright,
        disabledForegroundColor: context.colors.onSurfaceVariant.withValues(
          alpha: .52,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        minimumSize: const Size(0, 44),
        shape: const StadiumBorder(),
        textStyle: context.typography.bodySm.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: const Icon(Icons.save_outlined, size: 18),
      label: Text(_saving ? context.l10n.savingInProgress : context.l10n.save),
    );
  }

  Widget _titleBar({required bool roomy}) {
    final parent = p.basename(p.dirname(_path));
    final location = _newDocument
        ? p.dirname(_path)
        : parent.isEmpty
        ? p.basenameWithoutExtension(_path)
        : '$parent / ${p.basenameWithoutExtension(_path)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          location,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.codeLabel.copyWith(
            color: context.colors.onSurfaceVariant.withValues(alpha: .78),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Flexible(
              child: _newDocument
                  ? TextField(
                      key: const ValueKey('markdown-note-title'),
                      controller: _draftTitle,
                      autofocus: true,
                      enabled: !_saving,
                      style: context.typography.headlineLgMobile.copyWith(
                        fontSize: 20,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.newMarkdownNote,
                        errorText: _nameTaken
                            ? context.l10n.noteNameConflict
                            : null,
                        errorMaxLines: 2,
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: _titleChanged,
                    )
                  : _editingTitle
                  ? _inlineTitleField()
                  : _titleLabel(),
            ),
            if (_editingTitle) ...[
              IconButton(
                key: const ValueKey('resource-note-title-confirm'),
                tooltip: context.l10n.rename,
                icon: const Icon(Icons.check, size: 18),
                color: context.colors.primary,
                onPressed: _saving || _renaming || !_validTitle
                    ? null
                    : _rename,
              ),
              IconButton(
                key: const ValueKey('resource-note-title-cancel'),
                tooltip: context.l10n.cancel,
                icon: const Icon(Icons.close, size: 18),
                color: context.colors.onSurfaceVariant,
                onPressed: _renaming ? null : _cancelRename,
              ),
            ],
            if (roomy && _dirty) ...[
              const SizedBox(width: 8),
              Flexible(child: _unsavedBadge()),
            ],
          ],
        ),
        if (!roomy && _dirty) ...[const SizedBox(height: 6), _unsavedBadge()],
      ],
    );
  }

  TextStyle get _titleStyle => context.typography.headlineLgMobile.copyWith(
    color: context.colors.onSurface,
    fontFamilyFallback: const ['Inter'],
    fontSize: 20,
    letterSpacing: -.4,
  );

  Widget _titleLabel() {
    final label = Text(
      _title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _titleStyle,
    );
    if (widget.onRename == null) return label;
    return Tooltip(
      message: context.l10n.renameNote,
      child: InkWell(
        key: const ValueKey('resource-note-title'),
        onTap: _saving || _renaming ? null : _startRename,
        borderRadius: BorderRadius.circular(4),
        child: label,
      ),
    );
  }

  Widget _inlineTitleField() => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancelRename},
    child: TextField(
      key: const ValueKey('resource-note-title-input'),
      controller: _draftTitle,
      focusNode: _titleFocus,
      enabled: !_saving && !_renaming,
      style: _titleStyle,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        isDense: true,
        hintText: context.l10n.fileName,
        errorText: switch (_renameError) {
          null => null,
          MarkdownNoteNameConflict() => context.l10n.noteNameConflict,
          MarkdownNoteRenameValidation(:final problem) => switch (problem) {
            MarkdownNoteRenameProblem.invalidName =>
              context.l10n.noteInvalidFileName,
            MarkdownNoteRenameProblem.unsupportedFile =>
              context.l10n.noteUnsupportedRename,
          },
          ArgumentError(:final message) => '$message',
          final error => context.l10n.noteRenameError(error.toString()),
        },
        errorMaxLines: 3,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      onChanged: (_) => setState(() => _renameError = null),
      onSubmitted: (_) => _rename(),
    ),
  );

  Widget _unsavedBadge() => Container(
    key: const ValueKey('resource-note-unsaved'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: context.colors.primaryContainer.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 4, color: context.colors.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            context.l10n.noteUnsavedChanges,
            style: context.typography.bodySm.copyWith(
              color: context.colors.primary,
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _propertiesOverlay({bool live = false}) => Listener(
    onPointerSignal: (event) {
      final scroll = live ? _liveScroll : _previewScroll;
      if (event is! PointerScrollEvent || !scroll.hasClients) return;
      final position = scroll.position;
      final target = (position.pixels + event.scrollDelta.dy).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (target == position.pixels) return;
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        if (mounted && scroll.hasClients) {
          scroll.position.pointerScroll(event.scrollDelta.dy);
        }
      });
    },
    child: Offstage(
      offstage: !_propertiesExpanded,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: NotePropertiesPanel(
          content: _controller.text,
          projects: widget.projects,
          tagSuggestions: widget.tagSuggestions,
          modifiedAt: widget.modifiedAt,
          scrollable: false,
          compact: true,
          onChanged: _editable && !_saving
              ? (text) => _controller.text = text
              : null,
        ),
      ),
    ),
  );
  Widget _propertiesToggle() => IconButton(
    key: const ValueKey('note-properties-toggle'),
    tooltip: _propertiesExpanded ? context.l10n.collapse : context.l10n.expand,
    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
    padding: const EdgeInsets.all(4),
    style: IconButton.styleFrom(
      foregroundColor: context.colors.onSurfaceVariant,
      backgroundColor: context.colors.surfaceBright,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: context.colors.borderGlass),
      ),
    ),
    icon: Icon(
      _propertiesExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
      size: 18,
    ),
    onPressed: () {
      FocusScope.of(context).unfocus();
      setState(() => _propertiesExpanded = !_propertiesExpanded);
    },
  );

  Widget _optionsPanel({bool live = false}) {
    final canEdit = _editable && !_saving;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.colors.isDark
              ? const [Color(0xFF252225), Color(0xFF1C1A1C)]
              : [context.colors.surface, context.colors.surfaceContainerLow],
        ),
        border: Border.all(color: context.colors.borderGlass),
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: MarkdownFormattingToolbar(
        enabled: canEdit && _properties.error == null,
        canUndo: canEdit && _controller.canUndo,
        canRedo: canEdit && _controller.canRedo,
        editing: true,
        preview: false,
        onAction: _format,
        onHeading: _heading,
        trailing: live ? _propertiesToggle() : null,
        showModeControls: false,
        onEdit: canEdit ? () => setState(() => _mode = _NoteMode.edit) : null,
        onPreview: () {
          _sourceFocus.unfocus();
          setState(() => _mode = _NoteMode.preview);
        },
      ),
    );
  }

  Widget _liveEditor(double headerInset) => CallbackShortcuts(
    bindings: {
      for (final meta in [false, true]) ...{
        SingleActivator(
          LogicalKeyboardKey.keyB,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.bold),
        SingleActivator(
          LogicalKeyboardKey.keyI,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.italic),
        SingleActivator(
          LogicalKeyboardKey.keyU,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.underline),
        SingleActivator(
          LogicalKeyboardKey.keyK,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.link),
        SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.undo),
        SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: !meta,
          meta: meta,
          shift: true,
        ): () =>
            _format(MarkdownFormat.redo),
        SingleActivator(
          LogicalKeyboardKey.keyY,
          control: !meta,
          meta: meta,
        ): () =>
            _format(MarkdownFormat.redo),
        const SingleActivator(LogicalKeyboardKey.tab): () => _indentLive(false),
        const SingleActivator(LogicalKeyboardKey.tab, shift: true): () =>
            _indentLive(true),
      },
    },
    child: MarkdownSourceField(
      controller: _controller,
      scrollController: _liveScroll,
      focus: _sourceFocus,
      enabled: !_saving,
      livePreview: true,
      headerInset: headerInset,
      onChanged: (_) {},
      onSaveLink: widget.links == null ? null : _bookmarkLink,
      onOpenLink: _openLink,
    ),
  );

  void _indentLive(bool outdent) {
    final value = _formattingValue();
    if (value == null) return;
    final start = value.selection.start == 0
        ? 0
        : value.text.lastIndexOf('\n', value.selection.start - 1) + 1;
    final newline = value.text.indexOf('\n', value.selection.end);
    final end = newline < 0 ? value.text.length : newline;
    final lines = value.text.substring(start, end).split('\n');
    if (!lines.every(
      (line) => RegExp(r'^\s*(?:[-+*] |\d+[.)] |> )').hasMatch(line),
    )) {
      return;
    }
    final replacement = lines
        .map(
          (line) => outdent
              ? line.replaceFirst(RegExp(r'^(?: {1,2}|\t)'), '')
              : '  $line',
        )
        .join('\n');
    final delta = replacement.length - (end - start);
    final firstDelta = outdent
        ? -(RegExp(r'^(?: {1,2}|\t)').stringMatch(lines.first)?.length ?? 0)
        : 2;
    _commitFormat(
      value.copyWith(
        text: value.text.replaceRange(start, end, replacement),
        selection: TextSelection(
          baseOffset: (value.selection.start + firstDelta).clamp(
            start,
            end + delta,
          ),
          extentOffset: (value.selection.end + delta).clamp(start, end + delta),
        ),
      ),
    );
  }

  TextEditingValue? _formattingValue() {
    if (!_editable || _saving || _properties.error != null) {
      return null;
    }
    var value = _controller.value;
    var selection = value.selection;
    final bodyStart = value.text.length - _properties.body.length;
    if (!selection.isValid || selection.end > value.text.length) {
      selection = TextSelection.collapsed(offset: value.text.length);
    }
    if (selection.start < bodyStart) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.noteFormatBodyOnly)));
      return null;
    }
    // A front matter block can end at EOF without a newline. Start a body line
    // before applying a block command so the closing delimiter is preserved.
    if (bodyStart > 0 &&
        bodyStart == value.text.length &&
        !value.text.endsWith('\n')) {
      return TextEditingValue(
        text: '${value.text}\n',
        selection: TextSelection.collapsed(offset: value.text.length + 1),
      );
    }
    return value.copyWith(selection: selection, composing: TextRange.empty);
  }

  void _focusSource() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _mode != _NoteMode.preview) _sourceFocus.requestFocus();
  });

  void _commitFormat(TextEditingValue result) {
    _linksState = widget.links?.linksState ?? _linksState;
    _controller.value = _refreshCaptions(result);
    _focusSource();
  }

  void _heading(int level) {
    final value = _formattingValue();
    if (value != null) {
      _commitFormat(prefixMarkdownLines(value, null, heading: level));
    }
  }

  Future<void> _format(MarkdownFormat action) async {
    if (!_editable || _saving) return;
    if (action == MarkdownFormat.undo || action == MarkdownFormat.redo) {
      if (action == MarkdownFormat.undo) {
        _controller.undo();
      } else {
        _controller.redo();
      }
      return;
    }
    var value = _formattingValue();
    if (value == null) return;
    final target = action == MarkdownFormat.link ? markdownLinkAt(value) : null;
    if (target != null) {
      value = value.copyWith(
        selection: TextSelection(
          baseOffset: target.start,
          extentOffset: target.end,
        ),
      );
    }
    final sourceSnapshot = _controller.text;
    final selected = value.selection.textInside(value.text);
    final TextEditingValue result;
    switch (action) {
      case MarkdownFormat.counterWidget:
      case MarkdownFormat.waterWidget:
      case MarkdownFormat.expensesWidget:
      case MarkdownFormat.linkedWidgets:
      case MarkdownFormat.importWidget:
        final labels = context.l10n;
        if (action == MarkdownFormat.linkedWidgets) {
          final blocks = linkedWidgetsTemplate(labels, sourceSnapshot);
          result = insertMarkdownBlock(value, blocks, caret: blocks.length);
          break;
        }
        final String yaml;
        if (action == MarkdownFormat.importWidget) {
          try {
            final file = await openFile();
            if (file == null) return;
            yaml = await readWidgetTemplate(
              file,
              document: NoteWidgetSyntax.documentFor(_properties.body),
            );
          } catch (error) {
            if (mounted) {
              final message = error is FormatException
                  ? labels.noteWidgetInvalid(error.message)
                  : labels.noteWidgetFileError;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            }
            return;
          }
          if (!mounted ||
              !_editable ||
              _saving ||
              _controller.text != sourceSnapshot) {
            return;
          }
        } else {
          yaml = switch (action) {
            MarkdownFormat.counterWidget => counterTemplate(labels),
            MarkdownFormat.expensesWidget => expensesTemplate(labels),
            _ => waterTemplate(labels),
          };
        }
        final block = '```widget\n$yaml\n```';
        result = insertMarkdownBlock(value, block, caret: block.length);
      case MarkdownFormat.bold:
        result = wrapMarkdown(value, '**', '**');
      case MarkdownFormat.italic:
        result = wrapMarkdown(value, '*', '*');
      case MarkdownFormat.underline:
        result = wrapMarkdown(value, '<u>', '</u>');
      case MarkdownFormat.strike:
        result = wrapMarkdown(value, '~~', '~~');
      case MarkdownFormat.inlineCode:
        var marker = '`';
        while (selected.contains(marker)) {
          marker += '`';
        }
        final padded = selected.startsWith('`') || selected.endsWith('`');
        result = wrapMarkdown(
          value,
          '$marker${padded ? ' ' : ''}',
          '${padded ? ' ' : ''}$marker',
        );
      case MarkdownFormat.codeBlock:
        var fence = '```';
        while (selected.contains(fence)) {
          fence += '`';
        }
        result = insertMarkdownBlock(
          value,
          '$fence\n$selected\n$fence',
          caret: fence.length + 1,
          selectionLength: selected.length,
        );
      case MarkdownFormat.bulletList:
      case MarkdownFormat.numberedList:
      case MarkdownFormat.taskList:
      case MarkdownFormat.quote:
        result = prefixMarkdownLines(value, action);
      case MarkdownFormat.link:
      case MarkdownFormat.image:
        final link = await showMarkdownLinkDialog(
          context,
          image: action == MarkdownFormat.image,
          initialLabel: target?.label ?? selected,
          initialAddress: target?.address ?? '',
          links: widget.links,
          initialReferenceId: target == null
              ? null
              : savedLinkId(target.address),
          noteSuggestions: widget.noteSuggestions,
          fileSuggestions: widget.fileSuggestions,
          notePath: _path,
        );
        if (link == null || !mounted || _controller.text != sourceSnapshot) {
          return;
        }
        final destination = link.referenceId == null
            ? link.address
            : savedLinkAddress(link.referenceId!);
        final uri = p.isAbsolute(destination)
            ? Uri.file(destination)
            : Uri.parse(destination);
        final address = uri
            .toString()
            .replaceAll('(', '%28')
            .replaceAll(')', '%29');
        final label = link.label
            .replaceAll('\\', '\\\\')
            .replaceAll('[', '\\[')
            .replaceAll(']', '\\]');
        final prefix = action == MarkdownFormat.image ? '![' : '[';
        final replacement = '$prefix$label]($address)';
        result = replaceMarkdown(
          value,
          value.selection.start,
          value.selection.end,
          replacement,
          TextSelection(
            baseOffset: value.selection.start + prefix.length,
            extentOffset: value.selection.start + prefix.length + label.length,
          ),
        );
      case MarkdownFormat.table:
        final first = context.l10n.noteColumn(1);
        final second = context.l10n.noteColumn(2);
        result = insertMarkdownBlock(
          value,
          '| $first | $second |\n| --- | --- |\n|  |  |\n|  |  |',
          caret: 2,
          selectionLength: first.length,
        );
      case MarkdownFormat.undo:
      case MarkdownFormat.redo:
        return;
    }
    _commitFormat(result);
  }

  Future<void> _bookmarkLink(MarkdownLinkTarget target) async {
    final snapshot = _controller.text;
    final result = await showMarkdownLinkDialog(
      context,
      image: false,
      initialLabel: target.label,
      initialAddress: target.address,
      links: widget.links,
      saveOnly: true,
      initialReferenceId: savedLinkId(target.address),
    );
    if (result != null && mounted) {
      if (result.referenceId != null && _controller.text == snapshot) {
        final replacement =
            '[${markdownLinkLabel(result.label)}](${savedLinkAddress(result.referenceId!)})';
        _commitFormat(
          replaceMarkdown(
            _controller.value,
            target.start,
            target.end,
            replacement,
            TextSelection.collapsed(offset: target.start + replacement.length),
          ),
        );
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.noteLinkSaved)));
    }
  }

  Future<void> _openLink(String address) async {
    try {
      final id = savedLinkId(address);
      if (id != null) {
        final metadata = resolveSavedLink(_linksState, id)?.metadata;
        if (metadata == null) throw StateError(_unavailableLink);
        address = metadata.url;
      }
      final local = localMarkdownPath(address, _path);
      if (local != null) {
        if (_fullScreen && p.extension(local).toLowerCase() == '.md') {
          _toggleFullScreen();
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
        }
        if (widget.onOpenLocalLink case final open?) {
          await open(local);
        } else if (!await openResourceFile(local)) {
          throw StateError('File unavailable');
        }
      } else {
        if (!LinkMetadata.validUrl(address) ||
            !await launchUrl(
              Uri.parse(address),
              mode: LaunchMode.externalApplication,
            )) {
          throw StateError('Link unavailable');
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.noteLinkOpenError)));
      }
    }
  }

  Widget _preview(
    BuildContext context, {
    required bool roomy,
    required double headerInset,
  }) {
    final body = _properties.body;
    return _PreviewMarkdown(
      key: const ValueKey('note-preview-document'),
      controller: _previewScroll,
      blockSyntaxes: [NoteWidgetSyntax()],
      builders: {
        NoteWidgetSyntax.tag: NoteWidgetBuilder(
          !_editable
              ? null
              : (line, yaml, edit) {
                  if (!mounted ||
                      !_editable ||
                      _saving ||
                      _properties.body != body ||
                      _properties.error != null) {
                    return false;
                  }
                  final next = applyNoteWidgetEdit(
                    _controller.value,
                    _properties.body,
                    line,
                    yaml,
                    edit,
                  );
                  if (identical(next, _controller.value)) return false;
                  _controller.value = next;
                  return true;
                },
        ),
      },
      inlineSyntaxes: [MarkdownUnderlineSyntax()],
      data: renderSavedLinks(body, _linksState, _unavailableLink),
      imageDirectory: Uri.directory(p.dirname(_path)).toString(),
      padding: EdgeInsets.only(top: headerInset + 8, bottom: 8),
      contentInset: roomy ? 32 : 16,
      emptyChild: Text(
        context.l10n.emptyNote,
        style: context.typography.bodySm,
      ),
      styleSheet: _previewStyleSheet(context, roomy: roomy),
      onTapLink: (_, address, _) {
        if (address != null) _openLink(address);
      },
    );
  }

  MarkdownStyleSheet _previewStyleSheet(
    BuildContext context, {
    required bool roomy,
  }) {
    final theme = Theme.of(context);
    if (_previewTheme == theme &&
        _previewRoomy == roomy &&
        _previewStyle != null) {
      return _previewStyle!;
    }
    final body = context.typography.bodyMd.copyWith(
      color: context.colors.onSurface,
    );
    final heading = context.typography.headlineLgMobile.copyWith(
      color: context.colors.onSurface,
      fontFamilyFallback: const ['Inter'],
    );
    _previewTheme = theme;
    _previewRoomy = roomy;
    return _previewStyle = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: body,
      h1: heading.copyWith(
        fontSize: roomy ? 32 : 28,
        fontWeight: FontWeight.w700,
      ),
      h2: heading.copyWith(fontSize: 20),
      h3: heading.copyWith(fontSize: 18),
      a: body.copyWith(
        color: context.colors.primary,
        decoration: TextDecoration.underline,
      ),
      code: context.typography.codeLabel.copyWith(
        fontSize: 14,
        color: context.colors.onSurface,
        backgroundColor: context.colors.surfaceBright,
      ),
      checkbox: TextStyle(color: context.colors.primary),
      blockquote: body.copyWith(color: context.colors.onSurfaceVariant),
      blockquotePadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 8,
      ),
      blockquoteDecoration: BoxDecoration(
        color: context.colors.primary.withValues(alpha: .05),
        border: Border(
          left: BorderSide(color: context.colors.primary, width: 2),
        ),
      ),
      blockSpacing: 14,
    )..styles['u'] = const TextStyle(decoration: TextDecoration.underline);
  }
}

// Keep Markdown's parsed blocks and lazy viewport. SelectionArea avoids an
// EditableText scrollable per paragraph stealing drags from the document.
class _PreviewMarkdown extends Markdown {
  const _PreviewMarkdown({
    super.key,
    required super.data,
    super.blockSyntaxes,
    super.builders,
    super.inlineSyntaxes,
    super.imageDirectory,
    super.styleSheet,
    super.controller,
    super.onTapLink,
    required super.padding,
    required this.contentInset,
    required this.emptyChild,
  });
  final Widget emptyChild;
  final double contentInset;

  @override
  Widget build(BuildContext context, List<Widget>? children) => SelectionArea(
    child: super.build(context, [
      if (children == null || children.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: contentInset),
          child: emptyChild,
        )
      else
        for (final child in children)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: contentInset),
            child: child,
          ),
    ]),
  );
}

class _NotePane extends StatelessWidget {
  const _NotePane({
    super.key,
    required this.icon,
    required this.label,
    this.child,
    this.focused = false,
    this.trailing,
    this.overlayContent,
    this.overlayBuilder,
  }) : assert((child == null) != (overlayBuilder == null));

  final IconData icon;
  final String? label;
  final Widget? child;
  final bool focused;
  final Widget? trailing;
  final Widget? overlayContent;
  final Widget Function(double headerInset)? overlayBuilder;

  Widget _header({bool overlay = false}) {
    return Builder(
      builder: (context) {
        final content = Padding(
          padding: label == null
              ? const EdgeInsets.fromLTRB(8, 4, 6, 4)
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (label != null) ...[
                IgnorePointer(
                  child: Icon(
                    icon,
                    size: 18,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: IgnorePointer(
                    child: Text(
                      label!,
                      style: context.typography.bodySm.copyWith(
                        fontWeight: FontWeight.w600,
                        color: context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              ?trailing,
            ],
          ),
        );
        if (overlay) return content;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: label == null
                ? Colors.transparent
                : context.colors.surfaceBright,
            border: label == null
                ? null
                : Border(bottom: BorderSide(color: context.colors.borderGlass)),
          ),
          child: content,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: focused
            ? context.colors.primaryContainer
            : context.colors.borderGlass,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: overlayBuilder != null
        ? _PreviewViewport(
            header: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(overlay: true),
                if (overlayContent != null)
                  Flexible(
                    child: SingleChildScrollView(
                      primary: false,
                      physics: const ClampingScrollPhysics(),
                      child: overlayContent!,
                    ),
                  ),
              ],
            ),
            builder: overlayBuilder!,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (label != null || trailing != null) _header(),
              Expanded(child: child!),
            ],
          ),
  );
}

class _PreviewViewport extends StatefulWidget {
  const _PreviewViewport({required this.header, required this.builder});
  final Widget header;
  final Widget Function(double headerInset) builder;
  @override
  State<_PreviewViewport> createState() => _PreviewViewportState();
}

class _PreviewViewportState extends State<_PreviewViewport> {
  final _headerKey = GlobalKey();
  double _headerHeight = 0;
  bool _queued = false;

  void _measure() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted) return;
      final box = _headerKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize && box.size.height != _headerHeight) {
        setState(() => _headerHeight = box.size.height);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          Positioned.fill(child: widget.builder(_headerHeight)),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _headerHeight + 24,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('note-preview-overlay-gradient'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      context.colors.surfaceContainerLow,
                      context.colors.surfaceContainerLow.withValues(alpha: .96),
                      context.colors.surfaceContainerLow.withValues(alpha: .75),
                      context.colors.surfaceContainerLow.withValues(alpha: 0),
                    ],
                    stops: [
                      0,
                      .5,
                      math.max(.5, _headerHeight / (_headerHeight + 24)),
                      1,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                _measure();
                return false;
              },
              child: SizeChangedLayoutNotifier(
                key: _headerKey,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * .68,
                  ),
                  child: widget.header,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePicker extends StatelessWidget {
  const _ModePicker({
    required this.mode,
    required this.showSplit,
    required this.onChanged,
  });

  final _NoteMode mode;
  final bool showSplit;
  final ValueChanged<_NoteMode>? onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: context.colors.surfaceDim,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.colors.borderGlass),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final option in _NoteMode.values)
            if (option != _NoteMode.split || showSplit)
              Semantics(
                selected: option == mode,
                child: TextButton.icon(
                  onPressed: onChanged == null
                      ? null
                      : () => onChanged!(option),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 40),
                    foregroundColor: option == mode
                        ? context.colors.primary
                        : context.colors.onSurfaceVariant,
                    backgroundColor: option == mode
                        ? context.colors.primaryContainer.withValues(alpha: .12)
                        : Colors.transparent,
                    overlayColor: context.colors.primary.withValues(alpha: .14),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: option == mode
                          ? context.colors.primary.withValues(alpha: .22)
                          : Colors.transparent,
                    ),
                    textStyle: context.typography.bodySm.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  icon: Icon(option.icon, size: 17),
                  label: Text(option.label(context)),
                ),
              ),
        ],
      ),
    ),
  );
}

@Preview(name: 'Редактор Markdown', size: Size(1440, 900))
Widget markdownNoteEditorPreview() => MarkdownNoteEditor(
  title: 'План на неделю',
  path: '/Notes/Планы/План на неделю.md',
  initialContent: '''
# План на неделю

## Фокус
Закончить черновик и оставить
свободный вечер без встреч.

## Задачи
- [x] Собрать материалы
- [ ] Обновить план проекта
- [ ] Выбрать время для прогулки

> В пятницу подвести итоги.
''',
  startEditing: true,
  onRename: (path, _) async => path,
  onSave: (_, _) async {},
);
