import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';

export 'package:notes_api/notes_api.dart'
    show localMarkdownAddress, localMarkdownPath;

typedef LocalNoteLink = ({String label, String path});

Future<LocalNoteLink?> showMarkdownLocalLinkPicker(
  BuildContext context, {
  required bool notes,
  required List<VaultNote> Function()? noteSuggestions,
  required Future<List<CanvasAttachment>> Function()? fileSuggestions,
}) => showDialog<LocalNoteLink>(
  context: context,
  builder: (_) => ScrollConfiguration(
    behavior: const AppScrollBehavior(
      fadeStart: false,
      fadeEnd: false,
      stretchOverscroll: false,
    ),
    child: _LocalLinkPicker(
      notes: notes,
      noteSuggestions: noteSuggestions,
      fileSuggestions: fileSuggestions,
    ),
  ),
);

class _LocalLinkPicker extends StatefulWidget {
  const _LocalLinkPicker({
    required this.notes,
    required this.noteSuggestions,
    required this.fileSuggestions,
  });
  final bool notes;
  final List<VaultNote> Function()? noteSuggestions;
  final Future<List<CanvasAttachment>> Function()? fileSuggestions;
  @override
  State<_LocalLinkPicker> createState() => _LocalLinkPickerState();
}

class _LocalLinkPickerState extends State<_LocalLinkPicker> {
  final _search = TextEditingController();
  late Future<List<LocalNoteLink>> _items = _load();
  Future<List<LocalNoteLink>> _load() async {
    final items = widget.notes
        ? [
            for (final note in widget.noteSuggestions?.call() ?? <VaultNote>[])
              (label: note.title, path: note.absolutePath),
          ]
        : [
            for (final file
                in await widget.fileSuggestions?.call() ?? <CanvasAttachment>[])
              (label: file.name, path: file.path),
          ];
    return {
        for (final item in items) p.normalize(item.path): item,
      }.values.toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final file = await openFile();
    if (file != null && mounted) {
      Navigator.pop(context, (label: file.name, path: file.path));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: context.colors.borderGlass),
    ),
    title: Text(
      widget.notes
          ? context.l10n.noteChooseNoteLink
          : context.l10n.noteChooseFileLink,
    ),
    content: SizedBox(
      width: 440,
      height: (MediaQuery.sizeOf(context).height * .45).clamp(120, 330),
      child: Column(
        children: [
          TextField(
            key: const ValueKey('note-local-link-search'),
            controller: _search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: widget.notes
                  ? context.l10n.searchNotes
                  : context.l10n.searchFiles,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<LocalNoteLink>>(
              future: _items,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _items = _load();
                      }),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.l10n.retry),
                    ),
                  );
                }
                final query = _search.text.trim().toLowerCase();
                final items = (snapshot.data ?? [])
                    .where(
                      (item) => '${item.label} ${item.path}'
                          .toLowerCase()
                          .contains(query),
                    )
                    .toList();
                if (items.isEmpty) {
                  return Center(child: Text(context.l10n.noteLocalLinksEmpty));
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return ListTile(
                      key: ValueKey(('note-local-link', item.path)),
                      leading: Icon(
                        widget.notes
                            ? Icons.description_outlined
                            : Icons.insert_drive_file_outlined,
                      ),
                      title: Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      if (!widget.notes)
        TextButton.icon(
          onPressed: _pickFile,
          icon: const Icon(Icons.folder_open),
          label: Text(context.l10n.notePickDeviceFile),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
    ],
  );
}
