import 'package:life_os/core/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

int markdownBodyStart(String source) {
  final opening = RegExp(r'^\uFEFF?---[ \t]*\r?\n').firstMatch(source);
  if (opening == null) return 0;
  final closing = RegExp(
    r'^(---|\.\.\.)[ \t]*(?:\r?\n|$)',
    multiLine: true,
  ).firstMatch(source.substring(opening.end));
  return closing == null ? 0 : opening.end + closing.end;
}

bool markdownInsideCode(String source, int offset) {
  final body = markdownBodyStart(source);
  String? fence;
  for (final match in RegExp(
    r'^[ \t]*(`{3,}|~{3,})',
    multiLine: true,
  ).allMatches(source.substring(body, offset.clamp(body, source.length)))) {
    final marker = match[1]!;
    if (fence == null) {
      fence = marker;
    } else if (marker[0] == fence[0] && marker.length >= fence.length) {
      fence = null;
    }
  }
  return fence != null;
}

/// Every UTF-16 offset belongs to the original file, including hidden delimiters.
/// Bullet/checkbox glyphs occupy the same number of code units as their source.
/// EditableText owns selection/IME; the controller owns the original Markdown.
class MarkdownLiveDocument {
  AppPalette _palette = AppPalette.dark;
  String? _source;
  TextStyle? _style;
  List<_Line> _lines = const [];

  TextSpan build(
    String source,
    TextSelection selection,
    TextStyle? style, {
    required bool focused,
    AppPalette? palette,
  }) {
    final colors = palette ?? AppPalette.dark;
    if (_source != source || _style != style || _palette != colors) {
      _palette = colors;
      _source = source;
      _style = style;
      var offset = 0;
      final bodyStart = markdownBodyStart(source);
      String? fence;
      _lines = source.split('\n').map((text) {
        final start = offset;
        offset += text.length + 1;
        final inYaml = start < bodyStart;
        final delimiter = RegExp(r'^\s*(`{3,}|~{3,})').firstMatch(text);
        final inCode = fence != null || delimiter != null;
        if (!inYaml && delimiter != null) {
          final marker = delimiter[1]!;
          if (fence == null) {
            fence = marker;
          } else if (marker[0] == fence![0] && marker.length >= fence!.length) {
            fence = null;
          }
        }
        return _Line(text, start, inYaml, inCode);
      }).toList();
    }
    final children = <InlineSpan>[];
    for (var index = 0; index < _lines.length; index++) {
      final line = _lines[index];
      final selected =
          focused &&
          selection.isValid &&
          selection.start <= line.start + line.text.length &&
          selection.end >= line.start;
      final cached = selected ? line.active : line.inactive;
      if (cached != null) {
        children.add(cached);
        continue;
      }
      final newline = index < _lines.length - 1 ? '\n' : '';
      if (line.yaml) {
        // Keep source offsets without allocating invisible lines above the body.
        // A normal root font/strut is required for correct caret metrics.
        children.add(
          TextSpan(
            text: '${line.text}$newline'.replaceAll(
              RegExp(r'[\r\n]'),
              '\u200b',
            ),
            style: hidden,
          ),
        );
        continue;
      }
      var text = line.text;
      var lineStyle = const TextStyle();
      final heading = RegExp(r'^( {0,3}#{1,6})[ \t]+').firstMatch(text);
      final quote = RegExp(r'^\s*> ?').firstMatch(text);
      final bullet = RegExp(r'^(\s*)[-+*] ').firstMatch(text);
      final task = RegExp(r'^(\s*[-+*] )\[([ xX])\] ').firstMatch(text);
      if (line.code) {
        lineStyle = TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 14,
          backgroundColor: _palette.surfaceBright,
        );
      } else if (heading != null) {
        final level = heading[1]!.trim().length;
        lineStyle = TextStyle(
          fontSize: [30.0, 25.0, 21.0, 19.0, 17.0, 16.0][level - 1],
          fontWeight: FontWeight.w700,
          height: 1.6,
        );
      } else if (quote != null) {
        lineStyle = TextStyle(
          color: _palette.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        );
      }
      final parts = <InlineSpan>[];
      if (!line.code) {
        final prefix = heading ?? quote;
        if (prefix != null) {
          parts.add(
            TextSpan(
              text: text.substring(0, prefix.end),
              style: selected ? marker : hidden,
            ),
          );
          text = text.substring(prefix.end);
        } else if (task != null && !selected) {
          parts.add(TextSpan(text: task[1], style: hidden));
          // Keep the three original source positions for [ ], including the
          // checkbox hit target. Copy/save continue to use controller.text.
          parts.add(
            TextSpan(
              text: '${task[2] == ' ' ? '☐' : '☑'}\u200b\u200b',
              style: TextStyle(color: _palette.primary),
            ),
          );
          parts.add(const TextSpan(text: ' '));
          text = text.substring(task.end);
        } else if (bullet != null &&
            !selected &&
            !RegExp(r'^\s*[-+*] \[[ xX]\]').hasMatch(text)) {
          // One visible glyph for the original marker, preserving source length.
          final indent = bullet[1]!.length;
          parts.add(TextSpan(text: text.substring(0, indent)));
          parts.add(
            TextSpan(
              text: '•',
              style: TextStyle(color: _palette.primary),
            ),
          );
          text = text.substring(indent + 1);
        }
      }
      parts.addAll(
        line.code ? [TextSpan(text: text)] : _inline(text, selected),
      );
      parts.add(TextSpan(text: newline));
      final span = TextSpan(
        style: (style ?? const TextStyle(fontSize: 16, height: 1.8)).merge(
          lineStyle,
        ),
        children: parts,
      );
      if (selected) {
        line.active = span;
      } else {
        line.inactive = span;
      }
      children.add(span);
    }
    return TextSpan(style: style, children: children);
  }

  static const hidden = TextStyle(
    fontSize: .001,
    height: .001,
    letterSpacing: 0,
    color: Colors.transparent,
  );
  TextStyle get marker => TextStyle(color: _palette.primary);
  static final _tokens = RegExp(
    r'(`+)([^`\n]+)\1|\*\*(.+?)\*\*|__(.+?)__|~~(.+?)~~|\*([^*\n]+)\*|_([^_\n]+)_|<u>(.+?)</u>|\[([^\]\n]+)\]\(([^)\n]+)\)',
  );

  List<InlineSpan> _inline(String text, bool reveal) {
    final spans = <InlineSpan>[];
    var end = 0;
    for (final match in _tokens.allMatches(text)) {
      // Image syntax keeps its source representation until media blocks are
      // supported. Escaped delimiters remain literal as well.
      if (match.start > 0 &&
          (text[match.start - 1] == '!' || text[match.start - 1] == '\\')) {
        continue;
      }
      spans.add(TextSpan(text: text.substring(end, match.start)));
      final int group;
      final int before;
      final int after;
      final TextStyle style;
      if (match[1] != null) {
        group = 2;
        before = match[1]!.length;
        after = before;
        style = TextStyle(
          fontFamily: 'JetBrainsMono',
          backgroundColor: _palette.surfaceBright,
        );
      } else if (match[3] != null || match[4] != null) {
        group = match[3] != null ? 3 : 4;
        before = 2;
        after = 2;
        style = const TextStyle(fontWeight: FontWeight.w700);
      } else if (match[5] != null) {
        group = 5;
        before = 2;
        after = 2;
        style = const TextStyle(decoration: TextDecoration.lineThrough);
      } else if (match[6] != null || match[7] != null) {
        group = match[6] != null ? 6 : 7;
        before = 1;
        after = 1;
        style = const TextStyle(fontStyle: FontStyle.italic);
      } else if (match[8] != null) {
        group = 8;
        before = 3;
        after = 4;
        style = const TextStyle(decoration: TextDecoration.underline);
      } else {
        group = 9;
        before = 1;
        after = match[0]!.length - match[9]!.length - 1;
        style = TextStyle(
          color: _palette.primary,
          decoration: TextDecoration.underline,
        );
      }
      final raw = match[0]!;
      spans.add(
        TextSpan(
          children: [
            TextSpan(
              text: raw.substring(0, before),
              style: reveal ? marker : hidden,
            ),
            if (group == 2 || group == 9)
              TextSpan(text: match[group], style: style)
            else
              TextSpan(style: style, children: _inline(match[group]!, reveal)),
            TextSpan(
              text: raw.substring(raw.length - after),
              style: reveal ? marker : hidden,
            ),
          ],
        ),
      );
      end = match.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return spans;
  }
}

