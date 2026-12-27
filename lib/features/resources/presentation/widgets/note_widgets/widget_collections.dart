part of 'note_widget.dart';

// JSON flow values are also YAML. Keep user input quoted even when it looks
// like a number, a formula, a comment or a new Markdown block.
String _encodeData(Object value) => jsonEncode(value)
    .replaceAll('\u0085', r'\u0085')
    .replaceAll('\u2028', r'\u2028')
    .replaceAll('\u2029', r'\u2029');

final class NoteInput extends NoteControl {
  NoteInput._(this.field, this._node, this.enabled);
  final NoteField field;
  final _Variable _node;
  final bool enabled;
  Object get value => _node.value;
  WidgetEdit? edit(Object next) {
    if (!enabled || !field.accepts(next)) throw FormatException(field.name);
    return _node.edit(next);
  }
}

final class NoteForm extends NoteControl {
  NoteForm(this.label, this.collection, this.enabled);
  final String label;
  final NoteCollection collection;
  final bool enabled;
}

final class NoteEntries extends NoteControl {
  NoteEntries(this.view, this.enabled);
  final NoteView view;
  NoteCollection get collection => view.collection;
  final bool enabled;
}

enum NoteFieldType { text, integer, number, select, checkbox, date }

class NoteField {
  NoteField._(
    this.name,
    this.label,
    this.type,
    this.required,
    this.min,
    this.max,
    this.options,
  );
  final String name;
  final String label;
  final NoteFieldType type;
  final bool required;
  final num min;
  final num max;
  final List<String> options;

  factory NoteField.input(
    String name,
    String label,
    Object value,
    YamlMap map,
  ) {
    final type = switch (value) {
      int() => NoteFieldType.integer,
      String() => NoteFieldType.text,
      _ => throw const FormatException('input · state'),
    };
    return NoteField._build(name, label, type, map);
  }

  factory NoteField.parse(String name, Object? data) {
    if (data is! YamlMap) throw FormatException('fields.$name');
    final type = NoteFieldType.values.firstWhere(
      (type) => type.name == data['type'],
      orElse: () => throw FormatException('fields.$name.type'),
    );
    NoteWidget._keys(data, {
      'type',
      'label',
      'min',
      'max',
      'required',
      'options',
    });
    return NoteField._build(
      name,
      NoteWidget._string(data, 'label'),
      type,
      data,
    );
  }

  factory NoteField._build(
    String name,
    String label,
    NoteFieldType type,
    YamlMap map,
  ) {
    final numeric =
        type == NoteFieldType.integer || type == NoteFieldType.number;
    num bound(String key, num fallback) {
      if (!map.containsKey(key)) return fallback;
      final n = map[key];
      if (!numeric ||
          n is! num ||
          !n.isFinite ||
          n.abs() > NoteWidget._limit ||
          (type == NoteFieldType.integer && n is! int)) {
        throw FormatException('$name.$key');
      }
      return n;
    }

    final min = bound('min', -NoteWidget._limit);
    final max = bound('max', NoteWidget._limit);
    if (min > max) throw FormatException('$name · min > max');
    if (map.containsKey('required') &&
        (type != NoteFieldType.text || map['required'] is! bool)) {
      throw FormatException('$name.required');
    }
    final choices = <String>[];
    if (type == NoteFieldType.select || map.containsKey('options')) {
      final options = map['options'];
      if (type != NoteFieldType.select ||
          options is! YamlList ||
          options.isEmpty ||
          options.length > 24) {
        throw FormatException('$name.options');
      }
      for (final option in options) {
        if (option is! String ||
            option.trim().isEmpty ||
            option.length > 80 ||
            choices.contains(option)) {
          throw FormatException('$name.options');
        }
        choices.add(option);
      }
    }
    return NoteField._(
      name,
      label,
      type,
      map['required'] ?? true,
      min,
      max,
      choices,
    );
  }

  bool accepts(Object? value) => switch (type) {
    NoteFieldType.text =>
      value is String &&
          value.length <= 240 &&
          (!required || value.trim().isNotEmpty),
    NoteFieldType.integer => value is int && value >= min && value <= max,
    NoteFieldType.number =>
      value is num && value.isFinite && value >= min && value <= max,
    NoteFieldType.select => options.contains(value),
    NoteFieldType.checkbox => value is bool,
    NoteFieldType.date =>
      value is String &&
          RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(value) &&
          DateTime.tryParse(
                '${value}T00:00:00Z',
              )?.toIso8601String().split('T').first ==
              value,
  };
}

typedef NoteRecord = Map<String, Object>;

