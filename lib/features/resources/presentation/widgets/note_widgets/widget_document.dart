part of 'note_widget.dart';

/// Data exposed by an explicit share declaration. Computed results and views
/// retain the provider's context. Editable values retain its source line.
class _SharedData {
  _SharedData(this.variables, this.computed, this.collections);
  final Map<String, _Variable> variables;
  final Map<String, Object> computed;
  final _Collections collections;
  late final names = {
    ...variables.keys,
    ...computed.keys,
    ...collections._views.keys,
  };

  factory _SharedData.imports(
    YamlMap root,
    _SharedData Function(String)? lookup,
  ) {
    final result = _SharedData({}, {}, _Collections({}, {}));
    if (root.containsKey('share')) {
      NoteWidget._name(root['share'], 'share');
      if (root.containsKey('use')) throw const FormatException('share + use');
    }
    for (final name in _links(root)) {
      if (lookup == null) throw FormatException('use · $name ?');
      final source = lookup(name);
      for (final key in source.names) {
        if (!result.names.add(key)) throw FormatException('use · $key × 2');
      }
      result.variables.addAll(source.variables);
      result.computed.addAll(source.computed);
      result.collections._all.addAll(source.collections._all);
      result.collections._views.addAll(source.collections._views);
    }
    return result;
  }

  static Set<String> _links(YamlMap root) {
    if (!root.containsKey('use')) return const {};
    final use = root['use'];
    final list = use is YamlList ? use : [use];
    if (list.isEmpty || list.length > 4) {
      throw const FormatException('use · 1…4');
    }
    final names = <String>{};
    for (final key in list) {
      final name = NoteWidget._name(key, 'use');
      if (!names.add(name)) throw FormatException('use · $name × 2');
    }
    return names;
  }
}

/// One snapshot of the top-level widget fences in a single Markdown document.
/// Index declarations before resolving references so block order is immaterial.
class NoteWidgetDocument {
  NoteWidgetDocument(Map<int, String> blocks)
    : blocks = Map.unmodifiable(blocks) {
    for (final entry in blocks.entries) {
      try {
        final root = NoteWidget._load(entry.value);
        _roots[entry.key] = root;
        if (root['type'] == 'card' && root.containsKey('share')) {
          final name = NoteWidget._name(root['share'], 'share');
          final earlier = _providers[name];
          if (earlier != null) {
            final error = FormatException('share · $name × 2');
            _errors[earlier] = error;
            _errors[entry.key] = error;
          } else {
            _providers[name] = entry.key;
          }
        }
      } on FormatException catch (error) {
        _errors[entry.key] = error;
      }
    }
  }

  final Map<int, String> blocks;
  final _roots = <int, YamlMap>{};
  final _providers = <String, int>{};
  final _models = <int, NoteWidget>{};
  final _errors = <int, FormatException>{};

  String? sharedName(int line) => _roots[line]?['share'] as String?;
  Iterable<String> links(int line) => _SharedData._links(_roots[line]!);

  _SharedData _lookup(String name) {
    final line = _providers[name];
    if (line == null) throw FormatException('use · $name ?');
    return model(line)._published!;
  }

  NoteWidget model(int line) {
    if (_errors[line] case final error?) throw error;
    try {
      return _models[line] ??= NoteWidget._parse(
        _roots[line]!,
        line: line,
        lookup: _lookup,
      );
    } on FormatException catch (error) {
      _errors[line] = error;
      rethrow;
    }
  }

  /// Validate a single incoming template without allowing a second provider.
  void validateAddition(String yaml) {
    final root = NoteWidget._load(yaml);
    if (_providers.containsKey(root['share'])) {
      throw FormatException('share · ${root['share']} × 2');
    }
    NoteWidget._parse(root, lookup: _lookup);
  }

  /// A valid provider edit must not break a currently working consumer. An
  /// unrelated or already broken fence must not prevent repairs elsewhere.
  void validateEdit(int line, WidgetEdit edit) {
    final yaml = blocks[line]!;
    if (edit.offset < 0 ||
        edit.offset > yaml.length ||
        !yaml.startsWith(edit.before, edit.offset)) {
      throw const FormatException('widget · offset');
    }
    final changed = yaml.replaceRange(
      edit.offset,
      edit.offset + edit.before.length,
      edit.after,
    );
    final next = NoteWidget._parse(
      NoteWidget._load(changed),
      line: line,
      lookup: _lookup,
    );
    final name = sharedName(line);
    if (name == null) return;
    for (final entry in _roots.entries) {
      if (!entry.value.containsKey('use')) continue;
      try {
        if (!links(entry.key).contains(name)) continue;
        model(entry.key);
      } on FormatException {
        continue;
      }
      try {
        NoteWidget._parse(
          entry.value,
          line: entry.key,
          lookup: (key) => key == name ? next._published! : _lookup(key),
        );
      } on FormatException catch (error) {
        throw FormatException(
          'use · $name · #${entry.key + 1} · ${error.message}',
        );
      }
    }
  }
}
