import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:notes_api/notes_api.dart';

Future<LinkNote?> showLinkEditor(
  BuildContext context, {
  LinkNote? original,
  required Future<LinkNote> Function(LinkMetadata) onSave,
}) => showDialog<LinkNote>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _LinkEditor(original: original, onSave: onSave),
);

class _LinkEditor extends StatefulWidget {
  const _LinkEditor({this.original, required this.onSave});
  final LinkNote? original;
  final Future<LinkNote> Function(LinkMetadata) onSave;
  @override
  State<_LinkEditor> createState() => _LinkEditorState();
}

class _LinkEditorState extends State<_LinkEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.original?.metadata?.title,
  );
  late final _url = TextEditingController(text: widget.original?.metadata?.url);
  late final _description = TextEditingController(
    text: widget.original?.metadata?.description,
  );
  late final _image = TextEditingController(
    text: widget.original?.metadata?.previewImage,
  );
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    for (final c in [_title, _url, _description, _image]) {
      c.dispose();
    }
    super.dispose();
  }

  String _address(String value) =>
      value.trim().isEmpty || Uri.tryParse(value.trim())?.hasScheme == true
      ? value.trim()
      : 'https://${value.trim()}';
  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final initial =
          widget.original?.metadata ?? const LinkMetadata(title: '', url: '');
      final result = await widget.onSave(
        initial.copyWith(
          title: _title.text.trim(),
          url: _address(_url.text),
          description: _description.text.trim(),
          previewImage: _address(_image.text),
        ),
      );
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.l10n.linkSaveError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.original == null ? context.l10n.newLink : context.l10n.linkEdit,
      ),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              TextFormField(
                key: const ValueKey('link-title-input'),
                controller: _title,
                autofocus: true,
                enabled: !_saving,
                decoration: InputDecoration(labelText: context.l10n.linkTitle),
                validator: (v) => v == null || v.trim().isEmpty
                    ? context.l10n.linkValidation
                    : null,
              ),
              TextFormField(
                key: const ValueKey('link-url-input'),
                controller: _url,
                enabled: !_saving,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: context.l10n.linkUrl),
                validator: (v) => !LinkMetadata.validUrl(_address(v ?? ''))
                    ? context.l10n.linkValidation
                    : null,
              ),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: context.l10n.linkDescription,
                ),
              ),
              TextFormField(
                controller: _image,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: context.l10n.linkPreviewUrl,
                ),
                validator: (v) =>
                    v != null &&
                        v.trim().isNotEmpty &&
                        !LinkMetadata.validUrl(_address(v))
                    ? context.l10n.linkValidation
                    : null,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.save),
        ),
      ],
    ),
  );
}
