import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'sync_ui_style.dart';
import 'sync_diff_icon.dart';
import 'package:sync_plugin/sync_logic.dart';

class SyncProgress extends StatelessWidget {
  const SyncProgress({
    super.key,
    required this.run,
    required this.notesNeedFolder,
  });

  final LocalSyncRun? run;
  final bool notesNeedFolder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = run?.phase;
    final transfer = run?.transfer;
    final progress = switch (phase) {
      LocalSyncPhase.complete => 1.0,
      _ when transfer != null => transfer.done / (transfer.total + 1),
      _ => null,
    };
    final (label, icon, tint) = switch (phase) {
      LocalSyncPhase.connecting => (
        context.l10n.syncConnecting,
        Icons.link_rounded,
        context.colors.primary,
      ),
      LocalSyncPhase.transferring => (
        context.l10n.syncTransferring,
        Icons.sync_rounded,
        context.colors.primary,
      ),
      LocalSyncPhase.applying => (
        context.l10n.syncSavingFiles,
        Icons.save_outlined,
        context.colors.primary,
      ),
      LocalSyncPhase.complete => (
        context.l10n.syncCompleted,
        Icons.check_rounded,
        SyncUi.of(context).green,
      ),
      LocalSyncPhase.failed => (
        context.l10n.syncInterrupted,
        Icons.priority_high_rounded,
        theme.colorScheme.error,
      ),
      LocalSyncPhase.cancelled => (
        context.l10n.syncCancelled,
        Icons.stop_circle_outlined,
        theme.colorScheme.onSurfaceVariant,
      ),
      null => (
        context.l10n.syncReady,
        Icons.sync_alt_rounded,
        context.colors.primary,
      ),
    };
    final summary = switch (transfer) {
      SyncTransferProgress(total: 0) when phase == LocalSyncPhase.complete =>
        context.l10n.syncNoNewChanges,
      SyncTransferProgress(total: final total, done: final done)
          when total > 0 =>
        context.l10n.syncProgressCount(done, total),
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tint.withValues(alpha: .24)),
            color: context.colors.surfaceContainer,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              spacing: 14,
              children: [
                SizedBox.square(
                  dimension: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: progress ?? 0,
                        color: tint,
                        backgroundColor: tint.withValues(alpha: .20),
                        strokeWidth: 3,
                        strokeCap: StrokeCap.round,
                        semanticsLabel: context.l10n.syncProgress,
                      ),
                      Center(
                        child:
                            phase == LocalSyncPhase.failed ||
                                phase == LocalSyncPhase.cancelled ||
                                progress == null
                            ? SyncDiffIcon(icon, size: 25, color: tint)
                            : Padding(
                                padding: const EdgeInsets.all(8),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (phase == LocalSyncPhase.complete)
                                        SyncDiffIcon(
                                          icon,
                                          size: 18,
                                          color: tint,
                                        ),
                                      Text(
                                        '${(progress * 100).floor()}%',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: tint,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(label, style: theme.textTheme.titleMedium),
                      if (summary != null)
                        Text(
                          summary,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (run != null || notesNeedFolder)
          for (final section in SyncSection.values)
            _SyncStageRow(
              section: section,
              run: run,
              needsFolder: section == SyncSection.notes && notesNeedFolder,
            ),
      ],
    );
  }
}

(String, IconData) syncSectionAppearance(
  BuildContext context,
  SyncSection section,
) => switch (section) {
  SyncSection.notes => (context.l10n.syncNotes, Icons.description_outlined),
  SyncSection.tasks => (context.l10n.tasks, Icons.check_box_outlined),
  SyncSection.projects => (context.l10n.projects, Icons.layers_outlined),
  SyncSection.graph => (context.l10n.graphSettings, Icons.hub_outlined),
  SyncSection.habits => (context.l10n.habits, Icons.event_repeat_outlined),
  SyncSection.pulseLayout => (
    context.l10n.pulseBoardLayouts,
    Icons.dashboard_outlined,
  ),
  SyncSection.annualFocus => (context.l10n.annualFocus, Icons.track_changes),
  SyncSection.attachments => (
    context.l10n.canvasFiles,
    Icons.perm_media_outlined,
  ),
};

class _SyncStageRow extends StatelessWidget {
  const _SyncStageRow({
    required this.section,
    required this.run,
    required this.needsFolder,
  });

  final SyncSection section;
  final LocalSyncRun? run;
  final bool needsFolder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, icon) = syncSectionAppearance(context, section);
    final phase = run?.phase;
    final total = run?.transfer?.planned[section] ?? 0;
    final done = run?.transfer?.transferred[section] ?? 0;
    final isFileSection =
        section == SyncSection.notes ||
        section == SyncSection.graph ||
        section == SyncSection.pulseLayout ||
        section == SyncSection.annualFocus;
    final wasPlanned = run?.transfer != null;
    final active =
        phase == LocalSyncPhase.applying && isFileSection ||
        phase == LocalSyncPhase.transferring &&
            (run?.transfer?.active.contains(section) ?? false);
    final complete =
        phase == LocalSyncPhase.complete ||
        !isFileSection && total > 0 && done == total;
    final muted = theme.colorScheme.onSurfaceVariant;
    final (status, statusIcon, tint) = switch ((
      needsFolder,
      active,
      complete,
    )) {
      (true, _, _) => (
        context.l10n.syncChooseNotesFolder,
        Icons.folder_open_outlined,
        context.colors.primary,
      ),
      (_, true, _) => (
        context.l10n.syncInProgress,
        Icons.sync_rounded,
        context.colors.primary,
      ),
      _ when total == 0 && wasPlanned => (
        context.l10n.syncUnchanged,
        Icons.remove_rounded,
        muted,
      ),
      (_, _, true) => (
        context.l10n.syncSectionReady,
        Icons.check_circle_outline,
        SyncUi.of(context).green,
      ),
      _
          when phase == LocalSyncPhase.failed ||
              phase == LocalSyncPhase.cancelled =>
        (
          context.l10n.syncSectionInterrupted,
          Icons.remove_circle_outline,
          theme.colorScheme.error,
        ),
      _ when isFileSection && total > 0 && done == total => (
        context.l10n.syncWaitingToSave,
        Icons.drive_file_move_outlined,
        context.colors.primary,
      ),
      _ => (context.l10n.syncWaiting, Icons.circle_outlined, muted),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? context.colors.primary.withValues(alpha: .24)
              : SyncUi.of(context).border,
        ),
        color: context.colors.surfaceContainer,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          spacing: 10,
          children: [
            SyncDiffIcon(
              icon,
              size: 19,
              color: active ? context.colors.primary : muted,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(label, style: theme.textTheme.labelLarge),
                  Text(
                    total > 0
                        ? '$status · ${context.l10n.syncProgressCountShort(done, total)}'
                        : status,
                    style: theme.textTheme.bodySmall?.copyWith(color: tint),
                  ),
                  if (total > 0)
                    LinearProgressIndicator(
                      value: done / total,
                      minHeight: 3,
                      borderRadius: BorderRadius.circular(8),
                      color: tint,
                      backgroundColor: tint.withValues(alpha: .16),
                      semanticsLabel: label,
                    ),
                ],
              ),
            ),
            SyncDiffIcon(statusIcon, color: tint, size: 17),
          ],
        ),
      ),
    );
  }
}
