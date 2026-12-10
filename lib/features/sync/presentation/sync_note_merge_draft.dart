import 'dart:convert';
import 'dart:math' as math;

import 'sync_text_merge.dart';

class SyncNoteMergeRow {
  SyncNoteMergeRow(this.block, this.line, this.values, this.numbers)
    : id = numbers.map((number) => number?.toString() ?? '_').join(':');
  final int block, line;
  final List<String?> values;
  final List<int?> numbers;
  final String id;
  bool get changed => values.skip(1).any((value) => value != values.first);
}

class SyncNoteMergeDraft {
  SyncNoteMergeDraft(List<String> texts, {String? baseText})
    : merge = SyncTextMerge(texts, baseText: baseText) {
    rows = [
      for (final (block, part) in merge.blocks.indexed)
        for (
          var line = 0;
          line < part.versions.map((lines) => lines.length).reduce(math.max);
          line++
        )
          SyncNoteMergeRow(
            block,
            line,
            [
              for (final lines in part.versions)
                line < lines.length ? lines[line] : null,
            ],
            [
              for (final (source, lines) in part.versions.indexed)
                line < lines.length ? part.starts[source] + line + 1 : null,
            ],
          ),
    ];
    final automatic = merge.automaticSources();
    for (final row in rows) {
      if (!row.changed) continue;
      if (automatic.containsKey(row.block)) {
        choices[row.id] = automatic[row.block];
      } else {
        conflicts.add(row.id);
      }
    }
    _render();
  }

  final SyncTextMerge merge;
  late final List<SyncNoteMergeRow> rows;
  final choices = <String, int?>{};
  final conflicts = <String>{};
  String text = '';
  String? overrideText;
  bool get edited => overrideText != null;
  int get unresolvedCount =>
      conflicts.where((id) => !choices.containsKey(id)).length;
  bool get canApply => unresolvedCount == 0;
  bool isUnresolved(SyncNoteMergeRow row) =>
      row.changed && !choices.containsKey(row.id);

  void cycle(SyncNoteMergeRow row) {
    if (!choices.containsKey(row.id) || choices[row.id] == null) {
      choices[row.id] = 0;
    } else {
      final source = choices[row.id]!;
      choices[row.id] = source + 1 < row.values.length ? source + 1 : null;
    }
    overrideText = null;
    _render();
  }

  void reset(SyncNoteMergeRow row) {
    if (!conflicts.contains(row.id)) return;
    choices.remove(row.id);
    overrideText = null;
    _render();
  }

  void acceptAll(int source) {
    for (final id in conflicts) {
      choices[id] = source;
    }
    overrideText = null;
    _render();
  }

  void edit(String value) {
    overrideText = value;
    text = value;
  }

  List<({String text, String? origin})> preview({
    required String unresolvedLabel,
  }) {
    if (overrideText case final override?) {
      return [
        for (final line in syncMergeTextLines(override))
          (text: line, origin: null),
      ];
    }
    final result = <({String text, String? origin})>[];
    for (final row in rows) {
      if (!row.changed) {
        if (row.values.first case final value?) {
          result.add((text: value, origin: null));
        }
      } else if (isUnresolved(row)) {
        result.add((text: unresolvedLabel, origin: 'pending'));
      } else if (choices[row.id] case final source?) {
        if (row.values[source] case final value?) {
          result.add((text: value, origin: String.fromCharCode(65 + source)));
        }
      } else {
        final seen = <String>{};
        for (final value in row.values.nonNulls) {
          if (seen.add(value)) result.add((text: value, origin: 'merge'));
        }
      }
    }
    return result;
  }

  void _render() {
    final lines = <String>[];
    for (final row in rows) {
      if (!row.changed) {
        if (row.values.first case final value?) lines.add(value);
        continue;
      }
      if (isUnresolved(row)) continue;
      final source = choices[row.id];
      if (source != null) {
        if (row.values[source] case final value?) lines.add(value);
      } else {
        lines.addAll(row.values.nonNulls.toSet());
      }
    }
    text = merge.joinLines(lines);
  }

  String encode(List<String> heads) => jsonEncode({
    'heads': heads,
    'choices': choices,
    'override': overrideText,
  });

  bool restore(String saved, List<String> heads) {
    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      final ids = (data['heads'] as List).cast<String>();
      if (ids.length != heads.length ||
          ids.indexed.any((entry) => entry.$2 != heads[entry.$1])) {
        return false;
      }
      final restored = (data['choices'] as Map).cast<String, dynamic>();
      final known = {for (final row in rows) row.id: row};
      if (restored.entries.any(
        (entry) =>
            !known.containsKey(entry.key) ||
            entry.value != null &&
                (entry.value is! int ||
                    entry.value < 0 ||
                    entry.value >= known[entry.key]!.values.length),
      )) {
        return false;
      }
      final override = data['override'];
      if (override != null && override is! String) return false;
      choices.addAll(restored.cast<String, int?>());
      _render();
      if (override is String && canApply) edit(override);
      return true;
    } on Object {
      return false;
    }
  }
}
