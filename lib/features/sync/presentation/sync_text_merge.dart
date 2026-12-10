import 'sync_text_difference.dart';

/// Complete lines, including their original line endings.
List<String> syncMergeTextLines(String text) => RegExp(
  r'[^\n]*\n|[^\n]+$',
).allMatches(text).map((match) => match[0]!).toList();

class SyncTextMergeBlock {
  SyncTextMergeBlock(
    this.starts,
    this.versions, {
    required this.changed,
    this.base,
  });

  final List<int> starts;
  final List<List<String>> versions;
  final bool changed;
  final List<String>? base;
}

typedef SyncMergeLine = ({int block, int source, int line});

class SyncTextMerge {
  SyncTextMerge(List<String> texts, {String? baseText})
    : blocks = baseText == null ? _blocks(texts) : _withBase(baseText, texts),
      lineEnding = texts.first.contains('\r\n') ? '\r\n' : '\n';

  final List<SyncTextMergeBlock> blocks;
  final String lineEnding;

  static List<SyncTextMergeBlock> _withBase(String base, List<String> texts) {
    final result = <SyncTextMergeBlock>[];
    for (final part in _blocks([base, ...texts])) {
      final aligned = part.versions.every(
        (lines) => lines.length == part.versions.first.length,
      );
      final count = aligned ? part.versions.first.length : 1;
      for (var line = 0; line < count; line++) {
        final versions = [
          for (final lines in part.versions.skip(1))
            aligned ? [lines[line]] : lines,
        ];
        result.add(
          SyncTextMergeBlock(
            [
              for (final start in part.starts.skip(1))
                start + (aligned ? line : 0),
            ],
            versions,
            changed: versions
                .skip(1)
                .any((lines) => lines.join() != versions.first.join()),
            base: aligned ? [part.versions.first[line]] : part.versions.first,
          ),
        );
      }
    }
    return result;
  }

  Map<int, int> automaticSources() => {
    for (final (index, block) in blocks.indexed)
      if (block.changed && block.base != null)
        if ({
              for (final lines in block.versions)
                if (lines.join() != block.base!.join()) lines.join(),
            }.length ==
            1)
          index: block.versions.indexWhere(
            (lines) => lines.join() != block.base!.join(),
          ),
  };

  Set<SyncMergeLine> initialSelection() => {
    for (final (block, part) in blocks.indexed)
      if (part.changed)
        for (var line = 0; line < part.versions.first.length; line++)
          (block: block, source: 0, line: line),
  };

  String render(Set<SyncMergeLine> selection) {
    final lines = <String>[
      for (final (block, part) in blocks.indexed)
        if (!part.changed)
          ...part.versions.first
        else
          for (final (source, values) in part.versions.indexed)
            for (final (line, value) in values.indexed)
              if (selection.contains((
                block: block,
                source: source,
                line: line,
              )))
                value,
    ];
    return joinLines(lines);
  }

  String joinLines(List<String> lines) {
    final result = StringBuffer();
    for (final (index, line) in lines.indexed) {
      result.write(line);
      if (index < lines.length - 1 && !line.endsWith('\n')) {
        result.write(lineEnding);
      }
    }
    return result.toString();
  }

  static List<SyncTextMergeBlock> _blocks(List<String> texts) {
    if (texts.length < 2) {
      throw ArgumentError('At least two versions are required.');
    }
    final versions = texts.map(syncMergeTextLines).toList();
    final matches = [
      for (final other in versions.skip(1))
        {
          for (final pair in syncTextLineMatches(versions.first, other))
            pair.$1: pair.$2,
        },
    ];
    final blocks = <SyncTextMergeBlock>[];
    var cursors = List<int>.filled(versions.length, 0);
    void addUntil(List<int> ends, {required bool changed}) {
      if (ends.indexed.every((entry) => entry.$2 == cursors[entry.$1])) return;
      final values = [
        for (final (source, lines) in versions.indexed)
          lines.sublist(cursors[source], ends[source]),
      ];
      if (!changed && blocks.isNotEmpty && !blocks.last.changed) {
        for (var source = 0; source < values.length; source++) {
          blocks.last.versions[source].addAll(values[source]);
        }
      } else {
        blocks.add(SyncTextMergeBlock(cursors, values, changed: changed));
      }
      cursors = ends;
    }

    for (var line = 0; line < versions.first.length; line++) {
      if (matches.every((source) => source.containsKey(line))) {
        final positions = [line, for (final source in matches) source[line]!];
        addUntil(positions, changed: true);
        addUntil([
          for (final position in positions) position + 1,
        ], changed: false);
      }
    }
    addUntil([for (final lines in versions) lines.length], changed: true);
    return blocks;
  }
}
