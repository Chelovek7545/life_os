import 'package:life_os/features/settings/annual_focus_store.dart';
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';

class SyncAnnualFocusSelections {
  const SyncAnnualFocusSelections(this.journal, this.selections);

  static const _scope = 'pulse-annual-focus';
  final DriftSyncStore journal;
  final AnnualFocusStore selections;

  Future<void> reconcile() => selections.runExclusive(() async {
    final current = await selections.read();
    final plans = await journal.stageExternalNotes('annualFocus', [
      (
        scope: _scope,
        idPrefix: null,
        payloads: {
          for (final entry in current.entries)
            entry.key.toString(): SyncAnnualFocus(
              entry.key,
              entry.value,
            ).encode(),
        },
        captureDeletes: false,
      ),
    ]);
    for (final plan in plans) {
      final selection = SyncAnnualFocus.decode(plan.target.payload!);
      await selections.write(selection.year, selection.goalIds);
      await journal.checkpointNote(plan.scope, plan.target);
    }
  });
}
