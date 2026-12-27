import 'dart:math' as math;

typedef CollectionAggregate =
    num Function(String operation, String collection, String? field);

/// One scope per render. Values never outlive their source YAML and resolving a
/// computed name twice does not evaluate its dependencies twice.
class WidgetFormulas {
  WidgetFormulas(Map<String, Object> state, this._definitions, {this.aggregate})
    : _values = {...state} {
    for (final name in _definitions.keys) {
      if (state.containsKey(name)) {
        throw FormatException('computed.$name = state.$name');
      }
      resolve(name);
    }
  }

  final Map<String, String> _definitions;
  final CollectionAggregate? aggregate;
  final Map<String, Object> _values;
  final _pending = <String>{};

  Object resolve(String name) {
    final cached = _values[name];
    if (cached != null) return cached;
    final expression = _definitions[name];
    if (expression == null) throw FormatException('$name ?');
    if (!_pending.add(name)) {
      throw FormatException('computed · ${[..._pending, name].join(' → ')}');
    }
    final result = evaluate(expression, 'computed.$name');
    _pending.remove(name);
    return _values[name] = result;
  }

  Object evaluate(String source, String field, {bool active = true}) {
    var expression = source.trim();
    if (expression.startsWith(r'${') && expression.endsWith('}')) {
      expression = expression.substring(2, expression.length - 1);
    }
    try {
      return _Expression(expression, resolve, aggregate).parse(active);
    } on FormatException catch (error) {
      throw FormatException('$field · ${error.message}');
    }
  }

  static final _placeholder = RegExp(r'\$\{([^{}]*)\}');

  String interpolate(String source, String field, {bool active = true}) {
    if (!source.contains(r'${')) return source;
    if (source.replaceAll(_placeholder, '').contains(r'${')) {
      throw FormatException('$field · { }');
    }
    final result = source.replaceAllMapped(_placeholder, (match) {
      final value = evaluate(match[1]!, field, active: active);
      if (value is double) {
        final text = value
            .toStringAsFixed(10)
            .replaceFirst(RegExp(r'\.?0+$'), '');
        return text == '-0' ? '0' : text;
      }
      return value.toString();
    });
    if (result.length > 1024) throw FormatException('$field · > 1024');
    return result;
  }
}

/// Recursive descent over a closed grammar. In inactive branches we still
/// check syntax, types and references, but skip arithmetic (e.g. division by
/// zero in an unselected branch). No functions are dispatched by reflection.
class _Expression {
  _Expression(this.source, this.resolve, this.aggregate);

  final String source;
  final Object Function(String) resolve;
  final CollectionAggregate? aggregate;
  int _position = 0;
  int _depth = 0;
  static final _token = RegExp(
    r'''[a-zA-Z_]\w*|[0-9]+(?:\.[0-9]+)?|'[^'{}\n]*'|"[^"{}\n]*"|==|!=|<=|>=|&&|\|\||[()+*/%,!<>?:-]''',
  );
  static const _precedence = {
    '||': 1,
    '&&': 2,
    '==': 3,
    '!=': 3,
    '<': 4,
    '<=': 4,
    '>': 4,
    '>=': 4,
    '+': 5,
    '-': 5,
    '*': 6,
    '/': 6,
    '%': 6,
  };
  String _current = '';

  Object parse(bool active) {
    if (source.length > 240) throw const FormatException('> 240');
    _advance();
    final value = _read(active);
    if (_current.isNotEmpty) _error();
    return value;
  }

  Never _error([String? expected]) => throw FormatException(
    '${expected ?? _current} · #${_position - _current.length + 1}',
  );

  void _advance() {
    while (_position < source.length && source.codeUnitAt(_position) <= 32) {
      _position++;
    }
    if (_position == source.length) {
      _current = '';
      return;
    }
    final match = _token.matchAsPrefix(source, _position);
    if (match == null) {
      throw FormatException('${source[_position]} · #${_position + 1}');
    }
    _position = match.end;
    _current = match[0]!;
  }

  bool _take(String token) {
    if (_current != token) return false;
    _advance();
    return true;
  }

