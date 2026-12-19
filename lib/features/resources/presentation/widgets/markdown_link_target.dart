import 'package:flutter/services.dart';
import 'markdown_live_document.dart';

typedef MarkdownLinkTarget = ({
  int start,
  int end,
  String label,
  String address,
});

/// Finds an inline link or a web address at the caret/inside the selection.
/// Offsets belong to the unchanged Markdown source, including YAML.
MarkdownLinkTarget? markdownLinkAt(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid) return null;
  final source = value.text;
  final body = markdownBodyStart(source);
  bool contains(int start, int end) =>
      start >= body &&
      (selection.isCollapsed
          ? selection.start >= start && selection.start <= end
          : selection.start >= start && selection.end <= end);
  bool code(int start) {
    if (markdownInsideCode(source, start)) return true;
    final line = source.lastIndexOf('\n', start == 0 ? 0 : start - 1) + 1;
    final end = source.indexOf('\n', start);
    return RegExp(r'(`+).*?\1')
        .allMatches(source.substring(line, end < 0 ? source.length : end))
        .any(
          (match) => start >= line + match.start && start < line + match.end,
        );
  }

  for (final match in RegExp(
    r'\[((?:\\.|[^\]\\\n])*)\]\(',
  ).allMatches(source)) {
    if (match.start > 0 &&
        (source[match.start - 1] == '!' || source[match.start - 1] == '\\')) {
      continue;
    }
    var depth = 1;
    var end = match.end;
    for (; end < source.length; end++) {
      final char = source[end];
      if (char == '\\') {
        end++;
        continue;
      }
      if (char == '\n') break;
      if (char == '(') depth++;
      if (char == ')') depth--;
      if (depth == 0) break;
    }
    if (depth != 0 || !contains(match.start, end + 1) || code(match.start)) {
      continue;
    }
    var address = source.substring(match.end, end);
    final destination = RegExp(r'^\s*(?:<([^>]+)>|(\S+))').firstMatch(address);
    if (destination == null) continue;
    address = destination[1] ?? destination[2]!;
    return (
      start: match.start,
      end: end + 1,
      label: match[1]!.replaceAllMapped(RegExp(r'\\([\\\[\]])'), (m) => m[1]!),
      address: address.replaceAllMapped(RegExp(r'\\([\\()])'), (m) => m[1]!),
    );
  }
  for (final match in RegExp(r'https?://[^\s<>\[\]`]+').allMatches(source)) {
    var address = match[0]!.replaceFirst(RegExp(r'[.,!;:]+$'), '');
    while (address.endsWith(')') &&
        ')'.allMatches(address).length > '('.allMatches(address).length) {
      address = address.substring(0, address.length - 1);
    }
    final end = match.start + address.length;
    if (contains(match.start, end) && !code(match.start)) {
      return (start: match.start, end: end, label: address, address: address);
    }
  }
  return null;
}
