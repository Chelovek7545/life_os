import 'dart:convert';

class SyncPulseLayout {
  static const id = 'dashboard';

  static String encode(Map<String, Object> layouts) => jsonEncode({
    'id': id,
    'active': layouts['active'],
    'saved': layouts['saved'],
  });

  static Map<String, Object?> decode(String payload) {
    final value = jsonDecode(payload);
    if (value
        case {
          'id': final identity,
          'active': final Map active,
          'saved': final Map saved,
        }
        when identity == id &&
            _isLayout(active) &&
            saved.entries.every(
              (entry) =>
                  entry.key is String &&
                  (entry.key as String).isNotEmpty &&
                  entry.value is Map &&
                  _isLayout(entry.value as Map),
            )) {
      return {'active': active, 'saved': saved};
    }
    throw const FormatException('Invalid Pulse layouts.');
  }

  static bool _isLayout(Map layout) => ['wide', 'narrow'].every((size) {
    final rows = layout[size];
    return rows is List &&
        rows.every(
          (row) => switch (row) {
            [String(), int(), int(), int(), int()] => true,
            _ => false,
          },
        );
  });
}
