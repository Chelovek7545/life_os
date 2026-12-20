import 'package:path/path.dart' as p;

final _drive = RegExp(r'^[a-zA-Z]:');
final _escape = RegExp(r'\\([!"#$%&\x27()*+,\-./:;<=>?@\[\]\\^_`{|}~])');
final _frontMatter = RegExp(
  r'^\uFEFF?---[ \t]*\r?\n[\s\S]*?\r?\n(?:---|\.\.\.)[ \t]*(?:\r?\n|$)',
);
final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _reference = RegExp(r'^ {0,3}\[(?:\\.|[^\]\\])+\]:[ \t]*');
final _list = RegExp(r'^( *)(?:[-+*]|\d+[.)])([ \t]+)');
final _quote = RegExp(r'^(?: {0,3}>[ \t]?)+');
final _linkEnd = RegExp(
  r'''[ \t]*(?:(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^)\\])*\))[ \t]*)?\)''',
);

bool _rawWindowsPath(String value) =>
    p.style == p.Style.windows &&
    p.isAbsolute(value) &&
    (value.contains('\\') || _drive.hasMatch(value));

/// A portable Markdown destination relative to its containing note when possible.
String localMarkdownAddress(String target, String notePath) {
  if (!p.isAbsolute(target)) return target.replaceAll('\\', '/');
  if (!p.isAbsolute(notePath)) return p.toUri(target).toString();
  try {
    final relative = p.relative(target, from: p.dirname(notePath));
    if (!p.isAbsolute(relative)) {
      return Uri(path: p.posix.joinAll(p.split(relative))).toString();
    }
  } on ArgumentError {
    // Different volumes use an absolute file URI.
  }
  return p.toUri(target).toString();
}

