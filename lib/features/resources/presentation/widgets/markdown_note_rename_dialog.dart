import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';

Future<String?> showMarkdownNoteRenameDialog(
  BuildContext context, {
  required String title,
  required Future<String> Function(String) onRename,
}) => showDialog<String>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _MarkdownNoteRenameDialog(title: title, onRename: onRename),
);

class _MarkdownNoteRenameDialog extends StatefulWidget {
  const _MarkdownNoteRenameDialog({
    required this.title,
    required this.onRename,
  });

  final String title;
  final Future<String> Function(String) onRename;

  @override
  State<_MarkdownNoteRenameDialog> createState() =>
      _MarkdownNoteRenameDialogState();
}

class _MarkdownNoteRenameDialogState extends State<_MarkdownNoteRenameDialog> {
  late final _name = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.title,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.title.length,
      ),
    ),
  );
  bool _saving = false;
  Object? _error;

  bool get _canSave {
    final title = _name.text.trim();
    return !_saving && title.isNotEmpty && title != widget.title;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final path = await widget.onRename(_name.text.trim());
      if (mounted) Navigator.pop(context, path);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(context.l10n.renameNote),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('markdown-rename-title'),
          controller: _name,
          autofocus: true,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: context.l10n.fileName,
            errorText: switch (_error) {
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
            errorMaxLines: 4,
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: Text(context.l10n.rename),
        ),
      ],
    ),
  );
}
