import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';
import 'package:life_os/l10n/l10n.dart';

import 'canvas_visuals.dart';

class CanvasChildDraftCard extends StatefulWidget {
  const CanvasChildDraftCard({
    super.key,
    required this.kind,
    required this.onSubmit,
    required this.onCancel,
    this.onEnsureVisible,
    this.initialTitle = '',
    this.onTitleChanged,
  });
  final String kind;
  final Future<void> Function(String title) onSubmit;
  final VoidCallback onCancel;
  final VoidCallback? onEnsureVisible;
  final String initialTitle;
  final ValueChanged<String>? onTitleChanged;

  @override
  State<CanvasChildDraftCard> createState() => _CanvasChildDraftCardState();
}

class _CanvasChildDraftCardState extends State<CanvasChildDraftCard> {
  late final _title = TextEditingController(text: widget.initialTitle);
  final _focus = FocusNode();
  bool _saving = false;
  String? _error;
  double? _keyboard;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard == keyboard) return;
    _keyboard = keyboard;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onEnsureVisible?.call();
      if (!_saving) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = context.l10n.graphNameRequired);
      _focus.requestFocus();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(title);
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.l10n.graphCreateNodeError);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focus.requestFocus();
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = canvasKindColor(widget.kind, context.colors);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!_saving) widget.onCancel();
        },
      },
      child: Material(
        key: const ValueKey('canvas-child-draft'),
        color: context.colors.surfaceContainer,
        elevation: 8,
        shadowColor: accent.withValues(alpha: .2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: accent, width: 1.4),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(canvasKindIcon(widget.kind), size: 13, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.kind == 'subTask'
                          ? context.l10n.graphSubtask
                          : canvasKindLabel(context, widget.kind),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.bodySm.copyWith(
                        color: accent,
                        fontSize: 10,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _button(Icons.close, context.l10n.cancel, widget.onCancel),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: TextField(
                  key: const ValueKey('canvas-child-title'),
                  controller: _title,
                  focusNode: _focus,
                  autofocus: true,
                  enabled: !_saving,
                  textInputAction: TextInputAction.done,
                  style: context.typography.bodySm.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                  decoration: InputDecoration(
                    hintText: context.l10n.name,
                    hintStyle: context.typography.bodySm.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  ),
                  onChanged: (title) {
                    widget.onTitleChanged?.call(title);
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _error == null
                        ? const SizedBox.shrink()
                        : Tooltip(
                            message: _error!,
                            child: Text(
                              _error!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.typography.bodySm.copyWith(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 10,
                                height: 1.15,
                              ),
                            ),
                          ),
                  ),
                  if (_saving)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    _button(Icons.check, context.l10n.create, _submit),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(IconData icon, String tooltip, VoidCallback action) =>
      IconButton(
        tooltip: tooltip,
        onPressed: _saving ? null : action,
        constraints: const BoxConstraints.tightFor(width: 24, height: 24),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          foregroundColor: context.colors.onSurfaceVariant,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(icon, size: 16),
      );
}

@Preview(name: 'Новая дочерняя нода', size: Size(230, 150))
Widget canvasChildDraftPreview() =>
    CanvasChildDraftCard(kind: 'task', onSubmit: (_) async {}, onCancel: () {});
