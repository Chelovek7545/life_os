import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_os/l10n/l10n.dart';
import 'sync_ui_style.dart';
import 'sync_diff_icon.dart';
import 'package:sync_plugin/sync_logic.dart';

import 'sync_conflict_comparison.dart';
import 'sync_failure_label.dart';
import 'sync_text_difference.dart';
import 'sync_note_merge_editor.dart';

class SyncConflictsPanel extends StatefulWidget {
  const SyncConflictsPanel({
    super.key,
    required this.control,
    required this.isCurrent,
    required this.onBack,
    required this.onClose,
    this.onNoteMergeChanged,
  });

  final LocalSyncControl control;
  final bool Function() isCurrent;
  final VoidCallback onBack, onClose;
  final ValueChanged<bool>? onNoteMergeChanged;

  @override
  State<SyncConflictsPanel> createState() => _SyncConflictsPanelState();
}

class _SyncConflictsPanelState extends State<SyncConflictsPanel> {
  Map<String, List<SyncRevision>> _groups = {};
  Map<String, String> _names = {};
  Map<String, String> _titles = {};
  List<SyncDifferenceSection> _differences = [];
  String? _group, _selectedVersionId;
  String Function(BuildContext)? _error;
  bool _loading = true, _saving = false, _reloadRequired = false;
  bool _showAllFields = true;
  Map<SyncFieldDifference, int>? _mergeChoices;
  SyncNoteMergeDraft? _noteMergeDraft;
  Map<String, String?> _noteBases = {};
  StreamSubscription<LocalSyncState>? _sync;
  late LocalSyncState _previousSync;
  bool _refreshPending = false;
  bool _draftBusy = false;

  List<SyncRevision> get _versions => _groups[_group] ?? const [];
  bool get _hasDeletion => _versions.any((revision) => revision.deleted);

