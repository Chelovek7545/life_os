import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'widget_formulas.dart';

part 'widget_collections.dart';
part 'widget_document.dart';
part 'widget_views.dart';

/// The offset belongs to the source block. A null line denotes a standalone file.
typedef WidgetEdit = ({int? line, int offset, String before, String after});

class _Variable {
  _Variable(this.node, this.line);
  final YamlNode node;
  final int? line;
  Object get value => node.value;

  WidgetEdit? edit(Object next) {
    final before = NoteWidget._literal(node);
    if (value == next ||
        (next is int &&
            (next < -NoteWidget._limit || next > NoteWidget._limit))) {
      return null;
    }
    return (
      line: line,
      offset: node.span.start.offset,
      before: before,
      after: _encodeData(next),
    );
  }
}

sealed class NoteControl {}

final class NoteLabel extends NoteControl {
  NoteLabel(this.text);
  final String text;
}

final class NoteProgress extends NoteControl {
  NoteProgress(this.value, this.target);
  final num value;
  final num target;
}

final class NoteButton extends NoteControl {
  NoteButton(this.label, this.edit);
  final String label;
  final WidgetEdit? edit;
}

final class NoteCheck extends NoteControl {
  NoteCheck(this.label, this.checked, this.edit);
  final String label;
  final bool checked;
  final WidgetEdit? edit;
}

final class NoteRow extends NoteControl {
  NoteRow(this.children);
  final List<NoteControl> children;
}

class NoteWidget {
  NoteWidget._(this.title, this.color, this.children, [this._published]);
  final _SharedData? _published;

  final String title;
  final String color;
  final List<NoteControl> children;

  static const maxLength = 16384;
  static const _limit = 1000000000;
  static final _identifier = RegExp(r'^[a-zA-Z_][a-zA-Z_0-9]{0,39}$');

  factory NoteWidget.parse(String yaml) => _parse(_load(yaml));

  static YamlMap _load(String yaml) {
    if (yaml.length > maxLength) throw const FormatException('> 16384');
    // Do not allow an imported template to close its enclosing Markdown fence.
    if (RegExp(r'^ {0,3}`{3,}', multiLine: true).hasMatch(yaml)) {
      throw const FormatException('```');
    }
    try {
      final root = loadYamlNode(yaml);
      if (root is! YamlMap) throw const FormatException('YAML');
      return root;
    } on YamlException catch (error) {
      throw FormatException('YAML · ${(error.span?.start.line ?? 0) + 1}');
    } on StackOverflowError {
      throw const FormatException('YAML');
    }
  }

