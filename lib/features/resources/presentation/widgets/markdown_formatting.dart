import 'package:flutter/services.dart';
import 'package:markdown/markdown.dart' as md;

enum MarkdownFormat {
  bold,
  italic,
  underline,
  strike,
  inlineCode,
  codeBlock,
  bulletList,
  numberedList,
  taskList,
  quote,
  link,
  image,
  table,
  counterWidget,
  waterWidget,
  expensesWidget,
  linkedWidgets,
  importWidget,
  undo,
  redo,
}

/// Edits use source offsets, so the editor can keep YAML outside this range.
TextEditingValue wrapMarkdown(
  TextEditingValue value,
  String before,
  String after,
) {
  final start = value.selection.start;
  final end = value.selection.end;
  final selected = value.text.substring(start, end);
  final italic = before == '*';
  final selectedItalic =
      !italic ||
      ((RegExp(r'^\*+').stringMatch(selected)?.length ?? 0).isOdd &&
          (RegExp(r'\*+$').firstMatch(selected)?.group(0)?.length ?? 0).isOdd);
  final outsideItalic =
      !italic ||
      ((RegExp(r'\*+$')
                      .firstMatch(value.text.substring(0, start))
                      ?.group(0)
                      ?.length ??
                  0)
              .isOdd &&
          (RegExp(r'^\*+').stringMatch(value.text.substring(end))?.length ?? 0)
              .isOdd);
  if (selected.length >= before.length + after.length &&
      selected.startsWith(before) &&
      selected.endsWith(after) &&
      selectedItalic) {
    final unwrapped = selected.substring(
      before.length,
      selected.length - after.length,
    );
    return replaceMarkdown(
      value,
      start,
      end,
      unwrapped,
      TextSelection(baseOffset: start, extentOffset: start + unwrapped.length),
    );
  }
  if (start >= before.length &&
      end + after.length <= value.text.length &&
      value.text.substring(start - before.length, start) == before &&
      value.text.substring(end, end + after.length) == after &&
      outsideItalic) {
    return replaceMarkdown(
      value,
      start - before.length,
      end + after.length,
      selected,
      TextSelection(
        baseOffset: start - before.length,
        extentOffset: end - before.length,
      ),
    );
  }
  return replaceMarkdown(
    value,
    start,
    end,
    '$before$selected$after',
    TextSelection(
      baseOffset: start + before.length,
      extentOffset: end + before.length,
    ),
  );
}

TextEditingValue replaceMarkdown(
  TextEditingValue value,
  int start,
  int end,
  String text,
  TextSelection selection,
) => TextEditingValue(
  text: value.text.replaceRange(start, end, text),
  selection: selection,
);

TextEditingValue prefixMarkdownLines(
  TextEditingValue value,
  MarkdownFormat? format, {
  int? heading,
}) {
  final start = value.selection.start == 0
      ? 0
      : value.text.lastIndexOf('\n', value.selection.start - 1) + 1;
  var selectedEnd = value.selection.end;
  if (selectedEnd > start && value.text[selectedEnd - 1] == '\n') selectedEnd--;
  final nextNewline = value.text.indexOf('\n', selectedEnd);
  final end = nextNewline < 0 ? value.text.length : nextNewline;
  final lines = value.text.substring(start, end).split('\n');
  final marker = switch (format) {
    MarkdownFormat.bulletList => RegExp(r'^\s*[-+*] (?!\[[ xX]\])'),
    MarkdownFormat.numberedList => RegExp(r'^\s*\d+[.)] '),
    MarkdownFormat.taskList => RegExp(r'^\s*[-+*] \[[ xX]\] '),
    MarkdownFormat.quote => RegExp(r'^\s*> ?'),
    _ => null,
  };
  final remove = marker != null && lines.every((line) => marker.hasMatch(line));
  var number = 0;
  var removedPrefix = 0;
  var addedPrefix = 0;
  final updated = lines
      .map((line) {
        final indentation = RegExp(r'^[ \t]*').stringMatch(line)!;
        final existing = heading != null
            ? RegExp(r'^[ \t]*#{1,6} ').stringMatch(line)
            : format == MarkdownFormat.quote
            ? RegExp(r'^[ \t]*> ?').stringMatch(line)
            : RegExp(
                r'^[ \t]*(?:[-+*] (?:\[[ xX]\] )?|\d+[.)] )',
              ).stringMatch(line);
        final oldPrefix = existing ?? indentation;
        final prefix = remove
            ? ''
            : heading != null
            ? '${'#' * heading}${heading == 0 ? '' : ' '}'
            : switch (format) {
                MarkdownFormat.bulletList => '- ',
                MarkdownFormat.numberedList => '${++number}. ',
                MarkdownFormat.taskList => '- [ ] ',
                MarkdownFormat.quote => '> ',
                _ => '',
              };
        removedPrefix = oldPrefix.length;
        addedPrefix = indentation.length + prefix.length;
        return '$indentation$prefix${line.substring(oldPrefix.length)}';
      })
      .join('\n');
  final selection = value.selection.isCollapsed
      ? TextSelection.collapsed(
          offset: (value.selection.start - removedPrefix + addedPrefix).clamp(
            start + addedPrefix,
            start + updated.length,
          ),
        )
      : TextSelection(baseOffset: start, extentOffset: start + updated.length);
  return replaceMarkdown(value, start, end, updated, selection);
}

TextEditingValue insertMarkdownBlock(
  TextEditingValue value,
  String block, {
  int caret = 0,
  int selectionLength = 0,
}) {
  final start = value.selection.start;
  final end = value.selection.end;
  final before = start == 0 || value.text[start - 1] == '\n' ? '' : '\n\n';
  final after = end == value.text.length || value.text[end] == '\n'
      ? '\n'
      : '\n\n';
  final position = start + before.length + caret;
  return replaceMarkdown(
    value,
    start,
    end,
    '$before$block$after',
    TextSelection(
      baseOffset: position,
      extentOffset: position + selectionLength,
    ),
  );
}

class MarkdownUnderlineSyntax extends md.InlineSyntax {
  MarkdownUnderlineSyntax() : super(r'<u>(.+?)</u>');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(
      md.Element('u', md.InlineParser(match[1]!, parser.document).parse()),
    );
    return true;
  }
}
