import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/core/utils/save_export_file.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:markdown/markdown.dart' as md;

import 'note_widget.dart';
import 'widget_chart.dart';
import 'widget_record_editor.dart';

class _WidgetBlocks {
  final yaml = <int, String>{};
  late final document = NoteWidgetDocument(yaml);
}

class _WidgetElement extends md.Element {
  _WidgetElement(this.line, this.blocks) : super(NoteWidgetSyntax.tag, []);
  final int line;
  final _WidgetBlocks blocks;
}

/// Let Markdown consume ordinary fenced code, lists and quotes first. Only
/// complete, top-level widget fences are interactive.
class NoteWidgetSyntax extends md.BlockSyntax {
  // Markdown finishes parsing all blocks before building the first card.
  // Reusing the syntax for a new parse must never reuse the previous note.
  final _snapshots = Expando<_WidgetBlocks>();

  static NoteWidgetDocument documentFor(String body) {
    final nodes = md.Document(
      blockSyntaxes: [NoteWidgetSyntax()],
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parseLines(const LineSplitter().convert(body));
    return nodes.whereType<_WidgetElement>().firstOrNull?.blocks.document ??
        NoteWidgetDocument({});
  }

  static const tag = 'life-widget';
  static final _opening = RegExp(r'^```widget[ \t]*$');
  static final _closing = RegExp(r'^ {0,3}`{3,}[ \t]*$');

  @override
  RegExp get pattern => _opening;

  @override
  bool canParse(md.BlockParser parser) =>
      parser.parentSyntax == null && super.canParse(parser);

  @override
  md.Node parse(md.BlockParser parser) {
    final line = parser.lines.indexOf(parser.current);
    final lines = <String>[];
    parser.advance();
    while (!parser.isDone && !_closing.hasMatch(parser.current.content)) {
      lines.add(parser.current.content);
      parser.advance();
    }
    final yaml = lines.join('\n');
    if (parser.isDone) {
      return md.Element('pre', [md.Element.text('code', '```widget\n$yaml')]);
    }
    parser.advance();
    final blocks = _snapshots[parser] ??= _WidgetBlocks();
    blocks.yaml[line] = yaml;
    return _WidgetElement(line, blocks);
  }
}

/// Resolve against the live source. Saved link captions before a widget may
/// differ in length between source and preview. Preserve CRLF and front matter.
TextEditingValue applyNoteWidgetEdit(
  TextEditingValue value,
  String body,
  int line,
  String yaml,
  WidgetEdit edit,
) {
  final breaks = RegExp(r'\r\n?|\n');
  final starts = [0, for (final m in breaks.allMatches(body)) m.end];
  final lines = yaml.split('\n');
  final end = line + 1 + lines.length;
  if (line < 0 || end >= starts.length) return value;
  final block = body
      .substring(starts[line], starts[end])
      .replaceAll(breaks, '\n');
  if (!NoteWidgetSyntax._opening.hasMatch(block.split('\n').first) ||
      !block.endsWith('\n$yaml\n') ||
      !NoteWidgetSyntax._closing.hasMatch(
        body
            .substring(
              starts[end],
              end + 1 < starts.length ? starts[end + 1] : body.length,
            )
            .trimRight(),
      )) {
    return value;
  }
  // Both boundaries can cross CRLFs when replacing a YAML sequence.
  int sourceOffset(int offset) {
    final prefix = yaml.substring(0, offset);
    final row = '\n'.allMatches(prefix).length;
    final column = prefix.length - prefix.lastIndexOf('\n') - 1;
    return value.text.length - body.length + starts[line + 1 + row] + column;
  }

  if (!yaml.startsWith(edit.before, edit.offset)) return value;
  return value.replaced(
    TextRange(
      start: sourceOffset(edit.offset),
      end: sourceOffset(edit.offset + edit.before.length),
    ),
    edit.after,
  );
}

class NoteWidgetBuilder extends MarkdownElementBuilder {
  NoteWidgetBuilder(this.onEdit);
  final bool Function(int line, String yaml, WidgetEdit edit)? onEdit;

  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    if (element is! _WidgetElement) return const SizedBox.shrink();
    final line = element.line;
    final document = element.blocks.document;
    try {
      return _WidgetCard(
        model: document.model(line),
        document: document,
        line: line,
        onEdit: onEdit,
      );
    } on FormatException catch (error) {
      return Text(
        context.l10n.noteWidgetInvalid(error.message),
        style: context.typography.bodySm.copyWith(
          color: context.colors.tertiary,
        ),
      );
    }
  }
}

enum _ShareAction { save, copy }

class _WidgetCard extends StatelessWidget {
  const _WidgetCard({
    required this.model,
    required this.line,
    required this.document,
    required this.onEdit,
  });
  final NoteWidget model;
  final int line;
  final NoteWidgetDocument document;
  String get yaml => document.blocks[line]!;
  final bool Function(int line, String yaml, WidgetEdit edit)? onEdit;