  static NoteWidget _parse(
    YamlMap root, {
    int? line,
    _SharedData Function(String)? lookup,
  }) {
    final title = _string(root, 'title');
    final color = root.containsKey('color') ? _string(root, 'color') : 'orange';
    if (!const {'orange', 'purple', 'pink', 'blue', 'green'}.contains(color)) {
      throw const FormatException('color');
    }
    if (root.containsKey('id')) _string(root, 'id');
    if (root['type'] == 'counter') {
      _keys(root, {'type', 'id', 'title', 'color', 'value', 'step', 'target'});
      final value = _integer(root['value'], 'value');
      final step = root.containsKey('step')
          ? _positive(root['step'], 'step')
          : 1;
      final target = root.containsKey('target')
          ? _positive(root['target'], 'target')
          : null;
      if (value < 0) throw const FormatException('value');
      final node = _Variable(root.nodes['value']!, line);
      return NoteWidget._(title, color, [
        NoteLabel(target == null ? '$value' : '$value / $target'),
        if (target != null) NoteProgress(value, target),
        NoteRow([
          NoteButton('−$step', node.edit((value - step).clamp(0, _limit))),
          NoteButton('+$step', node.edit(value + step)),
        ]),
      ]);
    }
    if (root['type'] != 'card') throw const FormatException('type');
    _keys(root, {
      'type',
      'id',
      'share',
      'use',
      'title',
      'color',
      'state',
      'computed',
      'collections',
      'views',
      'children',
    });
    final state = root['state'];
    if (state is! YamlMap || state.length > 32) {
      throw const FormatException('state');
    }
    final shared = _SharedData.imports(root, lookup);
    final variables = {...shared.variables};
    for (final name in state.keys) {
      final key = _name(name, 'state');
      if (shared.names.contains(key)) throw FormatException('state.$key · use');
      final node = state.nodes[key]!;
      if (node.value is! bool && node.value is! String) {
        _integer(node.value, 'state.$key');
      }
      _literal(node);
      variables[key] = _Variable(node, line);
    }

    final definitions = <String, String>{};
    if (root.containsKey('computed')) {
      final computed = root['computed'];
      if (computed is! YamlMap || computed.length > 32) {
        throw const FormatException('computed');
      }
      for (final name in computed.keys) {
        final key = _name(name, 'computed');
        if (shared.names.contains(key)) {
          throw FormatException('computed.$key · use');
        }
        definitions[key] = _string(computed, key);
      }
    }
    final values = variables.map((name, node) => MapEntry(name, node.value));
    final collections = _Collections.parse(
      root,
      values,
      definitions.keys,
      shared,
      line,
    );
    final formulas = WidgetFormulas(
      {...values, ...shared.computed},
      definitions,
      aggregate: collections.aggregate,
    );
    final controls = _CardControls(variables, formulas, collections);
    return NoteWidget._(
      formulas.interpolate(title, 'title'),
      color,
      controls.parse(root['children']),
      root.containsKey('share')
          ? _SharedData(variables, {
              for (final key in definitions.keys) key: formulas.resolve(key),
            }, collections)
          : null,
    );
  }

  static String _name(Object? name, String field) {
    if (name is! String ||
        !_identifier.hasMatch(name) ||
        name == 'true' ||
        name == 'false') {
      throw FormatException('$field · name');
    }
    return name;
  }

  static void _keys(YamlMap map, Set<String> allowed) {
    for (final key in map.keys) {
      if (key is! String) throw const FormatException('YAML');
      if (!allowed.contains(key)) throw FormatException(key);
    }
  }

  static String _string(YamlMap map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty || value.length > 240) {
      throw FormatException(key);
    }
    return value;
  }

  static int _integer(Object? value, String key) {
    if (value is! int || value < -_limit || value > _limit) {
      throw FormatException(key);
    }
    return value;
  }

  static int _positive(Object? value, String key) {
    final number = _integer(value, key);
    if (number <= 0) throw FormatException(key);
    return number;
  }

  static String _literal(YamlNode node) {
    final literal = node.span.text;
    if (node.value case final String text) {
      if (text.length > 240 ||
          literal.contains('\n') ||
          !(literal.startsWith('"') || literal.startsWith("'"))) {
        throw const FormatException('state · "text"');
      }
      return literal;
    }
    if (literal != node.value.toString()) {
      throw const FormatException('0 / true / false');
    }
    return literal;
  }
}

class _CardControls {
  _CardControls(this.state, this.formulas, this.collections);

  final Map<String, _Variable> state;
  final WidgetFormulas formulas;
  final _Collections collections;
  int _count = 0;

  List<NoteControl> parse(
    Object? items, {
    bool row = false,
    bool active = true,
  }) {
    if (items is! YamlList || items.isEmpty) {
      throw const FormatException('children');
    }
    final children = <NoteControl>[];
    for (final item in items) {
      if (++_count > 48 || item is! YamlMap) {
        throw const FormatException('children · 48');
      }
      final visible = _condition(item, 'visibleWhen', active) && active;
      final child = _control(item, row, visible);
      if (visible && !(child is NoteRow && child.children.isEmpty)) {
        children.add(child);
      }
    }
    return children;
  }

  Object? _value(YamlMap map, String field, bool active) {
    final value = map[field];
    return value is String
        ? formulas.evaluate(value, field, active: active)
        : value;
  }

  bool _condition(YamlMap item, String field, bool active) {
    if (!item.containsKey(field)) return true;
    final value = _value(item, field, active);
    if (value is! bool) throw FormatException('$field · bool');
    return value;
  }

