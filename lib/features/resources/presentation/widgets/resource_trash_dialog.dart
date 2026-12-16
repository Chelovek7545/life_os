import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

class ResourceTrashDialog extends StatefulWidget {
  const ResourceTrashDialog({super.key, required this.api});

  final CanvasAttachmentTrashApi api;

  @override
  State<ResourceTrashDialog> createState() => _ResourceTrashDialogState();
}

class _ResourceTrashDialogState extends State<ResourceTrashDialog> {
  late Future<List<TrashedCanvasAttachment>> _items = widget.api
      .listTrashedAttachments();
  bool _working = false;
  String? _error;

  Future<void> _act(TrashedCanvasAttachment item, {required bool purge}) async {
    final l10n = context.l10n;
    await _run(
      () => purge
          ? widget.api.purgeTrashedAttachment(item.id)
          : widget.api.restoreTrashedAttachment(item.id),
      confirm: purge
          ? () => _confirmPurge(
              l10n.resourceTrashPurge,
              item.linked
                  ? l10n.resourceTrashPurgeLinkPrompt(item.name)
                  : l10n.resourceTrashPurgePrompt(item.name),
              const ValueKey('resource-trash-purge-confirm'),
            )
          : null,
    );
  }

  Future<void> _emptyTrash(List<TrashedCanvasAttachment> items) => _run(
    () =>
        widget.api.purgeTrashedAttachments([for (final item in items) item.id]),
    confirm: () => _confirmPurge(
      context.l10n.resourceTrashClear,
      context.l10n.resourceTrashClearPrompt,
      const ValueKey('resource-trash-clear-confirm'),
    ),
  );

  Future<bool> _confirmPurge(
    String title,
    String prompt,
    Key confirmKey,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(prompt),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.delete),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _run(
    Future<void> Function() action, {
    Future<bool> Function()? confirm,
  }) async {
    setState(() {
      _working = true;
      _error = null;
    });
    var started = false;
    try {
      if (confirm != null && !await confirm()) return;
      if (!mounted) return;
      started = true;
      await action();
    } on MarkdownNoteNameConflict {
      if (mounted) setState(() => _error = context.l10n.resourceTrashConflict);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = context.l10n.resourceTrashError(error.toString()),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          if (started) _items = widget.api.listTrashedAttachments();
        });
      }
    }
  }

  String _location(TrashedCanvasAttachment item) {
    final path = item.originalRelativePath;
    if (path == null) return context.l10n.resourceTrashUnknownFolder;
    final directory = p.dirname(path);
    return directory == '.' ? context.l10n.canvasFiles : directory;
  }

  Widget _body(AsyncSnapshot<List<TrashedCanvasAttachment>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.resourceTrashError(snapshot.error.toString())),
            TextButton(
              onPressed: () =>
                  setState(() => _items = widget.api.listTrashedAttachments()),
              child: Text(context.l10n.retry),
            ),
          ],
        ),
      );
    }
    final items = snapshot.data ?? const [];
    if (items.isEmpty) {
      return Center(child: Text(context.l10n.resourceTrashEmpty));
    }
    return ListView.builder(
      primary: false,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return ListTile(
          key: ValueKey(item.id),
          contentPadding: EdgeInsets.zero,
          title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(_location(item)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: context.l10n.resourceTrashRestore,
                onPressed: _working ? null : () => _act(item, purge: false),
                icon: const Icon(Icons.restore_rounded),
              ),
              IconButton(
                tooltip: context.l10n.resourceTrashPurge,
                onPressed: _working ? null : () => _act(item, purge: true),
                icon: const Icon(Icons.delete_forever_outlined),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<TrashedCanvasAttachment>>(
        future: _items,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const [];
          final canClear =
              !_working &&
              snapshot.connectionState == ConnectionState.done &&
              items.isNotEmpty;
          return AlertDialog(
            title: Text(context.l10n.resourceTrash),
            content: SizedBox(
              width: 580,
              height: 360,
              child: Column(
                children: [
                  if (_error case final message?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        message,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  Expanded(child: _body(snapshot)),
                ],
              ),
            ),
            actions: [
              TextButton(
                key: const ValueKey('resource-trash-clear'),
                onPressed: canClear ? () => _emptyTrash(items) : null,
                child: Text(context.l10n.resourceTrashClear),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.close),
              ),
            ],
          );
        },
      );
}