  // A valid formula can become invalid after a change (e.g. a zero divisor).
  // Keep the last working state and the editor's undo history in that case.
  String? _commit(BuildContext context, WidgetEdit edit) {
    final labels = context.l10n;
    final target = edit.line ?? line;
    final source = document.blocks[target]!;
    if (source.length - edit.before.length + edit.after.length >
        NoteWidget.maxLength) {
      return labels.noteWidgetTooLarge;
    }
    try {
      document.validateEdit(target, edit);
    } on FormatException catch (error) {
      return labels.noteWidgetInvalid(error.message);
    }
    return onEdit?.call(target, source, edit) == true
        ? null
        : labels.noteWidgetStale;
  }

  void _apply(BuildContext context, WidgetEdit edit) {
    final error = _commit(context, edit);
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _share(BuildContext context, _ShareAction action) async {
    final labels = context.l10n;
    String message;
    try {
      if (action == _ShareAction.copy) {
        await Clipboard.setData(ClipboardData(text: yaml));
        message = labels.noteWidgetCopied;
      } else {
        final path = await saveExportFile(
          title: model.title,
          fallback: 'Widget',
          extension: 'widget',
          label: 'Life OS Widget',
          mime: 'application/octet-stream',
          bytes: utf8.encode(yaml),
          languageCode: labels.localeName,
        );
        if (path == null) return;
        message = labels.noteWidgetExported;
      }
    } catch (_) {
      message = labels.noteWidgetShareError;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Color _accent(BuildContext context) => switch (model.color) {
    'purple' => context.colors.secondary,
    'pink' => context.colors.tertiary,
    'blue' => context.colors.readableAccent(const Color(0xff91caff)),
    'green' => context.colors.readableAccent(const Color(0xff94d9ac)),
    _ => context.colors.primary,
  };

  @override
  Widget build(BuildContext context) => Builder(
    builder: (context) => Material(
      color: context.colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.colors.borderGlass),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    model.title,
                    style: context.typography.bodyMd.copyWith(
                      color: _accent(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PopupMenuTheme(
                  data: AppMenuStyles.popupFor(context.colors),
                  child: PopupMenuButton<_ShareAction>(
                    tooltip: context.l10n.moreActions,
                    icon: Icon(
                      Icons.more_horiz,
                      color: context.colors.onSurfaceVariant,
                    ),
                    onSelected: (action) => _share(context, action),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _ShareAction.save,
                        child: Text(
                          document.links(line).isEmpty
                              ? context.l10n.noteWidgetExport
                              : context.l10n.noteWidgetExportLinks,
                        ),
                      ),
                      PopupMenuItem(
                        value: _ShareAction.copy,
                        child: Text(
                          document.links(line).isEmpty
                              ? context.l10n.noteWidgetCopy
                              : context.l10n.noteWidgetCopyLinks,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (document.sharedName(line) != null ||
                document.links(line).isNotEmpty)
              Row(
                children: [
                  Icon(
                    Icons.link,
                    size: 16,
                    color: context.colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      document.sharedName(line) != null
                          ? '${context.l10n.noteWidgetSource} · ${document.sharedName(line)}'
                          : '${context.l10n.noteWidgetUses} · ${document.links(line).join(', ')}',
                      style: context.typography.bodySm,
                    ),
                  ),
                ],
              ),
            for (final control in model.children) _control(context, control),
          ],
        ),
      ),
    ),
  );

  Widget _control(BuildContext context, NoteControl control) =>
      switch (control) {
        NoteInput() => WidgetInputField(
          input: control,
          commit: onEdit == null || !control.enabled
              ? null
              : (edit) => _commit(context, edit),
        ),
        NoteForm() => WidgetFormButton(
          form: control,
          commit: onEdit == null || !control.enabled
              ? null
              : (edit) => _commit(context, edit),
        ),
        NoteEntries() => WidgetRecordList(
          view: control.view,
          commit: onEdit == null || !control.enabled
              ? null
              : (edit) => _commit(context, edit),
        ),
        NoteChart() => WidgetChart(chart: control, accent: _accent(context)),
        NoteLabel(:final text) => Text(
          text,
          style: context.typography.bodyMd.copyWith(
            color: context.colors.onSurface,
          ),
        ),
        NoteProgress(:final value, :final target) => LinearProgressIndicator(
          value: (value / target).clamp(0, 1),
          color: _accent(context),
          backgroundColor: context.colors.surfaceContainerHigh,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          semanticsLabel: model.title,
        ),
        NoteRow(:final children) => Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [for (final child in children) _control(context, child)],
        ),
        NoteButton(:final label, :final edit) => FilledButton.tonal(
          style: FilledButton.styleFrom(
            foregroundColor: _accent(context),
            backgroundColor: _accent(context).withValues(alpha: .12),
            disabledForegroundColor: context.colors.onSurface.withValues(
              alpha: .45,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: onEdit == null || edit == null
              ? null
              : () => _apply(context, edit),
          child: Text(label),
        ),
        NoteCheck(:final label, :final checked, :final edit) =>
          CheckboxListTile(
            value: checked,
            activeColor: _accent(context),
            checkColor: context.colors.surface,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              label,
              style: context.typography.bodySm.copyWith(
                color: context.colors.onSurface,
              ),
            ),
            onChanged: onEdit == null || edit == null
                ? null
                : (_) => _apply(context, edit),
          ),
      };
}