  _Variable _writable(Object? name) {
    final node = state[name];
    if (node == null) throw const FormatException('state · bind');
    return node;
  }

  NoteControl _control(YamlMap item, bool row, bool visible) {
    void keys(Set<String> fields) =>
        NoteWidget._keys(item, {'type', 'visibleWhen', ...fields});
    String text(String key) => formulas.interpolate(
      NoteWidget._string(item, key),
      key,
      active: visible,
    );
    switch (item['type']) {
      case 'input' when !row:
        keys({'bind', 'label', 'min', 'max', 'required', 'enabledWhen'});
        final name = NoteWidget._name(item['bind'], 'input.bind');
        final node = _writable(name);
        final field = NoteField.input(name, text('label'), node.value, item);
        return NoteInput._(
          field,
          node,
          _condition(item, 'enabledWhen', visible),
        );
      case 'form' when !row:
        keys({'collection', 'label', 'enabledWhen'});
        return NoteForm(
          text('label'),
          collections.get(item['collection']),
          _condition(item, 'enabledWhen', visible),
        );
      case 'list' when !row:
        keys({'collection', 'enabledWhen'});
        return NoteEntries(
          collections.view(item['collection']),
          _condition(item, 'enabledWhen', visible),
        );
      case 'chart' when !row:
        keys({
          'collection',
          'kind',
          'label',
          'groupBy',
          'aggregate',
          'field',
          'order',
        });
        return NoteChart.parse(
          item,
          collections.view(item['collection']),
          text('label'),
        );
      case 'row' when !row:
        keys({'children'});
        return NoteRow(parse(item['children'], row: true, active: visible));
      case 'text':
        keys({'value'});
        return NoteLabel(text('value'));
      case 'progress' when !row:
        keys({'bind', 'value', 'target'});
        if (item.containsKey('bind') == item.containsKey('value')) {
          throw const FormatException('progress · bind / value');
        }
        final value = item.containsKey('bind')
            ? formulas.resolve(NoteWidget._string(item, 'bind'))
            : _value(item, 'value', visible);
        final target = _value(item, 'target', visible);
        if (value is! num || !value.isFinite) {
          throw const FormatException('progress · value');
        }
        if (target is! num || !target.isFinite || (visible && target <= 0)) {
          throw const FormatException('progress · target');
        }
        return NoteProgress(value, target);
      case 'checkbox':
        keys({'bind', 'label', 'enabledWhen'});
        final node = _writable(item['bind']);
        final checked = node.value;
        if (checked is! bool) throw const FormatException('checkbox · bind');
        final enabled = _condition(item, 'enabledWhen', visible);
        return NoteCheck(
          text('label'),
          checked,
          enabled ? node.edit(!checked) : null,
        );
      case 'button':
        keys({'label', 'action', 'enabledWhen'});
        final enabled = _condition(item, 'enabledWhen', visible) && visible;
        return NoteButton(text('label'), _action(item['action'], enabled));
      default:
        throw const FormatException('children · type');
    }
  }

  WidgetEdit? _action(Object? action, bool enabled) {
    if (action is! YamlMap) throw const FormatException('action');
    final increment = action.containsKey('increment');
    final operation = increment ? 'increment' : 'set';
    final argument = increment ? 'by' : 'value';
    NoteWidget._keys(action, {operation, argument});
    final node = _writable(action[operation]);
    final next = _value(action, argument, enabled);
    final current = node.value;
    if (!increment && current is bool && next is bool) {
      return enabled ? node.edit(next) : null;
    }
    if (!increment &&
        current is String &&
        next is String &&
        next.length <= 240) {
      return enabled ? node.edit(next) : null;
    }
    if (current is! int || next is! num || !next.isFinite) {
      throw FormatException('$operation · $argument');
    }
    if (!enabled) return null;
    if (next != next.truncateToDouble()) {
      throw FormatException('$argument · int');
    }
    final amount = NoteWidget._integer(next.toInt(), argument);
    return node.edit(increment ? current + amount : amount);
  }
}
