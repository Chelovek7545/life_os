import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:path/path.dart' as p;

Future<({String label, String address})?> showMarkdownLinkDialog(
  BuildContext context, {
  required bool image,
  required String initialLabel,
}) => showDialog<({String label, String address})>(
  context: context,
  builder: (_) => _MarkdownLinkDialog(image: image, initialLabel: initialLabel),
);

class _MarkdownLinkDialog extends StatefulWidget {
  const _MarkdownLinkDialog({required this.image, required this.initialLabel});
  final bool image;
  final String initialLabel;
  @override
  State<_MarkdownLinkDialog> createState() => _MarkdownLinkDialogState();
}

class _MarkdownLinkDialogState extends State<_MarkdownLinkDialog> {
  late final _label = TextEditingController(text: widget.initialLabel);
  final _address = TextEditingController();
  bool _invalid = false;
  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    super.dispose();
  }

  void _save() {
    final address = _address.text.trim();
    if (address.isEmpty ||
        (!p.isAbsolute(address) && Uri.tryParse(address) == null)) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, (
      label: _label.text.isEmpty && !widget.image ? address : _label.text,
      address: address,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.image ? context.l10n.noteInsertImage : context.l10n.noteInsertLink,
    ),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('note-link-label'),
            controller: _label,
            decoration: InputDecoration(labelText: context.l10n.noteLinkLabel),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('note-link-address'),
            controller: _address,
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.image
                  ? context.l10n.noteImageAddress
                  : context.l10n.noteLinkAddress,
              errorText: _invalid ? context.l10n.noteInvalidAddress : null,
            ),
            onChanged: (_) => setState(() => _invalid = false),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        key: const ValueKey('note-link-confirm'),
        onPressed: _save,
        child: Text(context.l10n.save),
      ),
    ],
  );
}
