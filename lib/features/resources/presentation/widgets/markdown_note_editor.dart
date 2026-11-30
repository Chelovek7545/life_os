import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/unsaved_changes_dialog.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:path/path.dart' as p;

import 'markdown_note_rename_dialog.dart';
import 'markdown_source_field.dart';

class MarkdownNoteEditor extends StatefulWidget {
  const MarkdownNoteEditor({
    super.key,
    required this.title,
    required this.path,
    required this.initialContent,
    required this.startEditing,
    this.onRename,
    this.onSave,
  });

  final String title;
  final String path;
  final String initialContent;
  final bool startEditing;
  final Future<String> Function(String path, String title)? onRename;
  final Future<void> Function(String path, String text)? onSave;

  @override
  State<MarkdownNoteEditor> createState() => _MarkdownNoteEditorState();
}

enum _NoteMode {
  edit(Icons.code),
  preview(Icons.visibility_outlined),
  split(Icons.vertical_split_outlined);

  const _NoteMode(this.icon);
  final IconData icon;

  String label(BuildContext context) => switch (this) {
    edit => context.l10n.noteEditMode,
    preview => context.l10n.preview,
    split => context.l10n.noteSplitMode,
  };
}

class _MarkdownNoteEditorState extends State<MarkdownNoteEditor> {
  late final _controller = MarkdownSourceController(
    text: widget.initialContent,
  );
  final _sourceFocus = FocusNode();
  late String _path = widget.path;
  late String _title = widget.title;
  late var _mode = widget.startEditing && widget.onSave != null
      ? _NoteMode.split
      : _NoteMode.preview;
  bool _saving = false;
  bool _renaming = false;
  bool _confirmingClose = false;
  String? _error;

  bool get _dirty =>
      widget.onSave != null && _controller.text != widget.initialContent;

  Future<void> _requestClose() async {
    if (_saving || _renaming || _confirmingClose) return;
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    _confirmingClose = true;
    try {
      final decision = await showUnsavedChangesDialog(context);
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
  void dispose() {
    _controller.dispose();
    _sourceFocus.dispose();
    super.dispose();
  }

  Future<void> _rename() async {
    final rename = widget.onRename;
    if (_saving || _renaming || rename == null) return;
    _renaming = true;
    try {
      final path = await showMarkdownNoteRenameDialog(
        context,
        title: _title,
        onRename: (title) => rename(_path, title),
      );
      if (!mounted || path == null) return;
      setState(() {
        _path = path;
        _title = p.basenameWithoutExtension(path);
      });
    } finally {
      _renaming = false;
    }
  }

  Future<void> _save() async {
    final save = widget.onSave;
    if (_saving || save == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await save(_path, _controller.text);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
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
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 16,
          ),
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 12,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppColors.borderGlass),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(1232.0, constraints.maxWidth);
              final height = math.min(726.0, constraints.maxHeight);
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final roomy = width >= 1000 * textScale;
              final canSplit = width >= 840 * textScale;
              final minHeight = 420.0 * math.max(1.0, textScale);
              return SingleChildScrollView(
                physics: height < minHeight
                    ? null
                    : const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: width,
                  height: math.max(height, minHeight),
                  child: _layout(context, roomy: roomy, canSplit: canSplit),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _layout(
    BuildContext context, {
    required bool roomy,
    required bool canSplit,
  }) {
    final canEdit = widget.onSave != null;
    final mode = switch (_mode) {
      _NoteMode.split when !canSplit => _NoteMode.edit,
      _ => _mode,
    };
    final padding = roomy ? 24.0 : 12.0;
    final dirty = _dirty;
    final details = _error;
    final error = details == null ? null : context.l10n.noteSaveError(details);
    final modes = _ModePicker(
      mode: mode,
      showSplit: canSplit,
      onChanged: _saving
          ? null
          : (value) {
              if (value == _NoteMode.preview) _sourceFocus.unfocus();
              setState(() => _mode = value);
            },
    );
    final close = IconButton(
      tooltip: context.l10n.close,
      onPressed: _saving ? null : _requestClose,
      style: IconButton.styleFrom(
        foregroundColor: AppColors.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: AppColors.borderGlass),
        ),
      ),
      icon: const Icon(Icons.close, size: 19),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(padding, roomy ? 24 : 12, padding, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _titleBar(roomy: roomy)),
              if (roomy && canEdit) ...[const SizedBox(width: 16), modes],
              const SizedBox(width: 8),
              close,
            ],
          ),
          if (!roomy && canEdit) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: modes),
          ],
          if (!canEdit) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.noteOriginalUnavailable,
              style: AppTypography.bodySm,
            ),
          ],
          SizedBox(height: roomy ? 24 : 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mode != _NoteMode.preview)
                  Expanded(
                    flex: 11,
                    child: ListenableBuilder(
                      listenable: _sourceFocus,
                      builder: (_, child) => _NotePane(
                        icon: Icons.code,
                        label: roomy || mode == _NoteMode.split
                            ? 'Markdown'
                            : null,
                        focused: _sourceFocus.hasFocus,
                        child: child!,
                      ),
                      child: MarkdownSourceField(
                        controller: _controller,
                        focus: _sourceFocus,
                        enabled: !_saving,
                        onChanged: (_) => setState(() => _error = null),
                      ),
                    ),
                  ),
                if (mode == _NoteMode.split) const SizedBox(width: 16),
                if (mode != _NoteMode.edit)
                  Expanded(
                    flex: 10,
                    child: _NotePane(
                      icon: Icons.visibility_outlined,
                      label: mode == _NoteMode.split
                          ? context.l10n.preview
                          : null,
                      child: _preview(context, roomy: roomy),
                    ),
                  ),
              ],
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          if (canEdit)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Expanded(
                    child: dirty
                        ? Row(
                            children: [
                              const Icon(
                                Icons.circle,
                                size: 7,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  context.l10n.noteUnsavedChanges,
                                  style: AppTypography.bodySm,
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving || !dirty ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.surfaceDim,
                      disabledBackgroundColor: AppColors.surfaceBright,
                      disabledForegroundColor: AppColors.onSurfaceVariant
                          .withValues(alpha: .52),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(0, 44),
                      shape: const StadiumBorder(),
                      textStyle: AppTypography.bodySm.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _saving
                          ? context.l10n.savingInProgress
                          : context.l10n.save,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _titleBar({required bool roomy}) {
    final parent = p.basename(p.dirname(_path));
    final location = parent.isEmpty
        ? p.basename(_path)
        : '$parent / ${p.basename(_path)}';
    return Row(
      children: [
        if (roomy) ...[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: .14),
              ),
            ),
            child: const Icon(
              Icons.description_outlined,
              size: 24,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineLgMobile.copyWith(
                        color: AppColors.onSurface,
                        fontFamilyFallback: const ['Inter'],
                        fontSize: roomy ? 24 : 20,
                        letterSpacing: -.48,
                      ),
                    ),
                  ),
                  if (widget.onRename != null)
                    IconButton(
                      tooltip: context.l10n.renameNote,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      color: AppColors.onSurfaceVariant,
                      onPressed: _saving ? null : _rename,
                    ),
                ],
              ),
              Text(
                location,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.codeLabel.copyWith(
                  color: AppColors.onSurfaceVariant.withValues(alpha: .78),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _preview(BuildContext context, {required bool roomy}) {
    if (_controller.text.trim().isEmpty) {
      return Center(
        child: Text(context.l10n.emptyNote, style: AppTypography.bodySm),
      );
    }
    final body = AppTypography.bodyMd.copyWith(color: AppColors.onSurface);
    final heading = AppTypography.headlineLgMobile.copyWith(
      color: AppColors.onSurface,
      fontFamilyFallback: const ['Inter'],
    );
    return Markdown(
      data: _controller.text,
      selectable: true,
      imageDirectory: Uri.directory(p.dirname(_path)).toString(),
      padding: EdgeInsets.all(roomy ? 32 : 16),
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: body,
        h1: heading.copyWith(
          fontSize: roomy ? 32 : 28,
          fontWeight: FontWeight.w700,
        ),
        h2: heading.copyWith(fontSize: 20),
        h3: heading.copyWith(fontSize: 18),
        a: body.copyWith(
          color: AppColors.primary,
          decoration: TextDecoration.underline,
        ),
        code: AppTypography.codeLabel.copyWith(
          fontSize: 14,
          color: AppColors.onSurface,
          backgroundColor: AppColors.surfaceBright,
        ),
        checkbox: const TextStyle(color: AppColors.primary),
        blockquote: body.copyWith(color: AppColors.onSurfaceVariant),
        blockquotePadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        blockquoteDecoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: .05),
          border: const Border(
            left: BorderSide(color: AppColors.primary, width: 2),
          ),
        ),
        blockSpacing: 14,
      ),
    );
  }
}

