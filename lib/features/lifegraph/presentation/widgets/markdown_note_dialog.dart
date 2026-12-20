import 'package:flutter/material.dart';
import 'package:life_os/core/ui/unsaved_changes_dialog.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';

typedef MarkdownNoteInput = ({String title, String text});

Future<T?> showMarkdownNoteDialog<T extends Object>(
  BuildContext context, {
  required Future<T> Function(MarkdownNoteInput) onSave,
  Future<bool> Function(String)? titleExists,
  String initialTitle = '',
  bool converting = false,
  bool savingCopy = false,
  LinksLibraryApi? links,
  List<VaultNote> Function()? noteSuggestions,
  Future<List<CanvasAttachment>> Function()? fileSuggestions,
  Stream<NotePathChange>? pathChanges,
}) => showDialog<T>(
  context: context,
  barrierDismissible: false,
  builder: (_) => !converting && !savingCopy
      ? _CreateMarkdownEditor<T>(
          onSave: onSave,
          titleExists: titleExists,
          initialTitle: initialTitle,
          links: links,
          noteSuggestions: noteSuggestions,
          fileSuggestions: fileSuggestions,
          pathChanges: pathChanges,
        )
      : _MarkdownNoteDialog<T>(
          onSave: onSave,
          titleExists: titleExists,
          initialTitle: initialTitle,
          converting: converting,
          savingCopy: savingCopy,
        ),
);

class _CreateMarkdownEditor<T extends Object> extends StatefulWidget {
  const _CreateMarkdownEditor({
    required this.onSave,
    required this.titleExists,
    required this.initialTitle,
    required this.links,
    this.noteSuggestions,
    this.fileSuggestions,
    this.pathChanges,
  });
  final Future<T> Function(MarkdownNoteInput) onSave;
  final Future<bool> Function(String)? titleExists;
  final String initialTitle;
  final LinksLibraryApi? links;
  final List<VaultNote> Function()? noteSuggestions;
  final Future<List<CanvasAttachment>> Function()? fileSuggestions;
  final Stream<NotePathChange>? pathChanges;
  @override
  State<_CreateMarkdownEditor<T>> createState() =>
      _CreateMarkdownEditorState<T>();
}

class _CreateMarkdownEditorState<T extends Object>
    extends State<_CreateMarkdownEditor<T>> {
  T? _result;
  @override
  Widget build(BuildContext context) => MarkdownNoteEditor(
    title: widget.initialTitle,
    path: '.new-note.md',
    initialContent: '',
    startEditing: true,
    links: widget.links,
    noteSuggestions: widget.noteSuggestions,
    fileSuggestions: widget.fileSuggestions,
    pathChanges: widget.pathChanges,
    onCreate: (title, text) async {
      if (await widget.titleExists?.call(title) ?? false) {
        throw const MarkdownNoteNameConflict();
      }
      final result = await widget.onSave((title: title, text: text));
      _result = result;
      return switch (result) {
        VaultNote note => note.absolutePath,
        String path => path,
        _ => '$title.md',
      };
    },
    onClosed: () => Navigator.pop(context, _result),
    createTitleExists: widget.titleExists,
  );
}

class _MarkdownNoteDialog<T extends Object> extends StatefulWidget {
  const _MarkdownNoteDialog({
    required this.onSave,
    required this.titleExists,
    required this.initialTitle,
    required this.converting,
    required this.savingCopy,
  });
  final Future<T> Function(MarkdownNoteInput) onSave;
  final Future<bool> Function(String)? titleExists;
  final String initialTitle;
  final bool converting;
  final bool savingCopy;
  @override
  State<_MarkdownNoteDialog<T>> createState() => _MarkdownNoteDialogState<T>();
}

class _MarkdownNoteDialogState<T extends Object>
    extends State<_MarkdownNoteDialog<T>> {
  late final _title = TextEditingController(text: widget.initialTitle);
  final _text = TextEditingController();
  int _titleCheck = 0;
  bool _checkingTitle = false;
  bool _nameTaken = false;
  bool _saving = false;
  bool _confirmingClose = false;
  String? _saveError;

  bool get _dirty =>
      _title.text != widget.initialTitle || _text.text.isNotEmpty;

  Future<void> _requestClose() async {
    if (_saving || _confirmingClose) return;
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    _confirmingClose = true;
    try {
      final decision = await showUnsavedChangesDialog(
        context,
        saveEnabled: _canSave,
      );
      if (!mounted) return;
      switch (decision) {
        case UnsavedChangesDecision.save:
          await _save();
        case UnsavedChangesDecision.discard:
          Navigator.pop(context);
        case UnsavedChangesDecision.keepEditing:
        case null:
          break;
      }
    } finally {
      _confirmingClose = false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialTitle.isNotEmpty) _checkTitle(widget.initialTitle);
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _checkTitle(String value) async {
    final title = value.trim();
    final check = widget.titleExists;
    final request = ++_titleCheck;
    setState(() {
      _checkingTitle = check != null && title.isNotEmpty;
      _nameTaken = false;
      _saveError = null;
    });
    if (check == null || title.isEmpty) return;
    var taken = false;
    try {
      taken = await check(title);
    } catch (_) {
      // Saving will report any errors other than a confirmed name conflict.
    }
    if (!mounted || request != _titleCheck) return;
    setState(() {
      _checkingTitle = false;
      _nameTaken = taken;
    });
  }

  bool get _canSave =>
      !_saving &&
      !_checkingTitle &&
      !_nameTaken &&
      _title.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final result = await widget.onSave((
        title: _title.text.trim(),
        text: _text.text,
      ));
      if (mounted) Navigator.pop(context, result);
    } on MarkdownNoteNameConflict {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _nameTaken = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = context.l10n.noteSaveError(error.toString());
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<T>(
    canPop: !_saving && !_dirty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _requestClose();
    },
    child: Actions(
      actions: {
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            _requestClose();
            return null;
          },
        ),
      },
      child: Focus(
        autofocus: true,
        child: AlertDialog(
          scrollable: true,
          title: Text(
            widget.savingCopy
                ? context.l10n.saveMdCopy
                : widget.converting
                ? context.l10n.convertToMarkdown
                : context.l10n.newMarkdownNote,
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const ValueKey('markdown-note-title'),
                  controller: _title,
                  autofocus: true,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: context.l10n.fileName,
                    errorText: _nameTaken
                        ? context.l10n.noteNameConflict
                        : null,
                    errorMaxLines: 2,
                  ),
                  onChanged: _checkTitle,
                ),
                if (!widget.converting)
                  TextField(
                    key: const ValueKey('markdown-note-text'),
                    controller: _text,
                    enabled: !_saving,
                    minLines: 4,
                    maxLines: 8,
                    decoration: InputDecoration(
                      labelText: context.l10n.noteText,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                if (_saveError case final error?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : _requestClose,
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: _canSave ? _save : null,
              child: Text(
                widget.savingCopy
                    ? context.l10n.saveCopy
                    : widget.converting
                    ? context.l10n.convert
                    : context.l10n.createMarkdown,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
