import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:sync_plugin/sync_logic.dart';

class SyncCancelButton extends StatelessWidget {
  const SyncCancelButton({
    super.key,
    required this.control,
    required this.state,
    required this.isCurrent,
  });

  final LocalSyncControl control;
  final LocalSyncState state;
  final bool Function() isCurrent;

  @override
  Widget build(BuildContext context) {
    final generation = control.generation;
    return OutlinedButton.icon(
      onPressed: !isCurrent() || !state.canCancel || state.cancelling
          ? null
          : () async {
              if (!isCurrent() || control.generation != generation) return;
              try {
                await control.cancelSynchronization();
              } catch (_) {
                if (!context.mounted ||
                    !isCurrent() ||
                    control.generation != generation) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.l10n.syncCancelFailed)),
                );
              }
            },
      icon: const Icon(Icons.stop_circle_outlined),
      label: Text(
        state.cancelling
            ? context.l10n.syncCancelling
            : context.l10n.syncCancel,
      ),
    );
  }
}
