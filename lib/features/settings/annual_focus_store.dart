import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AnnualFocusStore {
  AnnualFocusStore({this.keyPrefix = 'pulse_annual_focus_'});

  static const limit = 3;
  final String keyPrefix;
  final _selection = ValueNotifier<Map<int, List<String>>>(const {});
  ValueListenable<Map<int, List<String>>> get selection => _selection;
  Future<void>? _tail;

  Future<T> runExclusive<T>(Future<T> Function() action) {
    final result = _tail?.then((_) => action()) ?? Future<T>.sync(action);
    late final Future<void> tail;
    void release() {
      if (identical(_tail, tail)) _tail = null;
    }

    _tail = tail = result.then<void>(
      (_) => release(),
      onError: (Object _, StackTrace _) => release(),
    );
    return result;
  }

  Future<Map<int, List<String>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final years = <int, List<String>>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(keyPrefix)) continue;
      final year = int.tryParse(key.substring(keyPrefix.length));
      final value = prefs.get(key);
      if (year == null || year < 1 || year > 9999 || value is! List) continue;
      final ids = value
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet();
      if (ids.isNotEmpty || value.isEmpty) {
        years[year] = List.unmodifiable(ids.take(limit));
      }
    }
    return years;
  }

  Future<void> load() => runExclusive(() async {
    _selection.value = Map.unmodifiable({
      for (final entry in (await read()).entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    });
  });

  Future<void> save(int year, List<String> goalIds) =>
      runExclusive(() => write(year, goalIds));

  Future<void> write(int year, List<String> goalIds) async {
    if (year < 1 ||
        year > 9999 ||
        goalIds.length > limit ||
        goalIds.toSet().length != goalIds.length ||
        goalIds.any((id) => id.isEmpty)) {
      throw ArgumentError('Expected a year and up to three distinct goal IDs.');
    }
    final ids = List<String>.unmodifiable(goalIds);
    final prefs = await SharedPreferences.getInstance();
    // Keep an explicit empty selection so a cleared year can sync.
    if (!await prefs.setStringList('$keyPrefix$year', ids)) {
      throw StateError('Could not persist annual focus.');
    }
    final updated = {..._selection.value};
    if (ids.isEmpty) {
      updated.remove(year);
    } else {
      updated[year] = ids;
    }
    _selection.value = Map.unmodifiable(updated);
  }
}
