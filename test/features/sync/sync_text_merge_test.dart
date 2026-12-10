import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/sync/presentation/sync_text_merge.dart';

void main() {
  test(
    'automatic merging combines adjacent independent edits and keeps overlaps manual',
    () {
      final merge = SyncTextMerge([
        'left one\nold two\nleft overlap\n',
        'old one\nright two\nright overlap\n',
      ], baseText: 'old one\nold two\nold overlap\n');
      final choices = merge.initialSelection();
      final automatic = merge.automaticSources();
      expect(automatic.length, 2);
      for (final entry in automatic.entries) {
        choices.removeWhere((line) => line.block == entry.key);
        for (
          var line = 0;
          line < merge.blocks[entry.key].versions[entry.value].length;
          line++
        ) {
          choices.add((block: entry.key, source: entry.value, line: line));
        }
      }
      expect(merge.render(choices), 'left one\nright two\nleft overlap\n');
      expect(SyncTextMerge(['left', 'right']).automaticSources(), isEmpty);
    },
  );

  test('automatic merging handles unilateral insertions and deletions', () {
    for (final texts in [
      ['head\nadded\ntail\n', 'head\ntail\n'],
      ['head\ntail\n', 'head\nadded\ntail\n'],
    ]) {
      final merge = SyncTextMerge(texts, baseText: 'head\ntail\n');
      final selected = <SyncMergeLine>{};
      for (final entry in merge.automaticSources().entries) {
        for (
          var line = 0;
          line < merge.blocks[entry.key].versions[entry.value].length;
          line++
        ) {
          selected.add((block: entry.key, source: entry.value, line: line));
        }
      }
      expect(merge.render(selected), 'head\nadded\ntail\n');
      final deletion = SyncTextMerge(texts, baseText: 'head\nadded\ntail\n');
      final selection = <SyncMergeLine>{};
      for (final entry in deletion.automaticSources().entries) {
        for (
          var line = 0;
          line < deletion.blocks[entry.key].versions[entry.value].length;
          line++
        ) {
          selection.add((block: entry.key, source: entry.value, line: line));
        }
      }
      expect(deletion.render(selection), 'head\ntail\n');
    }
  });
  test('chooses individual lines and keeps common text exactly once', () {
    final merge = SyncTextMerge([
      '# Plan\nLocal\nKeep local\n\n## End\n',
      '# Plan\nRemote\nKeep remote\n\n## End\n',
    ]);
    final selected = merge.initialSelection();
    expect(merge.render(selected), '# Plan\nLocal\nKeep local\n\n## End\n');
    selected.remove((block: 1, source: 0, line: 0));
    selected.add((block: 1, source: 1, line: 0));
    selected.add((block: 1, source: 1, line: 1));
    expect(
      merge.render(selected),
      '# Plan\nKeep local\nRemote\nKeep remote\n\n## End\n',
    );
    selected.clear();
    expect(merge.render(selected), '# Plan\n\n## End\n');
  });

  test(
    'each source reconstructs exactly with empty lines, CRLF and no final newline',
    () {
      for (final texts in [
        ['', 'one\n', 'two'],
        ['a\n\nb\n', 'a\nb\n', '\na\nb\n'],
        [
          '# Заметка\r\n\r\nОдин\r\n',
          '# Заметка\r\nДва\r\n',
          '# Заметка\r\nТри',
        ],
        [
          'same\nrepeat\nsame\nend',
          'same\nsame\nrepeat\nend',
          'repeat\nsame\nend',
        ],
        ['a\nb', 'a\nb\n', 'a\nb\r\n'],
        ['identical\n', 'identical\n', 'identical\n'],
      ]) {
        final merge = SyncTextMerge(texts);
        for (var source = 0; source < texts.length; source++) {
          final selected = <SyncMergeLine>{
            for (final (block, part) in merge.blocks.indexed)
              if (part.changed)
                for (var line = 0; line < part.versions[source].length; line++)
                  (block: block, source: source, line: line),
          };
          expect(merge.render(selected), texts[source]);
        }
      }
    },
  );

  test(
    'combining final lines inserts a boundary without adding a trailing newline',
    () {
      final merge = SyncTextMerge(['first', 'second']);
      expect(
        merge.render({
          (block: 0, source: 0, line: 0),
          (block: 0, source: 1, line: 0),
        }),
        'first\nsecond',
      );
    },
  );

  test('large unrelated notes remain complete when alignment falls back', () {
    final texts = [
      List.generate(1000, (index) => 'local $index\n').join(),
      List.generate(1000, (index) => 'remote $index\n').join(),
    ];
    final merge = SyncTextMerge(texts);
    expect(merge.render(merge.initialSelection()), texts.first);
    expect(
      merge.render({
        for (var line = 0; line < 1000; line++)
          (block: 0, source: 1, line: line),
      }),
      texts.last,
    );
  });
}
