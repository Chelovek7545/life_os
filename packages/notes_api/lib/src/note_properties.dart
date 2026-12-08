import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';
import '../notes_api.dart' show VaultNote;

/// YAML front matter remains part of the Markdown file. Edits replace only the
/// requested field, preserving the body and unrelated YAML verbatim.
class NoteProperties {
  NoteProperties._(
    this.source,
    this.body,
    this.tags,
    this.projects,
    this.error,
    this._yaml,
    this._start,
    this._end,
    this._map,
  );

  final String source;
  final String body;
  final List<String> tags;
  final List<String> projects;
  final String? error;
  final String _yaml;
  final int _start;
  final int _end;
  final YamlMap? _map;

  DateTime? get createdAt => _date('created');
  DateTime? get modifiedAt => _date('modified') ?? _date('updated');

  DateTime? _date(String key) {
    final value = _map?[key];
    return value is String ? DateTime.tryParse(value) : null;
  }

  factory NoteProperties.parse(String source) {
    final opening = RegExp(r'^\uFEFF?---[ \t]*\r?\n').firstMatch(source);
    if (opening == null) {
      return NoteProperties._(
        source,
        source,
        const [],
        const [],
        null,
        '',
        0,
        0,
        null,
      );
    }
    final closing = RegExp(
      r'^(---|\.\.\.)[ \t]*(?:\r?\n|$)',
      multiLine: true,
    ).firstMatch(source.substring(opening.end));
    if (closing == null) {
      return NoteProperties._(
        source,
        source,
        const [],
        const [],
        'YAML: отсутствует закрывающий разделитель ---',
        '',
        0,
        0,
        null,
      );
    }
    final end = opening.end + closing.start;
    final yaml = source.substring(opening.end, end);
    final body = source.substring(opening.end + closing.end);
    try {
      final node = loadYamlNode(yaml);
      if (node.value != null && node is! YamlMap) {
        throw const FormatException('YAML должен содержать свойства');
      }
      final map = node is YamlMap ? node : null;
      List<String> strings(String key) {
        final value = map?[key];
        if (value == null) return const [];
        final values = value is String ? [value] : value;
        if (values is! List || values.any((v) => v is! String)) {
          throw FormatException('$key: ожидается строка или список строк');
        }
        return List.unmodifiable(
          values.cast<String>().where((s) => s.trim().isNotEmpty).toSet(),
        );
      }

      final tags = strings('tags')
          .expand((tag) => tag.split(RegExp(r'\s+')))
          .map((tag) => tag.replaceFirst(RegExp(r'^#'), ''))
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .toList();
      return NoteProperties._(
        source,
        body,
        List.unmodifiable(tags),
        strings('projects'),
        null,
        yaml,
        opening.end,
        end,
        map,
      );
    } catch (error) {
      return NoteProperties._(
        source,
        body,
        const [],
        const [],
        error.toString(),
        yaml,
        opening.end,
        end,
        null,
      );
    }
  }

  String withTags(Iterable<String> values) => _replace('tags', values);
  String withProjects(Iterable<String> values) => _replace('projects', values);

  String _replace(String key, Iterable<String> values) {
    if (error != null) throw FormatException(error!);
    final entries = values
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
    final newline = source.contains('\r\n') ? '\r\n' : '\n';
    final editor = YamlEditor(_yaml);
    if (_map == null) {
      editor.update([], {key: entries});
    } else {
      editor.update([key], entries);
    }
    var yaml = editor.toString();
    if (!yaml.endsWith('\n')) yaml += newline;
    if (_start == 0) {
      final bom = source.startsWith('\uFEFF') ? '\uFEFF' : '';
      return '$bom---$newline$yaml---$newline${source.substring(bom.length)}';
    }
    return source.replaceRange(_start, _end, yaml);
  }
}

/// Bounded by the current file list. Unchanged text reuses its parsed properties.
class NotePropertiesIndex {
  final _entries = <String, NoteProperties>{};
  final _projects = <String, List<VaultNote>>{};
  List<String> _tags = const [];

  List<String> get tags => _tags;
  NoteProperties properties(VaultNote note) {
    final previous = _entries[note.absolutePath];
    if (previous != null && previous.source == note.content) return previous;
    return _entries[note.absolutePath] = NoteProperties.parse(note.content);
  }

  void replace(Iterable<VaultNote> notes) {
    final paths = <String>{};
    final tags = <String>{};
    _projects.clear();
    for (final note in notes) {
      paths.add(note.absolutePath);
      final metadata = properties(note);
      tags.addAll(metadata.tags);
      for (final project in metadata.projects) {
        (_projects[project] ??= []).add(note);
      }
    }
    _entries.removeWhere((path, _) => !paths.contains(path));
    _tags = List.unmodifiable(tags.toList()..sort());
  }

  List<VaultNote> forProject(String id) =>
      List.unmodifiable(_projects[id] ?? []);
}
