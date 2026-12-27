part of 'note_widget.dart';

int _compare(Object a, Object b) => switch (a) {
  num() => a.compareTo(b as num),
  bool() => a == b ? 0 : (a ? 1 : -1),
  _ => (a as String).toLowerCase().compareTo((b as String).toLowerCase()),
};

typedef NoteSort = ({String field, bool descending});

/// Indices always address the original YAML sequence, including duplicate rows.
class NoteView {
  NoteView._(this.collection, this.indices, this.sort);
  final NoteCollection collection;
  final List<int> indices;
  final NoteSort? sort;

  factory NoteView._all(NoteCollection table) =>
      NoteView._(table, List.generate(table.items.length, (i) => i), null);

  factory NoteView._parse(
    NoteCollection table,
    YamlMap config,
    Map<String, Object> state,
  ) {
    NoteWidget._keys(config, {'collection', 'filters', 'sort'});
    final fields = {for (final field in table.fields) field.name: field};
    final indices = List.generate(table.items.length, (i) => i);
    if (config.containsKey('filters')) {
      final filters = config['filters'];
      if (filters is! YamlList || filters.length > 12) {
        throw const FormatException('filters');
      }
      for (final filter in filters) {
        if (filter is! YamlMap) throw const FormatException('filters');
        NoteWidget._keys(filter, {'field', 'op', 'value', 'bind'});
        final field = fields[filter['field']];
        if (field == null ||
            filter.containsKey('value') == filter.containsKey('bind')) {
          throw const FormatException('filters · field / value / bind');
        }
        final op = filter['op'];
        final bound = filter.containsKey('bind');
        final value = bound ? state[filter['bind']] : filter['value'];
        final string =
            field.type == NoteFieldType.text ||
            field.type == NoteFieldType.select;
        final valid = switch (field.type) {
          NoteFieldType.text ||
          NoteFieldType.select => value is String && value.length <= 240,
          NoteFieldType.number || NoteFieldType.integer =>
            value is num && value.isFinite && value.abs() <= NoteWidget._limit,
          NoteFieldType.date => field.accepts(value) || (bound && value == ''),
          NoteFieldType.checkbox => value is bool,
        };
        if (!valid || value == null) {
          throw FormatException('filters.${field.name} · value');
        }
        if (op != 'eq' &&
            op != 'ne' &&
            !(op == 'contains' && string) &&
            !(const {'lt', 'lte', 'gt', 'gte'}.contains(op) &&
                (field.type == NoteFieldType.date || value is num))) {
          throw FormatException('filters.${field.name} · op');
        }
        if (bound && value == '') continue;
        indices.retainWhere((index) {
          final actual = table.items[index][field.name]!;
          return switch (op) {
            'eq' => actual == value,
            'ne' => actual != value,
            'contains' => (actual as String).toLowerCase().contains(
              (value as String).toLowerCase(),
            ),
            'lt' => _compare(actual, value) < 0,
            'lte' => _compare(actual, value) <= 0,
            'gt' => _compare(actual, value) > 0,
            'gte' => _compare(actual, value) >= 0,
            _ => throw StateError('filters'),
          };
        });
      }
    }
    NoteSort? sort;
    if (config.containsKey('sort')) {
      final spec = config['sort'];
      if (spec is! YamlMap) throw const FormatException('sort');
      NoteWidget._keys(spec, {'field', 'order'});
      final field = fields[spec['field']];
      final order = spec.containsKey('order') ? spec['order'] : 'asc';
      if (field == null || (order != 'asc' && order != 'desc')) {
        throw const FormatException('sort · field / order');
      }
      sort = (field: field.name, descending: order == 'desc');
    }
    return NoteView._(table, indices, sort);
  }

  List<int> rows({String query = '', NoteSort? overrideSort}) {
    final search = query.trim().toLowerCase();
    final rows = [
      for (final i in indices)
        if (search.isEmpty ||
            collection.items[i].values.any(
              (v) => v.toString().toLowerCase().contains(search),
            ))
          i,
    ];
    final spec = overrideSort ?? sort;
    if (spec == null) return rows.reversed.toList();
    rows.sort((a, b) {
      final d = _compare(
        collection.items[a][spec.field]!,
        collection.items[b][spec.field]!,
      );
      if (d == 0) return a.compareTo(b);
      return spec.descending ? -d : d;
    });
    return rows;
  }

  void _validateMetric(String op, Object? field) {
    if (op == 'count' && field == null) return;
    if ((op != 'sum' && op != 'avg') ||
        !collection.fields.any(
          (f) =>
              f.name == field &&
              (f.type == NoteFieldType.integer ||
                  f.type == NoteFieldType.number),
        )) {
      throw FormatException('${collection.name}.$field · number');
    }
  }

  num aggregate(String operation, String? field) {
    _validateMetric(operation, field);
    return _reduce(indices, operation, field);
  }

  num _reduce(List<int> group, String op, String? field) {
    if (op == 'count') return group.length;
    final total = group.fold<num>(
      0,
      (sum, i) => sum + (collection.items[i][field] as num),
    );
    return op == 'avg' && group.isNotEmpty ? total / group.length : total;
  }
}

enum NoteChartKind { bar, line, pie, donut }

typedef NotePoint = ({Object key, num value});

final class NoteChart extends NoteControl {
  NoteChart._(this.label, this.kind, this.points);
  final String label;
  final NoteChartKind kind;
  final List<NotePoint> points;

  factory NoteChart.parse(YamlMap item, NoteView view, String label) {
    final kind = NoteChartKind.values.firstWhere(
      (k) => k.name == item['kind'],
      orElse: () => throw const FormatException('chart.kind'),
    );
    final op = NoteWidget._string(item, 'aggregate');
    final field = item['field'];
    if (op == 'count' && item.containsKey('field')) {
      throw const FormatException('chart.count · field');
    }
    view._validateMetric(op, field);
    final groupBy = NoteWidget._string(item, 'groupBy');
    if (!view.collection.fields.any((f) => f.name == groupBy)) {
      throw const FormatException('chart.groupBy');
    }
    final order = item.containsKey('order')
        ? item['order']
        : (kind == NoteChartKind.line ? 'labelAsc' : 'valueDesc');
    if (!const {
      'labelAsc',
      'labelDesc',
      'valueAsc',
      'valueDesc',
    }.contains(order)) {
      throw const FormatException('chart.order');
    }
    final groups = <Object, List<int>>{};
    for (final i in view.indices) {
      final key = view.collection.items[i][groupBy]!;
      (groups[key] ??= []).add(i);
    }
    final points = <NotePoint>[
      for (final entry in groups.entries)
        (key: entry.key, value: view._reduce(entry.value, op, field)),
    ];
    points.sort((a, b) {
      final names = _compare(a.key, b.key);
      if (order == 'labelAsc') return names;
      if (order == 'labelDesc') return -names;
      final d = a.value.compareTo(b.value);
      return d == 0 ? names : (order == 'valueDesc' ? -d : d);
    });
    return NoteChart._(label, kind, points);
  }
}
