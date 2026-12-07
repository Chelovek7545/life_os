import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

Future<String?> showCreateMarkdownFolderDialog(
  BuildContext context, {
  required Future<String> Function(String) onCreate,
}) => showDialog<String>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _CreateFolderDialog(onCreate: onCreate),
);

class _CreateFolderDialog extends StatefulWidget {
  const _CreateFolderDialog({required this.onCreate});
  final Future<String> Function(String) onCreate;
  @override
  State<_CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends State<_CreateFolderDialog> {
  final _name = TextEditingController();
  bool _saving = false;
  Object? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _name.text.trim().isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final path = await widget.onCreate(_name.text.trim());
      if (mounted) Navigator.pop(context, path);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(context.l10n.newNotesFolder),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('markdown-folder-name'),
          controller: _name,
          autofocus: true,
          enabled: !_saving,
          decoration: InputDecoration(
            labelText: context.l10n.folderName,
            errorText: switch (_error) {
              null => null,
              MarkdownNoteNameConflict() => context.l10n.folderNameConflict,
              ArgumentError() => context.l10n.folderInvalidName,
              final error => context.l10n.folderCreateError(error.toString()),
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
          onPressed: _saving || _name.text.trim().isEmpty ? null : _save,
          child: Text(context.l10n.create),
        ),
      ],
    ),
  );
}

Future<String?> showMarkdownFolderPicker(
  BuildContext context, {
  required String root,
  required Iterable<String> directories,
  required String current,
}) {
  final paths = [root, ...(directories.toList()..sort())];
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.moveNoteToFolder),
      content: SizedBox(
        width: 420,
        height: 340,
        child: ListView.builder(
          itemCount: paths.length,
          itemBuilder: (context, index) {
            final path = paths[index];
            return ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(
                index == 0
                    ? context.l10n.notesRootFolder
                    : p.relative(path, from: root),
              ),
              enabled: !p.equals(path, current),
              onTap: () => Navigator.pop(context, path),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
      ],
    ),
  );
}