class _NotePane extends StatelessWidget {
  const _NotePane({
    required this.icon,
    required this.label,
    required this.child,
    this.focused = false,
  });

  final IconData icon;
  final String? label;
  final Widget child;
  final bool focused;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: focused ? AppColors.primaryContainer : AppColors.borderGlass,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label case final label?)
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surfaceBright,
              border: Border(bottom: BorderSide(color: AppColors.borderGlass)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: AppTypography.bodySm.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(child: child),
      ],
    ),
  );
}

class _ModePicker extends StatelessWidget {
  const _ModePicker({
    required this.mode,
    required this.showSplit,
    required this.onChanged,
  });

  final _NoteMode mode;
  final bool showSplit;
  final ValueChanged<_NoteMode>? onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: AppColors.surfaceDim,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.borderGlass),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final option in _NoteMode.values)
            if (option != _NoteMode.split || showSplit)
              Semantics(
                selected: option == mode,
                child: TextButton.icon(
                  onPressed: onChanged == null
                      ? null
                      : () => onChanged!(option),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 40),
                    foregroundColor: option == mode
                        ? AppColors.primary
                        : AppColors.onSurfaceVariant,
                    backgroundColor: option == mode
                        ? AppColors.primaryContainer.withValues(alpha: .12)
                        : Colors.transparent,
                    overlayColor: AppColors.primary.withValues(alpha: .14),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: option == mode
                          ? AppColors.primary.withValues(alpha: .22)
                          : Colors.transparent,
                    ),
                    textStyle: AppTypography.bodySm.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  icon: Icon(option.icon, size: 17),
                  label: Text(option.label(context)),
                ),
              ),
        ],
      ),
    ),
  );
}

@Preview(name: 'Редактор Markdown', size: Size(1440, 900))
Widget markdownNoteEditorPreview() => MarkdownNoteEditor(
  title: 'План на неделю',
  path: '/Notes/Планы/План на неделю.md',
  initialContent: '''
# План на неделю

## Фокус
Закончить черновик и оставить
свободный вечер без встреч.

## Задачи
- [x] Собрать материалы
- [ ] Обновить план проекта
- [ ] Выбрать время для прогулки

> В пятницу подвести итоги.
''',
  startEditing: true,
  onRename: (path, _) async => path,
  onSave: (_, _) async {},
);