class _Line {
  _Line(this.text, this.start, this.yaml, this.code);
  TextSpan? active;
  TextSpan? inactive;
  final String text;
  final int start;
  final bool yaml;
  final bool code;
}

/// Continue a list only for a keyboard newline, never for a paste or IME edit.
class MarkdownListInputFormatter extends TextInputFormatter {
  const MarkdownListInputFormatter();
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final bodyStart = markdownBodyStart(oldValue.text);
    if (bodyStart > 0 &&
        !newValue.text.startsWith(oldValue.text.substring(0, bodyStart))) {
      return oldValue;
    }
    if (!oldValue.selection.isCollapsed ||
        !oldValue.selection.isValid ||
        !newValue.composing.isCollapsed ||
        newValue.text.length != oldValue.text.length + 1) {
      return newValue;
    }
    final cursor = oldValue.selection.start;
    if (newValue.text != oldValue.text.replaceRange(cursor, cursor, '\n')) {
      return newValue;
    }
    if (markdownInsideCode(oldValue.text, cursor)) return newValue;
    final start = cursor == 0
        ? 0
        : oldValue.text.lastIndexOf('\n', cursor - 1) + 1;
    final line = oldValue.text.substring(start, cursor);
    final match = RegExp(
      r'^(\s*)([-+*] (?:\[[ xX]\] )?|\d+[.)] |> ?)(.*)$',
    ).firstMatch(line);
    if (match == null) return newValue;
    if (match[3]!.trim().isEmpty) {
      final text = newValue.text.replaceRange(start, cursor + 1, '');
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: start),
      );
    }
    var marker = match[2]!.replaceAll(RegExp(r'\[[xX]\]'), '[ ]');
    final number = RegExp(r'^(\d+)([.)] )').firstMatch(marker);
    if (number != null) marker = '${int.parse(number[1]!) + 1}${number[2]}';
    final prefix = '${match[1]}$marker';
    return TextEditingValue(
      text: newValue.text.replaceRange(cursor + 1, cursor + 1, prefix),
      selection: TextSelection.collapsed(offset: cursor + 1 + prefix.length),
    );
  }
}
