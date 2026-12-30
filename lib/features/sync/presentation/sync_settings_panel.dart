import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'sync_ui_style.dart';
import 'sync_diff_icon.dart';
import 'package:sync_plugin/sync_logic.dart';
import 'package:tasks_api/tasks_api.dart' show Wrapped;
import 'sync_address_field.dart';
import 'sync_cancel_button.dart';
import 'sync_failure_label.dart';
import 'sync_conflict_comparison.dart';
import 'sync_pairing_qr.dart';
import 'sync_progress.dart';

class SyncSettingsPanel extends StatefulWidget {
  const SyncSettingsPanel({
    super.key,
    required this.control,
    this.onVisibilityChanged,
  });
  final LocalSyncControl control;
  final ValueChanged<bool>? onVisibilityChanged;
  @override
  State<SyncSettingsPanel> createState() => _SyncSettingsPanelState();
}

class _SyncSettingsPanelState extends State<SyncSettingsPanel> {
  final _host = TextEditingController();
  final _invitation = TextEditingController();
  String Function(BuildContext)? _error;
  bool _ipMissing = false;
  late final int _generation;
  @override
  void initState() {
    super.initState();
    widget.onVisibilityChanged?.call(true);
    _generation = widget.control.generation;
    _host.text = syncAddressOf(widget.control.state);
  }