class NoteCollection {
  NoteCollection._(
    this.name,
    this.fields,
    this.items,
    this._offset,
    this._before,
    this._indent,
    this._line,
  );
  static const maxItems = 100;
  final String name;
  final List<NoteField> fields;
  final List<NoteRecord> items;
  final int _offset;
  final String _before;
  final String _indent;
  final int? _line;

  factory NoteCollection.parse(String name, Object? data, {int? line}) {
    if (data is! YamlMap) throw FormatException('collections.$name');
    NoteWidget._keys(data, {'fields', 'items'});
    final schema = data['fields'];
    final rows = data['items'];
    if (schema is! YamlMap || schema.isEmpty || schema.length > 12) {
      throw FormatException('$name.fields');
    }
    if (rows is! YamlList ||
        rows.length > maxItems ||
        !(rows.span.text.startsWith('[') || rows.span.text.startsWith('-'))) {
      throw FormatException('$name.items');
    }
    final fields = [
      for (final key in schema.keys)
        NoteField.parse(NoteWidget._name(key, '$name.fields'), schema[key]),
    ];
    final items = <NoteRecord>[];
    for (final row in rows) {
      if (row is! YamlMap || row.length != fields.length) {
        throw FormatException('$name.items');
      }
      final values = <String, Object>{};
      for (final field in fields) {
        final value = row[field.name];
        if (!field.accepts(value)) {
          throw FormatException('$name.items[${items.length}].${field.name}');
        }
        values[field.name] = value;
      }
      items.add(values);
    }
    final start = rows.span.start;
    var before = rows.span.text;
    var indent = '';
    if (rows.style == CollectionStyle.BLOCK) {
      // The span can include comments before the next key. End at the
      // last value instead. A flow list also needs deeper indentation
      // than its key, even if the original dashes were flush with it.
      final last = rows.nodes.last as YamlMap;
      final end = last.style == CollectionStyle.BLOCK
          ? last.nodes.values.last.span.end.offset
          : last.span.end.offset;
      final length = end - start.offset;
      if (length <= 0 || length > before.length) {
        throw FormatException('$name.items');
      }
      before = before.substring(0, length).trimRight();
      if (start.column == data.span.start.column) indent = '  ';
    }
    return NoteCollection._(
      name,
      fields,
      items,
      start.offset,
      before,
      indent,
      line,
    );
  }

  WidgetEdit change({int? index, NoteRecord? record}) {
    final updated = [...items];
    if (record == null) {
      updated.removeAt(index!);
    } else {
      if (record.length != fields.length ||
          fields.any((f) => !f.accepts(record[f.name]))) {
        throw FormatException('$name.items');
      }
      if (index == null) {
        if (items.length >= maxItems) {
          throw FormatException('$name.items > $maxItems');
        }
        updated.add(record);
      } else {
        updated[index] = record;
      }
    }
    return (
      line: _line,
      offset: _offset,
      before: _before,
      after: '$_indent${_encodeData(updated)}',
    );
  }
}

class _Collections {
  _Collections(this._all, this._views);
  final Map<String, NoteCollection> _all;
  final Map<String, NoteView> _views;

  factory _Collections.parse(
    YamlMap root,
    Map<String, Object> state,
    Iterable<String> computed,
    _SharedData shared,
    int? line,
  ) {
    final taken = {...state.keys, ...computed, ...shared.names};
    final definitions = root.containsKey('collections')
        ? root['collections']
        : const {};
    if (definitions is! Map || definitions.length > 4) {
      throw const FormatException('collections');
    }
    final collections = <String, NoteCollection>{};
    for (final key in definitions.keys) {
      final name = NoteWidget._name(key, 'collections');
      if (!taken.add(name)) throw FormatException('collections.$name');
      collections[name] = NoteCollection.parse(
        name,
        definitions[key],
        line: line,
      );
    }
    final views = {
      ...shared.collections._views,
      for (final table in collections.values) table.name: NoteView._all(table),
    };
    collections.addAll(shared.collections._all);
    if (root.containsKey('views')) {
      final sources = root['views'];
      if (sources is! YamlMap || sources.length > 8) {
        throw const FormatException('views');
      }
      for (final key in sources.keys) {
        final name = NoteWidget._name(key, 'views');
        final config = sources[name];
        if (!taken.add(name) || config is! YamlMap) {
          throw FormatException('views.$name');
        }
        final table = collections[config['collection']];
        if (table == null) throw FormatException('views.$name.collection');
        views[name] = NoteView._parse(table, config, state);
      }
    }
    return _Collections(collections, views);
  }

  NoteCollection get(Object? name) =>
      _all[name] ?? (throw const FormatException('collection'));

  NoteView view(Object? name) =>
      _views[name] ?? (throw const FormatException('collection'));

  num aggregate(String operation, String collection, String? field) =>
      view(collection).aggregate(operation, field);
}