/// Resolves file destinations without interpreting web/shared links as paths.
String? localMarkdownPath(String address, String notePath) {
  try {
    // Raw Windows paths are not URIs (a drive letter looks like a scheme).
    if (_rawWindowsPath(address)) {
      return p.normalize(address);
    }
    final uri = Uri.tryParse(address);
    if (uri == null) return null;
    if (uri.scheme == 'file') {
      return p.normalize(p.fromUri(uri.replace(query: '', fragment: '')));
    }
    if (uri.hasScheme || uri.hasAuthority || uri.path.isEmpty) return null;
    final path = Uri.decodeComponent(uri.path);
    return p.normalize(
      p.isAbsolute(path) ? path : p.join(p.dirname(notePath), path),
    );
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}

/// Maps both a file and every descendant of a renamed directory.
String remapLocalPath(String value, String previousPath, String path) {
  if (p.equals(value, previousPath)) return path;
  return p.isWithin(previousPath, value)
      ? p.join(path, p.relative(value, from: previousPath))
      : value;
}

class MarkdownPathRewrite {
  MarkdownPathRewrite._(this.text, this._edits);
  final String text;
  final List<({int start, int end, String text})> _edits;

  /// Keeps selections and composing ranges attached to the original text.
  int mapOffset(int offset) {
    if (offset < 0) return offset;
    var delta = 0;
    for (final edit in _edits) {
      if (offset < edit.start) break;
      if (offset < edit.end) {
        return edit.start +
            delta +
            (offset - edit.start).clamp(0, edit.text.length);
      }
      delta += edit.text.length - (edit.end - edit.start);
    }
    return offset + delta;
  }
}

/// Rewrites actual inline/image/reference destinations, preserving captions,
/// titles, fragments, YAML, code, web URLs and stable pulse-link references.
/// [notePath] is the path at which the supplied text was originally authored.
MarkdownPathRewrite rewriteLocalMarkdownLinks(
  String source, {
  required String notePath,
  required String previousPath,
  required String path,
}) {
  final destination = remapLocalPath(notePath, previousPath, path);
  final edits = <({int start, int end, String text})>[];
  void rewrite(int start, int end) {
    final raw = source.substring(start, end);
    final address = _rawWindowsPath(raw)
        ? raw
        : raw.replaceAllMapped(_escape, (m) => m[1]!);
    final target = localMarkdownPath(address, notePath);
    if (target == null) return;
    final next = remapLocalPath(target, previousPath, path);
    if (p.equals(target, next) &&
        p.equals(p.dirname(notePath), p.dirname(destination))) {
      return;
    }
    final uri = Uri.tryParse(address);
    String replacement;
    if (uri?.scheme == 'file') {
      replacement = p.toUri(next).toString();
    } else if (p.isAbsolute(address)) {
      replacement = Uri(path: next.replaceAll('\\', '/')).toString();
      if (p.style == p.Style.windows && _drive.hasMatch(address)) {
        replacement = p.toUri(next).toString();
      }
    } else {
      replacement = localMarkdownAddress(next, destination);
    }
    // URI-encoded punctuation cannot prematurely close a Markdown destination.
    replacement = replacement.replaceAll('(', '%28').replaceAll(')', '%29');
    final suffix = _rawWindowsPath(address)
        ? -1
        : address.indexOf(RegExp(r'[?#]'));
    if (suffix >= 0) replacement += address.substring(suffix);
    if (replacement != raw) {
      edits.add((start: start, end: end, text: replacement));
    }
  }

  _visitMarkdownDestinations(source, rewrite);
  final buffer = StringBuffer();
  var cursor = 0;
  for (final edit in edits) {
    buffer.write(source.substring(cursor, edit.start));
    buffer.write(edit.text);
    cursor = edit.end;
  }
  buffer.write(source.substring(cursor));
  return MarkdownPathRewrite._(buffer.toString(), edits);
}

/// Local targets used to select referring notes without rereading unrelated files.
Set<String> localMarkdownTargets(String source, String notePath) {
  final targets = <String>{};
  _visitMarkdownDestinations(source, (start, end) {
    final raw = source.substring(start, end);
    final address = _rawWindowsPath(raw)
        ? raw
        : raw.replaceAllMapped(_escape, (match) => match[1]!);
    final target = localMarkdownPath(address, notePath);
    if (target != null) targets.add(target);
  });
  return targets;
}

void _visitMarkdownDestinations(String source, void Function(int, int) visit) {
  if (!source.contains('](') &&
      !source.contains(']:') &&
      !source.contains('<file:')) {
    return;
  }
  // Return the destination bounds without consuming optional link titles.
  ({int start, int end})? readDestination(int index, {required bool inline}) {
    while (index < source.length &&
        (source[index] == ' ' || source[index] == '\t')) {
      index++;
    }
    if (index >= source.length) return null;
    if (source[index] == '<') {
      final end = source.indexOf('>', index + 1);
      if (end < 0 || source.substring(index, end).contains('\n')) return null;
      if (inline && _linkEnd.matchAsPrefix(source, end + 1) == null) {
        return null;
      }
      return (start: index + 1, end: end);
    }
    final start = index;
    var depth = 0;
    for (; index < source.length; index++) {
      final char = source[index];
      if (char == '\\' && index + 1 < source.length) {
        index++;
        continue;
      }
      if (char.trim().isEmpty) break;
      if (char == '(') depth++;
      if (char == ')') {
        if (depth == 0) break;
        depth--;
      }
    }
    if (index == start || depth != 0 || (inline && index == source.length)) {
      return null;
    }
    if (inline && _linkEnd.matchAsPrefix(source, index) == null) return null;
    return (start: start, end: index);
  }

  var index = 0;
  final frontMatter = _frontMatter.firstMatch(source);
  if (frontMatter != null) index = frontMatter.end;
  String? fence;
  var fenceLength = 0;
  int? listIndent;
  var brackets = 0;
  while (index < source.length) {
    if (index == 0 || source[index - 1] == '\n') {
      final end = source.indexOf('\n', index);
      final lineEnd = end < 0 ? source.length : end;
      final rawLine = source.substring(index, lineEnd);
      final quote = _quote.firstMatch(rawLine);
      final line = rawLine.substring(quote?.end ?? 0);
      final marker = _fence.firstMatch(line);
      if (fence != null) {
        if (marker != null &&
            marker[1]![0] == fence &&
            marker[1]!.length >= fenceLength &&
            marker[2]!.trim().isEmpty) {
          fence = null;
        }
        index = lineEnd + 1;
        continue;
      }
      if (marker != null) {
        fence = marker[1]![0];
        fenceLength = marker[1]!.length;
        index = lineEnd + 1;
        continue;
      }
      final indent = line.length - line.trimLeft().length;
      final list = _list.firstMatch(line);
      // List continuations may be indented by four spaces without being code.
      // Code inside a list requires four more spaces than its content indent.
      final inList = listIndent != null && indent >= listIndent;
      final codeIndent = inList ? listIndent + 4 : 4;
      if (indent >= codeIndent || (line.startsWith('\t') && !inList)) {
        index = lineEnd + 1;
        continue;
      }
      if (list != null) {
        listIndent = list.end;
      } else if (line.trim().isNotEmpty && !inList) {
        listIndent = null;
      }
      final reference = _reference.firstMatch(line);
      if (reference != null) {
        final bounds = readDestination(
          index + (quote?.end ?? 0) + reference.end,
          inline: false,
        );
        if (bounds != null) visit(bounds.start, bounds.end);
        index = lineEnd + 1;
        continue;
      }
    }
    if (source[index] == '\\') {
      index += 2;
      continue;
    }
    if (source.startsWith('<!--', index)) {
      final end = source.indexOf('-->', index + 4);
      index = end < 0 ? source.length : end + 3;
      continue;
    }
    if (source[index] == '`') {
      var end = index;
      while (end < source.length && source[end] == '`') {
        end++;
      }
      final delimiter = source.substring(index, end);
      var close = source.indexOf(delimiter, end);
      while (close >= 0 &&
          ((close > 0 && source[close - 1] == '`') ||
              (close + delimiter.length < source.length &&
                  source[close + delimiter.length] == '`'))) {
        close = source.indexOf(delimiter, close + delimiter.length);
      }
      index = close < 0 ? end : close + delimiter.length;
      continue;
    }
    if (source[index] == '[') brackets++;
    if (brackets > 0 && source.startsWith('](', index)) {
      brackets--;
      final bounds = readDestination(index + 2, inline: true);
      if (bounds != null) {
        visit(bounds.start, bounds.end);
        index = bounds.end;
        continue;
      }
    } else if (brackets > 0 && source[index] == ']') {
      brackets--;
    }
    if (source.startsWith('<file:', index)) {
      final end = source.indexOf('>', index + 1);
      if (end >= 0) {
        visit(index + 1, end);
        index = end + 1;
        continue;
      }
    }
    index++;
  }
}