  @override
  void initState() {
    super.initState();
    _previousSync = widget.control.state;
    _sync = widget.control.states.listen(_onSyncState);
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_groups.isEmpty) return;
    final choices = _mergeChoices;
    final selectedByPath = {
      if (choices != null)
        for (final entry in choices.entries)
          jsonEncode(entry.key.path): entry.value,
    };
    _titles = _groups.map(
      (key, versions) => MapEntry(key, _groupTitle(versions)),
    );
    _updateComparison();
    if (choices != null) {
      _mergeChoices = {
        for (final section in _differences)
          for (final field in section.fields)
            field: ?selectedByPath[jsonEncode(field.path)],
      };
    }
  }

  @override
  void dispose() {
    unawaited(_sync?.cancel());
    super.dispose();
  }

  void _onSyncState(LocalSyncState state) {
    if (!mounted || !widget.isCurrent()) return;
    final previous = _previousSync;
    _previousSync = state;
    if (previous.canResolveConflicts && !state.canResolveConflicts) {
      if (_noteMergeDraft != null) widget.onNoteMergeChanged?.call(false);
      setState(() {
        _selectedVersionId = null;
        _mergeChoices = null;
        _noteMergeDraft = null;
      });
    }
    if (previous.conflictCount != state.conflictCount ||
        previous.lastSync != state.lastSync) {
      _refreshPending = true;
    }
    _refreshWhenIdle();
  }

  void _refreshWhenIdle() {
    if (mounted &&
        _refreshPending &&
        !_loading &&
        !_saving &&
        !widget.control.state.busy) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted || !widget.isCurrent()) return;
    setState(() {
      _loading = true;
      _refreshPending = false;
      _error = null;
    });
    final control = widget.control;
    try {
      final (groups, names) = await (
        control.conflicts(),
        control.entityNames(),
      ).wait;
      final bases = <String, String?>{};
      if (control is SyncNoteMergeBaseReader) {
        for (final entry in groups.entries) {
          if (entry.value.isEmpty ||
              entry.value.first.entityType != 'note' ||
              entry.value.any((version) => version.deleted)) {
            continue;
          }
          final base = await (control as SyncNoteMergeBaseReader).noteMergeBase(
            entry.value.map((version) => version.id).toSet(),
          );
          bases[entry.key] = base == null
              ? null
              : MarkdownSyncNote.decode(base.payload!).text;
        }
      }
      if (!mounted || !widget.isCurrent()) return;
      setState(() {
        final previous = _versions;
        _names = names;
        _noteBases = bases;
        final device = control.state.deviceId;
        _groups = {
          for (final entry in groups.entries)
            if (entry.value.length > 1)
              entry.key: [
                ...entry.value.where((version) => version.deviceId == device),
                ...entry.value.where((version) => version.deviceId != device),
              ],
        };
        _titles = _groups.map(
          (key, versions) => MapEntry(key, _groupTitle(versions)),
        );
        _reloadRequired = false;
        final next = _groups.containsKey(_group)
            ? _group
            : _groups.keys.firstOrNull;
        final current = _groups[next] ?? const <SyncRevision>[];
        if (next != _group ||
            previous.length != current.length ||
            current.indexed.any(
              (entry) => entry.$2.id != previous[entry.$1].id,
            )) {
          _selectGroup(next);
        }
      });
    } catch (error) {
      if (!mounted || !widget.isCurrent()) return;
      setState(() {
        _reloadRequired = true;
        _error = (context) =>
            _message(context, error, context.l10n.syncLoadConflictsFailed);
      });
    } finally {
      if (mounted) setState(() => _loading = false);
      _refreshWhenIdle();
    }
  }

  void _selectGroup(String? key) {
    final hadNoteMerge = _noteMergeDraft != null;
    _group = key;
    _selectedVersionId = null;
    _mergeChoices = null;
    _noteMergeDraft = null;
    if (hadNoteMerge) widget.onNoteMergeChanged?.call(false);
    _updateComparison();
  }

  void _updateComparison() {
    final versions = _versions;
    _differences = versions.isEmpty
        ? []
        : compareSyncVersions(
            context.l10n,
            versions,
            _names,
            includeUnchanged: _showAllFields,
          );
  }

  String _groupTitle(List<SyncRevision> versions) => syncRevisionTitle(
    context.l10n,
    versions.firstWhere(
      (version) => !version.deleted,
      orElse: () => versions.first,
    ),
    _names,
  );

  bool _canChoose(SyncRevision revision) =>
      !_hasDeletion ||
      revision.deleted ||
      SyncPayload.canRestoreDeleted(revision.entityType);

  Future<void> _apply(SyncRevision version, {String? mergedPayload}) async {
    if (!mounted ||
        !widget.isCurrent() ||
        _loading ||
        _saving ||
        _reloadRequired ||
        widget.control.state.busy ||
        !widget.control.state.canResolveConflicts ||
        !_versions.contains(version) ||
        !_canChoose(version)) {
      return;
    }
    final basis = _versions.map((item) => item.id).toSet();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.control.resolve(
        version,
        basis,
        mergedPayload: mergedPayload,
      );
      await _load();
    } catch (error) {
      if (!mounted || !widget.isCurrent()) return;
      setState(() {
        _reloadRequired =
            mergedPayload == null ||
            error is LocalSyncException &&
                error.reason == LocalSyncFailure.conflictChanged;
        _error = (context) => _message(
          context,
          error,
          mergedPayload == null
              ? context.l10n.syncApplyVersionFailed
              : context.l10n.syncSaveChoicesFailed,
        );
      });
    } finally {
      if (mounted) setState(() => _saving = false);
      _refreshWhenIdle();
    }
  }

  void _saveMerge() {
    final versions = _versions;
    final choices = _mergeChoices;
    if (choices == null || versions.isEmpty) return;
    if (versions.first.entityType == 'note' &&
        _noteMergeDraft?.canApply != true) {
      return;
    }
    try {
      var payload = buildMergedSyncPayload(versions, choices);
      if (versions.first.entityType == 'note') {
        final note = MarkdownSyncNote.decode(payload);
        payload = MarkdownSyncNote(
          note.path,
          _noteMergeDraft?.text ?? note.text,
        ).encode();
      }
      unawaited(_apply(versions.first, mergedPayload: payload));
    } on LocalSyncException catch (error) {
      setState(() => _error = (context) => labelSyncFailure(context, error));
    } on FormatException {
      setState(() => _error = (context) => context.l10n.syncChoicesInvalid);
    }
  }

  String _message(BuildContext context, Object error, String fallback) =>
      error is LocalSyncException ? labelSyncFailure(context, error) : fallback;

  String _draftKey(List<SyncRevision> versions) =>
      'sync.note-diff.${widget.control.state.deviceId}.${versions.first.key}';

  Future<void> _startMerge() async {
    if (_versions.first.entityType != 'note') {
      setState(() {
        _mergeChoices = {};
        _error = null;
      });
      return;
    }
    final versions = List<SyncRevision>.of(_versions);
    final group = _group;
    setState(() => _draftBusy = true);
    try {
      final draft = SyncNoteMergeDraft([
        for (final version in versions)
          MarkdownSyncNote.decode(version.payload!).text,
      ], baseText: _noteBases[group]);
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_draftKey(versions));
      if (saved != null) {
        draft.restore(saved, versions.map((version) => version.id).toList());
      }
      if (!mounted ||
          !widget.isCurrent() ||
          _group != group ||
          _versions.map((version) => version.id).join(',') !=
              versions.map((version) => version.id).join(',')) {
        return;
      }
      setState(() {
        _mergeChoices = {};
        _noteMergeDraft = draft;
        _error = null;
      });
      widget.onNoteMergeChanged?.call(true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = (context) => context.l10n.syncDiffDraftFailed);
      }
    } finally {
      if (mounted) setState(() => _draftBusy = false);
    }
  }

  Future<void> _saveNoteDraft() async {
    final draft = _noteMergeDraft;
    if (draft == null || _draftBusy || _saving) return;
    final versions = List<SyncRevision>.of(_versions);
    setState(() => _draftBusy = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(
        _draftKey(versions),
        draft.encode(versions.map((version) => version.id).toList()),
      )) {
        throw StateError('Draft write failed.');
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.l10n.syncDiffDraftSaved)),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = (context) => context.l10n.syncDiffDraftFailed);
      }
    } finally {
      if (mounted) setState(() => _draftBusy = false);
    }
  }

  List<String> _sources(LocalSyncState state, List<SyncRevision> versions) {
    final peers = {
      for (final peer in [...state.peers, ...state.unverifiedPeers])
        peer.id: peer.name,
    };
    final labels = [
      for (final version in versions)
        if (version.deviceId == state.deviceId)
          context.l10n.syncThisDevice
        else
          peers[version.deviceId] ?? context.l10n.syncOtherDevice,
    ];
    return [
      for (final (index, label) in labels.indexed)
        labels.where((item) => item == label).length > 1
            ? '$label · ${index + 1}'
            : label,
    ];
  }

  @override
  Widget build(BuildContext context) => SyncUiScope(
    child: ScrollConfiguration(
      behavior: syncConflictScrollBehavior,
      child: StreamBuilder<LocalSyncState>(
        stream: widget.control.states,
        initialData: widget.control.state,
        builder: (context, snapshot) {
          final state = snapshot.data ?? widget.control.state;
          final versions = _versions;
          final sources = _sources(state, versions);
          final choices = _mergeChoices;
          final selectedVersion = versions
              .where((version) => version.id == _selectedVersionId)
              .firstOrNull;
          final locked =
              _loading ||
              _saving ||
              _draftBusy ||
              state.busy ||
              _reloadRequired ||
              !state.canResolveConflicts;
          final ownerName = state.peers
              .where((peer) => peer.id == state.conflictOwnerId)
              .firstOrNull
              ?.name;
          final theme = Theme.of(context);

          return ColoredBox(
            color: _noteMergeDraft == null
                ? Colors.transparent
                : (context.colors.isDark
                      ? const Color(0xFF141212)
                      : context.colors.surface),
            child: LayoutBuilder(
              builder: (_, constraints) {
                final scrollTogether = constraints.maxHeight < 390;
                final sidebar =
                    _noteMergeDraft == null &&
                    _groups.isNotEmpty &&
                    constraints.maxWidth >= 878 &&
                    !scrollTogether;
                final inset = constraints.maxWidth < 480 ? 12.0 : 20.0;
                final comparisonWidth =
                    constraints.maxWidth - inset * 2 - (sidebar ? 242 : 0);
                final labelWidth =
                    versions.length <= 3 &&
                        comparisonWidth >= 144 + versions.length * 164
                    ? 130.0
                    : 0.0;
                final columns =
                    versions.length <= 3 &&
                    (comparisonWidth - labelWidth) >= versions.length * 164;
                final devices = [
                  for (final (index, version) in versions.indexed)
                    _DeviceColumnHeading(
                      name: sources[index],
                      local: version.deviceId == state.deviceId,
                      deleted: version.deleted,
                      selected:
                          choices == null && version.id == _selectedVersionId,
                      onPressed:
                          locked || choices != null || !_canChoose(version)
                          ? null
                          : () =>
                                setState(() => _selectedVersionId = version.id),
                    ),
                ];
                final mergingNote =
                    choices != null &&
                    versions.firstOrNull?.entityType == 'note';
                final comparison = [
                  if (_loading || _saving) const LinearProgressIndicator(),
                  if (!state.canResolveConflicts && versions.isNotEmpty)
                    _ConflictSurface(
                      child: Text(
                        ownerName == null
                            ? context.l10n.syncOwnerDecides
                            : context.l10n.syncOwnerDeviceDecides(ownerName),
                      ),
                    ),
                  if (state.deliveringConflict)
                    _ConflictSurface(
                      child: Text(context.l10n.syncResolutionPendingDelivery),
                    ),
                  if (_error?.call(context) case final message?)
                    _ConflictSurface(
                      child: Text(
                        message,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  if (!_loading && !_reloadRequired && versions.isEmpty)
                    _ConflictSurface(child: Text(context.l10n.syncNoConflicts)),
                  if (versions.isNotEmpty) ...[
                    if (!mergingNote) _recordHeading(theme),
                    if (!mergingNote && columns)
                      _ComparisonRow(labelWidth: labelWidth, children: devices)
                    else if (!mergingNote)
                      Column(
                        spacing: 8,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: devices,
                      ),
                    if (_differences.isEmpty)
                      _ConflictSurface(
                        child: Text(context.l10n.syncVersionsMatch),
                      ),
                    if (mergingNote)
                      SyncNoteMergeEditor(
                        key: ObjectKey(_noteMergeDraft),
                        draft: _noteMergeDraft!,
                        sources: sources,
                        enabled: !locked,
                        fileName: MarkdownSyncNote.decode(
                          versions.first.payload!,
                        ).path,
                        localSources: [
                          for (final version in versions)
                            version.deviceId == state.deviceId,
                        ],
                        onClose: widget.onClose,
                        onChanged: () => setState(() {}),
                      )
                    else
                      for (final section in _differences) ...[
                        if (section.title case final title?)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              title,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        for (final field in section.fields)
                          _ConflictField(
                            key: ObjectKey(field.values),
                            field: field,
                            sources: sources,
                            columns: columns,
                            labelWidth: labelWidth,
                            selected:
                                choices != null &&
                                    field.changed &&
                                    field.path != null
                                ? choices[field] ?? 0
                                : null,
                            onSelect:
                                choices != null &&
                                    field.changed &&
                                    field.path != null &&
                                    !locked
                                ? (index) => setState(() {
                                    choices[field] = index;
                                    _error = null;
                                  })
                                : null,
                          ),
                      ],
                  ],
                ];
                final header = _header(
                  theme,
                  state.busy,
                  inset,
                  constraints.maxWidth >= 900,
                );
                final footer = versions.isEmpty
                    ? null
                    : _footer(theme, selectedVersion, locked, inset);
                final navigation =
                    _noteMergeDraft == null && (sidebar || _groups.length > 1)
                    ? _navigation(theme, sidebar, inset)
                    : null;
                if (scrollTogether) {
                  return ListView(
                    key: ValueKey(_group),
                    shrinkWrap: true,
                    primary: false,
                    children: [
                      if (!mergingNote) header,
                      ?navigation,
                      if (!mergingNote) const SizedBox(height: 12),
                      for (final item in comparison)
                        Padding(
                          padding: mergingNote
                              ? EdgeInsets.zero
                              : EdgeInsets.fromLTRB(inset, 0, inset, 8),
                          child: item,
                        ),
                      ?footer,
                    ],
                  );
                }
                final detail = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: ListView.separated(
                        key: ValueKey(_group),
                        shrinkWrap: true,
                        primary: false,
                        padding: mergingNote
                            ? EdgeInsets.zero
                            : EdgeInsets.fromLTRB(inset, 12, inset, 14),
                        itemCount: comparison.length,
                        itemBuilder: (_, index) => comparison[index],
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                      ),
                    ),
                    ?footer,
                  ],
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!mergingNote) header,
                    if (!sidebar) ?navigation,
                    Flexible(
                      child: sidebar
                          ? Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(left: 242),
                                  child: detail,
                                ),
                                Positioned(
                                  top: 0,
                                  bottom: 0,
                                  left: 0,
                                  child: navigation!,
                                ),
                              ],
                            )
                          : detail,
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    ),
  );

  Widget _header(ThemeData theme, bool busy, double inset, bool wide) =>
      Container(
        padding: EdgeInsets.fromLTRB(inset - 6, 12, inset - 6, 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: SyncUi.of(context).border)),
        ),
        child: Row(
          spacing: 8,
          children: [
            IconButton(
              tooltip: context.l10n.syncBackToSync,
              onPressed: widget.onBack,
              icon: const SyncDiffIcon(Icons.arrow_back_rounded),
            ),
            if (wide)
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SyncDiffIcon(
                  Icons.sync_rounded,
                  color: context.colors.primary,
                  size: 22,
                ),
              ),
            Expanded(
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      context.l10n.syncConflictResolution,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: wide ? 24 : 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_groups.isNotEmpty)
                      Text(
                        context.l10n.syncConflictingRecordCount(_groups.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (wide)
              Wrap(
                spacing: 16,
                children: [
                  for (final (label, color) in [
                    (context.l10n.syncChanged, context.colors.primary),
                    (context.l10n.syncUnchanged, const Color(0xFF83828E)),
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        SyncDiffIcon(
                          Icons.square_rounded,
                          size: 12,
                          color: color,
                        ),
                        Text(label, style: theme.textTheme.bodySmall),
                      ],
                    ),
                ],
              ),
            IconButton(
              tooltip: context.l10n.syncRefreshConflicts,
              onPressed: _loading || _saving || busy ? null : _load,
              icon: const SyncDiffIcon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: context.l10n.close,
              onPressed: widget.onClose,
              icon: const SyncDiffIcon(Icons.close_rounded),
            ),
          ],
        ),
      );

  Widget _recordHeading(ThemeData theme) {
    final versions = _versions;
    final type = versions.first.entityType;
    final count = _differences.fold(
      0,
      (total, section) =>
          total + section.fields.where((field) => field.changed).length,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 10,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: SyncDiffIcon(
                    _entityIcon(type),
                    color: context.colors.primary,
                    size: 22,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      syncEntityKind(context.l10n, type),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.colors.primary,
                      ),
                    ),
                    Text(
                      _titles[_group] ?? syncEntityKind(context.l10n, type),
                      style: SyncUi.of(
                        context,
                      ).type(18, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  SyncDiffIcon(
                    Icons.compare_arrows_rounded,
                    size: 18,
                    color: count > 0
                        ? context.colors.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  Text(
                    context.l10n.syncChangedFieldCount(count),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              if (_mergeChoices == null && type != 'canvasBoard')
                FilterChip(
                  label: Text(context.l10n.syncOnlyDifferences),
                  selected: !_showAllFields,
                  onSelected: (value) => setState(() {
                    _showAllFields = !value;
                    _updateComparison();
                  }),
                ),
            ],
          ),
          if (_mergeChoices != null && type != 'note')
            Text(
              context.l10n.syncChooseChangedValues,
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _navigation(ThemeData theme, bool sidebar, double inset) {
    final groups = _groups.entries.toList();
    Widget row(BuildContext context, int index) {
      final group = groups[index];
      final type = group.value.first.entityType;
      final active = group.key == _group;
      return Material(
        color: active
            ? context.colors.primary.withValues(alpha: .11)
            : context.colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: active
                ? context.colors.primary.withValues(alpha: .46)
                : SyncUi.of(context).border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          selected: active,
          child: InkWell(
            onTap: _loading || _saving || active
                ? null
                : () => setState(() => _selectGroup(group.key)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  SyncDiffIcon(
                    _entityIcon(type),
                    size: 18,
                    color: active
                        ? context.colors.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _titles[group.key] ??
                              syncEntityKind(context.l10n, type),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          syncEntityKind(context.l10n, type),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return sidebar
        ? Container(
            width: 242,
            decoration: BoxDecoration(
              color: context.colors.surfaceContainer,
              border: Border(
                right: BorderSide(color: SyncUi.of(context).border),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  context.l10n.syncConflictingRecords,
                  style: theme.textTheme.titleSmall,
                ),
                Expanded(
                  child: ListView.separated(
                    primary: false,
                    itemCount: groups.length,
                    itemBuilder: row,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                  ),
                ),
              ],
            ),
          )
        : SizedBox(
            height: 85,
            child: ListView.separated(
              primary: false,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(inset, 8, inset, 4),
              itemCount: groups.length,
              itemBuilder: (context, index) =>
                  SizedBox(width: 206, child: row(context, index)),
              separatorBuilder: (_, _) => const SizedBox(width: 8),
            ),
          );
  }

  Widget _footer(
    ThemeData theme,
    SyncRevision? selectedVersion,
    bool locked,
    double inset,
  ) {
    final noteDraft = _noteMergeDraft;
    if (noteDraft != null) {
      return SyncNoteMergeFooter(
        draft: noteDraft,
        enabled: !locked,
        onCancel: () => setState(() {
          _noteMergeDraft = null;
          _mergeChoices = null;
          _error = null;
          widget.onNoteMergeChanged?.call(false);
        }),
        onDraft: _saveNoteDraft,
        onApply: _saveMerge,
      );
    }
    final versions = _versions;
    final choices = _mergeChoices;
    final changedLabels = {
      for (final section in _differences)
        for (final field in section.fields)
          if (field.changed) field.label,
    };
    final canMerge =
        !SyncPayload.preferenceTypes.contains(
          versions.firstOrNull?.entityType,
        ) &&
        !_hasDeletion &&
        _differences.any(
          (section) => section.fields.any(
            (field) => field.changed && field.path != null,
          ),
        );
    final primaryStyle = SyncUi.of(context).capsule(primary: true);
    final secondaryStyle = SyncUi.of(context).capsule();
    return Container(
      padding: EdgeInsets.fromLTRB(inset, 10, inset, 14),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainer,
        border: Border(top: BorderSide(color: SyncUi.of(context).border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (changedLabels.isNotEmpty && choices == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.colors.primary.withValues(alpha: .24),
                ),
              ),
              child: Row(
                spacing: 8,
                children: [
                  SyncDiffIcon(
                    Icons.info_outline,
                    color: context.colors.primary,
                    size: 18,
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: context.l10n.syncChangedFieldsPrefix,
                        children: [
                          TextSpan(
                            text: [
                              ...changedLabels.take(4),
                              if (changedLabels.length > 4)
                                '+${changedLabels.length - 4}',
                            ].join(', '),
                            style: TextStyle(
                              color: context.colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (_hasDeletion &&
              !SyncPayload.canRestoreDeleted(versions.first.entityType))
            Text(
              context.l10n.syncOnlyConfirmDeletion,
              style: theme.textTheme.bodySmall,
            ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              if (choices != null) ...[
                OutlinedButton(
                  style: secondaryStyle,
                  onPressed: locked
                      ? null
                      : () => setState(() {
                          _mergeChoices = null;
                          _noteMergeDraft = null;
                          _error = null;
                        }),
                  child: Text(context.l10n.cancel),
                ),
                FilledButton.icon(
                  style: primaryStyle,
                  icon: const SyncDiffIcon(Icons.check_rounded, size: 18),
                  onPressed: locked ? null : _saveMerge,
                  label: Text(context.l10n.syncSaveMerge),
                ),
              ] else ...[
                if (canMerge)
                  OutlinedButton(
                    style: secondaryStyle,
                    onPressed: locked ? null : _startMerge,
                    child: Text(context.l10n.syncMergeManually),
                  ),
                FilledButton.icon(
                  style: primaryStyle,
                  icon: const SyncDiffIcon(Icons.check_rounded, size: 18),
                  onPressed:
                      locked ||
                          selectedVersion == null ||
                          !_canChoose(selectedVersion)
                      ? null
                      : () => _apply(selectedVersion),
                  label: Text(
                    selectedVersion?.deleted == true
                        ? context.l10n.syncConfirmDeletion
                        : context.l10n.syncConfirmVersion,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

IconData _entityIcon(String type) => switch (type) {
  'task' => Icons.check_circle_outline_rounded,
  'workLog' => Icons.schedule_rounded,
  'project' => Icons.layers_outlined,
  'goal' => Icons.flag_outlined,
  'sphere' => Icons.bubble_chart_outlined,
  'tag' => Icons.sell_outlined,
  'habit' || 'habitEntry' => Icons.repeat_rounded,
  'note' => Icons.description_outlined,
  'linkNote' => Icons.link_rounded,
  'canvasNode' || 'canvasBoard' => Icons.hub_outlined,
  'pulseLayout' => Icons.dashboard_outlined,
  'annualFocus' => Icons.track_changes,
  'sticker' => Icons.sticky_note_2_outlined,
  'resourcePin' => Icons.push_pin_outlined,
  _ => Icons.article_outlined,
};

class _ConflictSurface extends StatelessWidget {
  const _ConflictSurface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SyncUi.of(context).border),
    ),
    child: child,
  );
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.labelWidth,
    this.label,
    this.changed = false,
    required this.children,
  });
  final double labelWidth;
  final Widget? label;
  final bool changed;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      if (labelWidth > 0) SizedBox(width: labelWidth, child: label),
      for (final (index, child) in children.indexed) ...[
        if (index == 1 && children.length == 2)
          SizedBox(
            width: 18,
            child: changed
                ? Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: SyncDiffIcon(
                      Icons.compare_arrows_rounded,
                      color: context.colors.primary,
                      size: 18,
                    ),
                  )
                : null,
          ),
        Expanded(child: child),
      ],
    ],
  );
}

class _DeviceColumnHeading extends StatelessWidget {
  const _DeviceColumnHeading({
    required this.name,
    required this.local,
    required this.deleted,
    required this.selected,
    required this.onPressed,
  });
  final String name;
  final bool local, deleted, selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Row(
      spacing: 8,
      children: [
        SyncDiffIcon(
          local ? Icons.devices_outlined : Icons.devices_other_outlined,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.titleSmall),
              Text(
                deleted
                    ? context.l10n.syncDeletion
                    : local
                    ? context.l10n.syncLocalVersion
                    : context.l10n.syncRemoteVersion,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (onPressed != null || selected)
          SyncDiffIcon(
            selected
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked,
            size: 18,
            color: selected
                ? context.colors.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
      ],
    );
    if (onPressed == null && !selected) return _ConflictSurface(child: content);
    return Tooltip(
      message: context.l10n.syncChooseVersion(name),
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        selected: selected,
        child: Material(
          color: selected
              ? SyncUi.of(context).selected
              : context.colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: selected
                  ? SyncUi.of(context).green.withValues(alpha: .34)
                  : SyncUi.of(context).border,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(padding: const EdgeInsets.all(12), child: content),
          ),
        ),
      ),
    );
  }
}

class _ConflictField extends StatefulWidget {
  const _ConflictField({
    super.key,
    required this.field,
    required this.sources,
    required this.columns,
    required this.labelWidth,
    required this.selected,
    required this.onSelect,
  });
  final SyncFieldDifference field;
  final List<String> sources;
  final bool columns;
  final double labelWidth;
  final int? selected;
  final ValueChanged<int>? onSelect;

  @override
  State<_ConflictField> createState() => _ConflictFieldState();
}

class _ConflictFieldState extends State<_ConflictField> {
  late final _excerpts = widget.field.text
      ? syncTextDifferences(widget.field.values)
      : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final field = widget.field;
    final label = Text(
      field.label,
      style: theme.textTheme.titleSmall?.copyWith(
        color: field.changed
            ? context.colors.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
    final values = [
      for (final (index, source) in widget.sources.indexed)
        _ConflictValue(
          source: source,
          showSource: !widget.columns,
          value: field.values[index],
          excerpt: _excerpts?[index],
          selected: index == widget.selected,
          changed: field.changed,
          onSelected: widget.onSelect == null
              ? null
              : () => widget.onSelect!(index),
        ),
    ];
    if (widget.columns && widget.labelWidth > 0) {
      return _ComparisonRow(
        labelWidth: widget.labelWidth,
        changed: field.changed,
        label: Padding(padding: const EdgeInsets.only(top: 9), child: label),
        children: values,
      );
    }
    return Column(
      spacing: 5,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label,
        if (widget.columns)
          _ComparisonRow(
            labelWidth: 0,
            changed: field.changed,
            children: values,
          )
        else
          ...values,
      ],
    );
  }
}

class _ConflictValue extends StatelessWidget {
  const _ConflictValue({
    required this.source,
    required this.showSource,
    required this.value,
    required this.excerpt,
    required this.selected,
    required this.changed,
    required this.onSelected,
  });

  final String source;
  final String? value;
  final SyncTextExcerpt? excerpt;
  final bool showSource, selected, changed;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = theme.colorScheme.onSurfaceVariant;
    final data = value;
    final snippet = excerpt;
    final shortened = snippet?.shortened ?? (data?.length ?? 0) > 1600;
    final cell = Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: selected
            ? SyncUi.of(context).selected
            : changed
            ? SyncUi.of(context).changed
            : context.colors.surfaceContainerLow,
        border: Border.all(
          color: selected
              ? SyncUi.of(context).green.withValues(alpha: .45)
              : changed
              ? context.colors.primary.withValues(alpha: .25)
              : SyncUi.of(context).border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5,
        children: [
          if (showSource || onSelected != null)
            Row(
              spacing: 6,
              children: [
                if (onSelected != null)
                  SyncDiffIcon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? context.colors.primary : tint,
                  ),
                if (showSource)
                  Expanded(
                    child: Text(
                      source,
                      style: theme.textTheme.labelMedium?.copyWith(color: tint),
                    ),
                  ),
              ],
            ),
          if (data == null || data.isEmpty)
            Text(
              data == null ? '—' : context.l10n.syncEmptyValue,
              style: TextStyle(color: tint),
            )
          else if (snippet != null)
            for (final line in snippet.lines)
              Text.rich(
                TextSpan(
                  children: [
                    if (line.number case final number?)
                      TextSpan(
                        text: '$number  ',
                        style: TextStyle(color: tint),
                      ),
                    for (final part in line.parts)
                      TextSpan(
                        text: part.text.isEmpty && line.parts.length == 1
                            ? ' '
                            : part.text,
                        style: part.changed
                            ? TextStyle(
                                color: context.colors.primary,
                                backgroundColor: context.colors.primary
                                    .withValues(alpha: .17),
                              )
                            : null,
                      ),
                  ],
                ),
              )
          else
            Text(shortened ? '${data.substring(0, 1600)}…' : data),
          if (shortened && data != null)
            TextButton(
              onPressed: () => _showFull(context, data),
              child: Text(context.l10n.syncShowFullText),
            ),
        ],
      ),
    );
    if (onSelected == null) return cell;
    return Semantics(
      selected: selected,
      button: true,
      label: showSource ? null : source,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onSelected,
        child: cell,
      ),
    );
  }

  Future<void> _showFull(BuildContext context, String data) =>
      showSyncDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(source),
          content: SizedBox(
            width: 540,
            height: 360,
            child: ListView.builder(
              itemCount: (data.length + 4095) ~/ 4096,
              itemBuilder: (_, index) {
                final start = index * 4096;
                final end = (start + 4096).clamp(0, data.length);
                return SelectableText(data.substring(start, end));
              },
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
}