  @override
  void dispose() {
    widget.onVisibilityChanged?.call(false);
    _host.dispose();
    _invitation.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mounted || _generation != widget.control.generation) return;
    setState(() => _error = null);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = (context) => error is LocalSyncException
              ? labelSyncFailure(context, error)
              : context.l10n.syncActionFailed,
        );
      }
    }
  }

  void _clearIpError(String value) {
    if (_ipMissing && value.trim().isNotEmpty) {
      setState(() => _ipMissing = false);
    }
  }

  Future<void> _withHost(Future<void> Function(String) action) =>
      _run(() async {
        final host = _host.text.trim();
        if (host.isEmpty) {
          setState(() => _ipMissing = true);
          return;
        }
        await action(host);
      });

  Future<void> _pending() async {
    final items = await widget.control.pending();
    if (!mounted) return;
    final selected = await showSyncDialog<LocalSyncPending>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.syncPendingChanges),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.syncPendingHelp),
                for (final item in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(syncRevisionTitle(context.l10n, item.revision)),
                    subtitle: Text(
                      item.revision.deleted
                          ? context.l10n.syncPendingDeletionGroup
                          : context.l10n.syncSavedVersion,
                    ),
                    trailing: item.revision.deleted
                        ? null
                        : TextButton(
                            onPressed: () => Navigator.pop(dialogContext, item),
                            child: Text(context.l10n.syncRepair),
                          ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.l10n.close),
          ),
        ],
      ),
    );
    if (selected != null && mounted) await _editPending(selected);
  }

  Future<void> _editPending(LocalSyncPending item) async {
    final revision = item.revision;
    if (revision.payload == null) return;
    final m = jsonDecode(revision.payload!) as Map<String, dynamic>;
    final live = await widget.control.entityNames(liveOnly: true);
    if (!mounted) return;
    var tagName = m['name'] as String? ?? '';
    final form = GlobalKey<FormState>();
    final cleared = <String>{};
    String? taskId;
    String payload() {
      switch (revision.entityType) {
        case 'tag':
          return HierarchySyncCodec.tag(
            HierarchySyncCodec.decodeTag(
              revision.payload!,
            ).copyWith(name: tagName.trim()),
          );
        case 'task':
          return TaskSyncCodec.encode(
            TaskSyncCodec.decode(revision.payload!).copyWith(
              predecessorTaskIds: cleared.contains('predecessorTaskIds')
                  ? []
                  : null,
              parentTaskId: cleared.contains('parentTaskId')
                  ? const Wrapped(null)
                  : null,
              projectId: cleared.contains('projectId')
                  ? const Wrapped(null)
                  : null,
              tags: cleared.contains('tagIds') ? [] : null,
            ),
          );
        case 'project':
          return HierarchySyncCodec.project(
            HierarchySyncCodec.decodeProject(revision.payload!).copyWith(
              parentProejectId: cleared.contains('parentProjectId')
                  ? const Wrapped(null)
                  : null,
              goalId: cleared.contains('goalId') ? const Wrapped(null) : null,
            ),
          );
        case 'goal':
          return HierarchySyncCodec.goal(
            HierarchySyncCodec.decodeGoal(
              revision.payload!,
            ).copyWith(sphereId: ''),
          );
        case 'workLog':
          return WorkLogSyncCodec.encode(
            WorkLogSyncCodec.decode(revision.payload!).copyWith(taskId: taskId),
          );
        default:
          return revision.payload!;
      }
    }

    String? repaired;
    repaired = await showSyncDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final fields = <String, String>{
            if (revision.entityType == 'task') ...{
              if (m['predecessorTaskId'] != null ||
                  m['predecessorTaskIds'] != null)
                'predecessorTaskIds': m['predecessorTaskIds'] == null
                    ? context.l10n.syncRemovePredecessor
                    : context.l10n.syncRemovePredecessors,
              if (m['parentTaskId'] != null)
                'parentTaskId': context.l10n.syncRemoveParentTask,
              if (m['projectId'] != null)
                'projectId': context.l10n.syncUnlinkProject,
              if (m['tagIds'] is List && (m['tagIds'] as List).isNotEmpty)
                'tagIds': context.l10n.syncClearTaskTags,
            },
            if (revision.entityType == 'project') ...{
              if (m['parentProjectId'] != null)
                'parentProjectId': context.l10n.syncRemoveParentProject,
              if (m['goalId'] != null) 'goalId': context.l10n.syncUnlinkGoal,
            },
            if (revision.entityType == 'goal' && m['sphereId'] != '')
              'sphereId': context.l10n.syncUnlinkSphere,
          };
          final enabled =
              revision.entityType == 'tag' ||
              taskId != null ||
              cleared.isNotEmpty;
          return AlertDialog(
            title: Text(context.l10n.syncRepairSavedVersion),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.syncRepairHelp),
                      if (revision.entityType == 'tag')
                        TextFormField(
                          initialValue: tagName,
                          onChanged: (value) => tagName = value,
                          decoration: InputDecoration(
                            labelText: context.l10n.syncNewTagName,
                          ),
                          validator: (s) =>
                              s == null ||
                                  s.trim().isEmpty ||
                                  s.trim().length > 20
                              ? context.l10n.syncTagNameLength
                              : null,
                        ),
                      for (final field in fields.entries)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(field.value),
                          value: cleared.contains(field.key),
                          onChanged: (on) => setDialogState(() {
                            if (on == true) {
                              cleared.add(field.key);
                            } else {
                              cleared.remove(field.key);
                            }
                          }),
                        ),
                      if (revision.entityType == 'workLog')
                        DropdownButtonFormField<String>(
                          initialValue: taskId,
                          dropdownColor: context.colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: context.l10n.syncMoveWorkLog,
                          ),
                          items: [
                            for (final e in live.entries)
                              if (SyncPayload.typeOf(e.key) == 'task')
                                DropdownMenuItem(
                                  value: e.key,
                                  child: Text(
                                    e.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: (value) =>
                              setDialogState(() => taskId = value),
                        ),
                      if (!enabled &&
                          fields.isEmpty &&
                          revision.entityType != 'tag' &&
                          revision.entityType != 'workLog')
                        Text(context.l10n.syncRetryBeforeRepair),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: !enabled
                    ? null
                    : () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(dialogContext, payload());
                        }
                      },
                child: Text(context.l10n.syncSaveRepair),
              ),
            ],
          );
        },
      ),
    );
    if (repaired != null && mounted) {
      await _run(() => widget.control.repair(revision, repaired!, item.basis));
    }
  }

  @override
  Widget build(BuildContext context) => SyncUiScope(
    child: StreamBuilder<LocalSyncState>(
      stream: widget.control.states,
      initialData: widget.control.state,
      builder: (context, snapshot) {
        final s = snapshot.data ?? widget.control.state;
        final control = widget.control;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(context.l10n.syncSettingsHelp),
                  if (s.canCancel || s.cancelling)
                    SyncCancelButton(
                      control: widget.control,
                      state: s,
                      isCurrent: () =>
                          mounted && _generation == widget.control.generation,
                    ),
                  if (s.run case final run?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: SyncProgress(
                        run: run,
                        notesNeedFolder: s.notesNeedFolder,
                      ),
                    ),
                  if (s.joining)
                    Text(context.l10n.syncConfirmOnOtherDevice)
                  else if (s.confirmingDevice case final name?)
                    Text(context.l10n.syncWaitingForDevice(name))
                  else if (s.peers.isEmpty &&
                      s.awaitingApproval == null &&
                      s.unverifiedPeers.isEmpty)
                    Text(context.l10n.syncNoDevices),
                  if (s.notesNeedFolder)
                    Text(context.l10n.syncChooseNotesInGraphSettings),
                  if (control is SyncSectionControl ||
                      control is ConflictModeControl && s.enrolled)
                    _SettingsSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (control is SyncSectionControl)
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: Text(context.l10n.syncChooseSections),
                              children: [
                                for (final section in SyncSection.values)
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(
                                      syncSectionAppearance(
                                        context,
                                        section,
                                      ).$1,
                                    ),
                                    value: s.sections.contains(section),
                                    onChanged: s.busy
                                        ? null
                                        : (enabled) => _run(
                                            () =>
                                                (control as SyncSectionControl)
                                                    .setSyncSections({
                                                      ...s.sections.where(
                                                        (current) =>
                                                            current != section,
                                                      ),
                                                      if (enabled == true)
                                                        section,
                                                    }),
                                          ),
                                  ),
                              ],
                            ),
                          if (control is ConflictModeControl && s.enrolled)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                context.l10n.syncResolveIndependently,
                              ),
                              subtitle: Text(context.l10n.syncApplyNextTime),
                              value: s.separateConflicts,
                              onChanged: s.busy
                                  ? null
                                  : (value) => _run(
                                      () => (control as ConflictModeControl)
                                          .setSeparateConflicts(value),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _SettingsSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SyncAddressField(
                          control: widget.control,
                          controller: _host,
                          enabled: !s.busy,
                          onChanged: _clearIpError,
                          errorText: _ipMissing
                              ? context.l10n.syncFailureMissingLocalIp
                              : null,
                        ),
                        const SizedBox(height: 12),
                        if (!s.enrolled) ...[
                          FilledButton(
                            onPressed: s.busy
                                ? null
                                : () => _run(widget.control.createSpace),
                            child: Text(context.l10n.syncCreateSpace),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _invitation,
                            enabled: !s.busy,
                            maxLines: 3,
                            decoration: InputDecoration(
                              labelText: context.l10n.syncInvitationFromDevice,
                            ),
                          ),
                          TextButton(
                            onPressed: s.busy
                                ? null
                                : () => _withHost(
                                    (host) => widget.control.join(
                                      _invitation.text.trim(),
                                      host,
                                    ),
                                  ),
                            child: Text(context.l10n.syncJoinEmptyDatabase),
                          ),
                        ] else ...[
                          if (s.endpoint != null)
                            SelectableText(
                              s.endpoint!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ExpansionTile(
                            title: Text(
                              context.l10n.syncUseInvitationInThisSpace,
                            ),
                            children: [
                              TextField(
                                controller: _invitation,
                                enabled: !s.busy,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  labelText:
                                      context.l10n.syncInvitationFromDevice,
                                ),
                              ),
                              TextButton(
                                onPressed: s.busy
                                    ? null
                                    : () => _withHost(
                                        (host) => widget.control.join(
                                          _invitation.text.trim(),
                                          host,
                                        ),
                                      ),
                                child: Text(context.l10n.syncPairDevice),
                              ),
                            ],
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                s.busy ||
                                    s.awaitingApproval != null ||
                                    s.confirmingDevice != null
                                ? null
                                : () => _withHost(widget.control.invite),
                            icon: const SyncDiffIcon(Icons.person_add_alt),
                            label: Text(context.l10n.syncInviteDevice),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (s.invitation != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SyncInvitationQr(invitation: s.invitation!),
                            TextButton.icon(
                              onPressed: () => Clipboard.setData(
                                ClipboardData(text: s.invitation!),
                              ),
                              icon: const SyncDiffIcon(Icons.copy),
                              label: Text(context.l10n.syncCopyInvitation),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (s.awaitingApproval case final peer?)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.syncPairingWithDevice(peer.name),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (s.pairingCode case final code?) ...[
                              Text(context.l10n.syncCompareCode),
                              SyncPairCode(code),
                            ] else ...[
                              Text(context.l10n.syncConfirmOwnDevice),
                              SelectableText(
                                peer.fingerprint,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton(
                                  onPressed: s.busy
                                      ? null
                                      : () => _run(
                                          () => widget.control.approve(peer.id),
                                        ),
                                  child: Text(
                                    s.pairingCode == null
                                        ? context.l10n.syncConfirm
                                        : context.l10n.syncCodesMatch,
                                  ),
                                ),
                                TextButton(
                                  onPressed: s.busy
                                      ? null
                                      : () => _run(
                                          () => widget.control.reject(peer.id),
                                        ),
                                  child: Text(context.l10n.syncReject),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (s.unverifiedPeers.isNotEmpty || s.peers.isNotEmpty)
                    _SettingsSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final peer in [...s.unverifiedPeers, ...s.peers])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    peer.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    peer.endpoint,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      if (s.unverifiedPeers.contains(peer))
                                        OutlinedButton(
                                          onPressed: s.busy
                                              ? null
                                              : () => _run(
                                                  () => widget.control
                                                      .verifyPair(peer.id),
                                                ),
                                          child: Text(
                                            context.l10n.syncVerifyPairing,
                                          ),
                                        )
                                      else
                                        FilledButton.icon(
                                          onPressed: s.busy
                                              ? null
                                              : () => _run(
                                                  () => widget.control
                                                      .synchronize(peer.id),
                                                ),
                                          icon: const SyncDiffIcon(Icons.sync),
                                          label: Text(context.l10n.syncNow),
                                        ),
                                      TextButton(
                                        onPressed: s.busy
                                            ? null
                                            : () => _run(
                                                () => widget.control.revoke(
                                                  peer.id,
                                                ),
                                              ),
                                        child: Text(
                                          context.l10n.syncRevokeAccess,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (s.busy && s.run == null)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: LinearProgressIndicator(),
                    ),
                  if (s.lastSync?.toLocal() case final lastSync?)
                    Text(
                      context.l10n.syncLastExchange(
                        MaterialLocalizations.of(
                          context,
                        ).formatCompactDate(lastSync),
                        TimeOfDay.fromDateTime(lastSync).format(context),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (s.pendingCount > 0) ...[
                    Text(context.l10n.syncPendingCountHelp(s.pendingCount)),
                    TextButton(
                      onPressed: s.busy ? null : () => _run(_pending),
                      child: Text(context.l10n.syncViewPending),
                    ),
                  ],
                  if (s.enrolled &&
                      !s.busy &&
                      s.conflictCount == 0 &&
                      s.pendingCount == 0)
                    Text(context.l10n.syncNoUnresolvedConflicts),
                  if (_error?.call(context) ?? labelSyncStateError(context, s)
                      case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _SettingsSurface extends StatelessWidget {
  const _SettingsSurface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainer,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: SyncUi.of(context).border),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
