import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../presentation/pulse_board_layout.dart';

class PulseBoardLayouts {
  PulseBoardLayouts(this.active, Map<String, PulseBoardLayout> saved)
    : saved = Map.unmodifiable(saved);

  final PulseBoardLayout active;
  final Map<String, PulseBoardLayout> saved;

  Map<String, Object> toJson() => {
    'active': active.toJson(),
    'saved': {
      for (final name in (saved.keys.toList()..sort()))
        name: saved[name]!.toJson(),
    },
  };

  static PulseBoardLayouts? decode(Object? json, {bool strict = false}) {
    if (json case {'active': final current, 'saved': final Map layouts}) {
      final active = PulseBoardLayout.decode(current);
      if (strict && active == null) return null;
      final saved = <String, PulseBoardLayout>{};
      for (final entry in layouts.entries) {
        final layout = PulseBoardLayout.decode(entry.value);
        if (entry.key case final String name
            when name.isNotEmpty && layout != null) {
          saved[name] = layout;
        } else if (strict) {
          return null;
        }
      }
      if (active == null && saved.isEmpty) return null;
      return PulseBoardLayouts(active ?? PulseBoardLayout.overview, saved);
    }
    return null;
  }
}

class PulseBoardLayoutStore {
  PulseBoardLayoutStore({this.preferenceKey = 'pulse_board_layouts_v1'});

  final String preferenceKey;
  final changes = ValueNotifier<PulseBoardLayouts?>(null);
  Future<void> _tail = Future.value();

  Future<T> runExclusive<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<PulseBoardLayouts?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.get(preferenceKey);
    if (raw is! String) return null;
    try {
      return PulseBoardLayouts.decode(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  Future<void> write(PulseBoardLayouts layouts) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(preferenceKey, jsonEncode(layouts.toJson()))) {
      throw StateError('Could not write Pulse layouts');
    }
    changes.value = layouts;
  }
}
