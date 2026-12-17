import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';

class SyncPulseLayouts {
  const SyncPulseLayouts(this.journal, this.layouts);

  static const _scope = 'pulse-board-layouts';
  final DriftSyncStore journal;
  final PulseBoardLayoutStore layouts;

  Future<void> reconcile() => layouts.runExclusive(() async {
    final current = await layouts.read();
    final plans = await journal.stageExternalNotes('pulseLayout', [
      (
        scope: _scope,
        idPrefix: SyncPulseLayout.id,
        payloads: {
          if (current != null)
            SyncPulseLayout.id: SyncPulseLayout.encode(current.toJson()),
        },
        captureDeletes: false,
      ),
    ]);
    for (final plan in plans) {
      final settings = PulseBoardLayouts.decode(
        SyncPulseLayout.decode(plan.target.payload!),
        strict: true,
      );
      if (settings == null) {
        throw const FormatException('Invalid Pulse layout grid.');
      }
      await layouts.write(settings);
      await journal.checkpointNote(plan.scope, plan.target);
    }
  });
}
