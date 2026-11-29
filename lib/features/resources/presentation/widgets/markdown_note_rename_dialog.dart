import 'package:flutter/material.dart';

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
  String? _error;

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
        _error = error is ArgumentError
            ? '${error.message}'
            : 'Не удалось переименовать заметку. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Переименовать заметку'),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('markdown-rename-title'),
          controller: _name,
          autofocus: true,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: 'Название файла',
            errorText: _error,
            errorMaxLines: 4,
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: const Text('Переименовать'),
        ),
      ],
    ),
  );
}
