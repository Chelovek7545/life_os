import 'package:flutter/services.dart';
import 'package:notes_api/notes_api.dart';
import 'markdown_link_target.dart';

String savedLinkAddress(String id) =>
    Uri(scheme: 'pulse-link', path: id).toString();
String? savedLinkId(String address) {
  final uri = Uri.tryParse(address);
  if (uri?.scheme != 'pulse-link' ||
      uri!.path.isEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.hasAuthority) {
    return null;
  }
  try {
    return Uri.decodeComponent(uri.path);
  } on FormatException {
    return null;
  }
}

final _indices = Expando<Map<String, LinkNote?>>();
LinkNote? resolveSavedLink(LinksState state, String id) {
  var index = _indices[state];
  if (index == null) {
    index = {};
    for (final link in state.links) {
      final key = link.metadata?.id;
      if (key == null || key.isEmpty) continue;
      index[key] = index.containsKey(key) ? null : link;
    }
    _indices[state] = index;
  }
  return index[id];
}

String markdownLinkLabel(String label) => label
    .replaceAll('\\', '\\\\')
    .replaceAll('[', '\\[')
    .replaceAll(']', '\\]');

Iterable<MarkdownLinkTarget> _references(String source) sync* {
  for (final match in RegExp(
    r'\[((?:\\.|[^\]\\\n])*)\]\(pulse-link:[^\s)]+\)',
  ).allMatches(source)) {
    final link = markdownLinkAt(
      TextEditingValue(
        text: source,
        selection: TextSelection.collapsed(offset: match.start + 1),
      ),
    );
    if (link != null &&
        link.start == match.start &&
        savedLinkId(link.address) != null) {
      yield link;
    }
  }
}

/// Refresh cached captions without making presentation changes an undo step.
/// The destination remains an ID, never a copy of the current external URL.
TextEditingValue refreshSavedLinkCaptions(
  TextEditingValue value,
  LinksState state,
  String unavailable,
) {
  if (state.loading) return value;
  final replacements = <({int start, int end, String text})>[];
  for (final link in _references(value.text)) {
    final metadata = resolveSavedLink(
      state,
      savedLinkId(link.address)!,
    )?.metadata;
    final label = metadata == null
        ? unavailable
        : metadata.title.isEmpty
        ? metadata.url
        : metadata.title;
    final text = markdownLinkLabel(label);
    final start = link.start + 1;
    final end = link.end - link.address.length - 3;
    if (value.text.substring(start, end) != text) {
      replacements.add((start: start, end: end, text: text));
    }
  }
  if (replacements.isEmpty) return value;
  int map(int offset) {
    if (offset < 0) return offset;
    var shift = 0;
    for (final replacement in replacements) {
      if (offset < replacement.start) break;
      if (offset < replacement.end) {
        return replacement.start +
            shift +
            (offset - replacement.start).clamp(0, replacement.text.length);
      }
      shift += replacement.text.length - (replacement.end - replacement.start);
    }
    return offset + shift;
  }

  var source = value.text;
  for (final replacement in replacements.reversed) {
    source = source.replaceRange(
      replacement.start,
      replacement.end,
      replacement.text,
    );
  }
  return value.copyWith(
    text: source,
    selection: TextSelection(
      baseOffset: map(value.selection.baseOffset),
      extentOffset: map(value.selection.extentOffset),
      affinity: value.selection.affinity,
      isDirectional: value.selection.isDirectional,
    ),
    composing: value.composing.isValid
        ? TextRange(
            start: map(value.composing.start),
            end: map(value.composing.end),
          )
        : TextRange.empty,
  );
}

/// Reading mode resolves the current URL while the stored Markdown keeps its ID.
String renderSavedLinks(String source, LinksState state, String unavailable) {
  final references = _references(source).toList();
  for (final link in references.reversed) {
    final metadata = resolveSavedLink(
      state,
      savedLinkId(link.address)!,
    )?.metadata;
    final replacement = metadata == null
        ? markdownLinkLabel(state.loading ? link.label : unavailable)
        : '[${markdownLinkLabel(metadata.title.isEmpty ? metadata.url : metadata.title)}](${Uri.parse(metadata.url).toString().replaceAll('(', '%28').replaceAll(')', '%29')})';
    source = source.replaceRange(link.start, link.end, replacement);
  }
  return source;
}