  void _expect(String token) {
    if (!_take(token)) _error(token);
  }

  Object _read(bool active, [int min = 0]) {
    if (++_depth > 32) throw const FormatException('depth > 32');
    var left = _primary(active);
    while (true) {
      final op = _current;
      final precedence = _precedence[op];
      if (precedence == null || precedence < min) break;
      _advance();
      final skip =
          (op == '&&' && left == false) || (op == '||' && left == true);
      final right = _read(active && !skip, precedence + 1);
      left = _binary(op, left, right, active);
    }
    if (min == 0 && _take('?')) {
      left = _choose(left, active, ':');
    }
    _depth--;
    return left;
  }

  Object _choose(Object condition, bool active, String separator) {
    if (condition is! bool) _error('bool');
    final yes = _read(active && condition);
    _expect(separator);
    final no = _read(active && !condition);
    return condition ? yes : no;
  }

  Object _primary(bool active) {
    if (_take('(')) {
      final value = _read(active);
      _expect(')');
      return value;
    }
    if (_take('!')) return !_boolean(_read(active, 7));
    if (_take('-')) return -_number(_read(active, 7));
    final token = _current;
    if (token.isEmpty) _error('…');
    _advance();
    if (token.startsWith("'") || token.startsWith('"')) {
      return token.substring(1, token.length - 1);
    }
    if (token == 'true' || token == 'false') return token == 'true';
    if (token.codeUnitAt(0) >= 48 && token.codeUnitAt(0) <= 57) {
      return _checked(double.parse(token));
    }
    if (!RegExp(r'^[a-zA-Z_]').hasMatch(token)) _error(token);
    if (!_take('(')) return resolve(token);
    if (token == 'count' || token == 'sum' || token == 'avg') {
      final read = aggregate;
      if (read == null) _error('collections');
      final collection = _current;
      _advance();
      String? field;
      if (token != 'count') {
        _expect(',');
        field = _current;
        _advance();
      }
      _expect(')');
      return read(token, collection, field);
    }
    if (token == 'if') {
      final condition = _read(active);
      _expect(',');
      final result = _choose(condition, active, ',');
      _expect(')');
      return result;
    }
    final args = <double>[];
    do {
      args.add(_number(_read(active)));
    } while (_take(','));
    _expect(')');
    if (!active && token == 'clamp' && args.length == 3) return 0;
    return switch ((token, args)) {
      ('abs', [final x]) => x.abs(),
      ('ceil', [final x]) => x.ceil(),
      ('floor', [final x]) => x.floor(),
      ('round', [final x]) => x.round(),
      ('min', [final x, final y]) => math.min(x, y),
      ('max', [final x, final y]) => math.max(x, y),
      ('clamp', [final x, final low, final high]) when low <= high => math.max(
        low,
        math.min(high, x),
      ),
      _ => throw FormatException('$token(…)'),
    };
  }

  static bool _boolean(Object value) =>
      value is bool ? value : throw const FormatException('bool');

  static double _number(Object value) =>
      value is num ? value.toDouble() : throw const FormatException('number');

  static double _checked(double n) {
    if (!n.isFinite || n.abs() > 1e12) throw const FormatException('±10^12');
    return n;
  }

  static Object _binary(String op, Object left, Object right, bool active) {
    if (op == '==') return left == right;
    if (op == '!=') return left != right;
    if (op == '&&' || op == '||') {
      final a = _boolean(left);
      final b = _boolean(right);
      return op == '&&' ? a && b : a || b;
    }
    final a = _number(left);
    final b = _number(right);
    switch (op) {
      case '<':
        return a < b;
      case '<=':
        return a <= b;
      case '>':
        return a > b;
      case '>=':
        return a >= b;
    }
    if (!active) return 0;
    if ((op == '/' || op == '%') && b == 0) throw FormatException('$op 0');
    return _checked(switch (op) {
      '+' => a + b,
      '-' => a - b,
      '*' => a * b,
      '/' => a / b,
      '%' => a % b,
      _ => throw FormatException(op),
    });
  }
}
