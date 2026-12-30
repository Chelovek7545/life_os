import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

Future<void> showCanvasFilterGroupDialog(
  BuildContext context, {
  String? initialName,
  required Future<void> Function(String) onSave,
}) => showDialog<void>(
  context: context,
  builder: (_) => _FilterGroupDialog(initialName: initialName, onSave: onSave),
);

class _FilterGroupDialog extends StatefulWidget {
  const _FilterGroupDialog({required this.initialName, required this.onSave});
  final String? initialName;
  final Future<void> Function(String) onSave;

  @override
  State<_FilterGroupDialog> createState() => _FilterGroupDialogState();
}

class _FilterGroupDialogState extends State<_FilterGroupDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  bool _saving = false;
  String? _error;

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
      await widget.onSave(_name.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Dialog(
      backgroundColor: context.colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.colors.borderGlass),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.filter_alt_outlined,
                    color: context.colors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.initialName == null
                          ? context.l10n.createCanvasFilterGroup
                          : context.l10n.rename,
                      style: context.typography.headlineLgMobile.copyWith(
                        color: context.colors.onSurface,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.canvasFilterGroupHelp,
                style: context.typography.bodySm,
              ),
              const SizedBox(height: 20),
              TextField(
                key: const ValueKey('canvas-filter-group-name'),
                controller: _name,
                autofocus: true,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: context.l10n.canvasFilterGroupName,
                  filled: true,
                  fillColor: context.colors.inputGlass,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: context.colors.inputBorderGlass,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: context.colors.primaryContainer,
                    ),
                  ),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 24),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(context.l10n.cancel),
                  ),
                  FilledButton(
                    key: const ValueKey('canvas-filter-group-save'),
                    onPressed: _saving || _name.text.trim().isEmpty
                        ? null
                        : _save,
                    child: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            widget.initialName == null
                                ? context.l10n.create
                                : context.l10n.save,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
