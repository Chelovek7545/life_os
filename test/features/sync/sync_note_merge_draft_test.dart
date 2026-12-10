import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/sync/presentation/sync_note_merge_draft.dart';

void main() {
  test(
    'unresolved lines cycle left, right, merge and left with row-wise output',
    () {
      final draft = SyncNoteMergeDraft([
        'head\nA\nA2\nend\n',
        'head\nB\nB2\nend\n',
      ]);
      final changed = draft.rows.where((row) => row.changed).toList();
      expect(draft.unresolvedCount, 2);
      expect(draft.canApply, isFalse);
      draft.cycle(changed[0]);
      expect(draft.text, 'head\nA\nend\n');
      draft.cycle(changed[0]);
      expect(draft.text, 'head\nB\nend\n');
      draft.cycle(changed[0]);
      draft.cycle(changed[1]);
      draft.cycle(changed[1]);
      draft.cycle(changed[1]);
      expect(draft.text, 'head\nA\nB\nA2\nB2\nend\n');
      expect(draft.canApply, isTrue);
      draft.cycle(changed[0]);
      expect(draft.text, 'head\nA\nA2\nB2\nend\n');
      draft.reset(changed[0]);
      expect(draft.unresolvedCount, 1);
    },
  );

  test(
    'equal text stays once when cycling and safe automatic edits are excluded from mass acceptance',
    () {
      final draft = SyncNoteMergeDraft([
        'new\nold\nleft\n',
        'old\nnew\nright\n',
      ], baseText: 'old\nold\noriginal\n');
      expect(draft.conflicts.length, 1);
      expect(draft.text, 'new\nnew\n');
      draft.acceptAll(1);
      expect(draft.text, 'new\nnew\nright\n');
      final equal = SyncNoteMergeDraft(['same\n', 'same\n']);
      for (var index = 0; index < 5; index++) {
        equal.cycle(equal.rows.single);
        expect(equal.text, 'same\n');
        expect(equal.unresolvedCount, 0);
      }
    },
  );

  test(
    'empty lines and absent lines remain distinct and line endings survive',
    () {
      final draft = SyncNoteMergeDraft(['', '\r\nline\r\n']);
      expect(draft.rows.first.values, [null, '\r\n']);
      draft.acceptAll(1);
      expect(draft.text, '\r\nline\r\n');
      draft.acceptAll(0);
      expect(draft.text, '');
      draft.cycle(draft.rows.first);
      expect(draft.text, '\r\n');
    },
  );

  test(
    'draft restore checks immutable heads and retains decisions and manual text',
    () {
      final original = SyncNoteMergeDraft(['left', 'right'])..acceptAll(1);
      original.edit('manual');
      final saved = original.encode(['a', 'b']);
      final restored = SyncNoteMergeDraft(['left', 'right']);
      expect(restored.restore(saved, ['a', 'b']), isTrue);
      expect(restored.text, 'manual');
      expect(restored.canApply, isTrue);
      expect(
        SyncNoteMergeDraft(['left', 'new right']).restore(saved, ['a', 'c']),
        isFalse,
      );
      expect(restored.restore('{invalid', ['a', 'b']), isFalse);
      expect(
        SyncNoteMergeDraft(['right', 'left']).restore(saved, ['b', 'a']),
        isFalse,
      );
    },
  );
}
