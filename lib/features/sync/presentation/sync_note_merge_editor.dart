import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'sync_diff_icon.dart';
import 'sync_note_merge_draft.dart';

export 'sync_note_merge_draft.dart';

const _fg = Color(0xFFE5E2E1);
const _muted = Color(0xFFA89C97);
const _panel = Color(0xFF141212);
const _editor = Color(0xFF151414);
const _raised = Color(0xFF1E1B1B);
const _headerSurface = Color(0xFF1C1A1A);
const _peach = Color(0xFFFFB59C);
const _orange = Color(0xFFFF5C00);
const _green = Color(0xFF94C9A7);
const _purple = Color(0xFFDCB8FF);
const _border = Color(0x14FFFFFF);

final syncConflictScrollBehavior = const MaterialScrollBehavior().copyWith(
  overscroll: false,
  physics: const ClampingScrollPhysics(),
);

TextStyle _body(
  double size, {
  Color color = _fg,
  double height = 1.5,
  FontWeight? weight,
}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: weight ?? FontWeight.w400,
);

ButtonStyle _buttonStyle({bool primary = false}) => TextButton.styleFrom(
  foregroundColor: primary ? const Color(0xFF0C0B0B) : _fg,
  disabledForegroundColor: (primary ? const Color(0xFF0C0B0B) : _muted)
      .withValues(alpha: .42),
  backgroundColor: primary ? _orange : _raised,
  disabledBackgroundColor: primary ? _orange.withValues(alpha: .42) : _raised,
  textStyle: _body(primary ? 14 : 12, weight: primary ? FontWeight.w600 : null),
  minimumSize: Size(0, primary ? 36 : 34),
  padding: EdgeInsets.symmetric(horizontal: primary ? 16 : 12),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(primary ? 18 : 17),
    side: primary ? BorderSide.none : const BorderSide(color: _border),
  ),
);

class SyncNoteMergeEditor extends StatefulWidget {
  const SyncNoteMergeEditor({
    super.key,
    required this.draft,
    required this.sources,
    required this.enabled,
    this.fileName,
    this.localSources,
    this.onClose,
    this.onChanged,
  });
  final SyncNoteMergeDraft draft;
  final List<String> sources;
  final List<bool>? localSources;
  final bool enabled;
  final String? fileName;
  final VoidCallback? onClose, onChanged;

  @override
  State<SyncNoteMergeEditor> createState() => _SyncNoteMergeEditorState();
}

class _SyncNoteMergeEditorState extends State<SyncNoteMergeEditor> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _heights = <(String, double, double, bool, TextDirection), double>{};
  bool _onlyConflicts = false;
  SyncNoteMergeDraft get _draft => widget.draft;
  String get _query => _search.text.toLowerCase();
  Duration get _duration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _change(VoidCallback change) async {
    if (!widget.enabled) return;
    if (_draft.edited) {
      final reset = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _panel,
          title: Text(
            context.l10n.syncDiffDiscardTitle,
            style: _body(18, weight: FontWeight.w600),
          ),
          content: Text(context.l10n.syncDiffDiscardBody, style: _body(14)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.syncMergeResetEdits),
            ),
          ],
        ),
      );
      if (reset != true || !mounted || !widget.enabled) return;
    }
    setState(change);
    widget.onChanged?.call();
  }

  Widget _text(String value, TextStyle style) {
    final text = value.replaceFirst(RegExp(r'\r?\n$'), '');
    if (_query.isEmpty) return Text(text.isEmpty ? ' ' : text, style: style);
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    var found = lower.indexOf(_query);
    while (found >= 0) {
      spans.add(TextSpan(text: text.substring(start, found)));
      start = found + _query.length;
      spans.add(
        TextSpan(
          text: text.substring(found, start),
          style: const TextStyle(backgroundColor: Color(0x665B3A24)),
        ),
      );
      found = lower.indexOf(_query, start);
    }
    spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(TextSpan(children: spans), style: style);
  }

  Widget _header(bool compact) => Padding(
    padding: EdgeInsets.fromLTRB(
      compact ? 12 : 24,
      compact ? 16 : 24,
      compact ? 12 : 24,
      compact ? 12 : 18,
    ),
    child: Row(
      spacing: 12,
      children: [
        if (!compact)
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF2C1C15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const SyncDiffIcon(
              Icons.sync_rounded,
              size: 23,
              color: _peach,
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                context.l10n.syncDiffTitle,
                style: _body(
                  compact ? 20 : 24,
                  height: 1.2,
                  weight: FontWeight.w600,
                ).copyWith(letterSpacing: -.48),
              ),
              Text(
                '${context.l10n.syncNotes} / ${widget.fileName ?? ''}',
                style: _body(13, color: _muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          key: const ValueKey('merge-close'),
          tooltip: context.l10n.close,
          onPressed: widget.onClose,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          icon: const SyncDiffIcon(
            Icons.close_rounded,
            size: 16,
            color: _muted,
          ),
        ),
      ],
    ),
  );

  Widget _toolbar(bool compact) {
    final actions = [
      for (final (source, name) in widget.sources.indexed)
        TextButton.icon(
          key: ValueKey('merge-all-$source'),
          style: _buttonStyle(),
          onPressed: widget.enabled
              ? () => _change(() => _draft.acceptAll(source))
              : null,
          icon: SyncDiffIcon(
            source == 0
                ? Icons.arrow_back_rounded
                : Icons.arrow_forward_rounded,
            size: 14,
          ),
          label: Text(
            widget.sources.length == 2
                ? source == 0
                      ? context.l10n.syncDiffAllLeft
                      : context.l10n.syncDiffAllRight
                : context.l10n.syncMergeUseFragment(name),
          ),
        ),
      TextButton.icon(
        key: const ValueKey('merge-conflicts-filter'),
        style: _buttonStyle().copyWith(
          foregroundColor: WidgetStatePropertyAll(
            _onlyConflicts ? _peach : _fg,
          ),
        ),
        onPressed: () => setState(() => _onlyConflicts = !_onlyConflicts),
        icon: const SyncDiffIcon(Icons.filter_list_rounded, size: 14),
        label: Text(context.l10n.syncDiffConflicts),
      ),
    ];
    final search = SizedBox(
      width: compact ? 180 : 192,
      height: 34,
      child: TextField(
        key: const ValueKey('merge-search'),
        controller: _search,
        onChanged: (_) => setState(() {}),
        style: _body(12),
        decoration: InputDecoration(
          hintText: context.l10n.syncDiffSearch,
          hintStyle: _body(12, color: const Color(0xFF77716E)),
          prefixIcon: const SyncDiffIcon(
            Icons.search_rounded,
            size: 15,
            color: _muted,
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 34),
          filled: true,
          fillColor: const Color(0x05FFFFFF),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _orange),
          ),
        ),
      ),
    );
    final count = Text(
      context.l10n.syncDiffRemaining(
        _draft.unresolvedCount,
        _draft.conflicts.length,
      ),
      style: const TextStyle(
        fontFamily: 'JetBrainsMono',
        fontSize: 12,
        color: _peach,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 700) {
          return Row(
            spacing: 8,
            children: [
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: actions),
              ),
              search,
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .3,
                ),
                child: count,
              ),
            ],
          );
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [...actions, search, count],
        );
      },
    );
  }

  ({Color background, Color stripe, Color text, IconData? mark}) _appearance(
    SyncNoteMergeRow row,
    int source,
  ) {
    if (!row.changed) {
      return (
        background: _editor,
        stripe: Colors.transparent,
        text: _fg,
        mark: null,
      );
    }
    if (_draft.isUnresolved(row)) {
      return (
        background: const Color(0xFF2B201A),
        stripe: const Color(0xFFA85E38),
        text: _fg,
        mark: null,
      );
    }
    final choice = _draft.choices[row.id];
    if (choice == null) {
      return (
        background: const Color(0xFF211C29),
        stripe: const Color(0xFF7F649A),
        text: _fg,
        mark: Icons.merge_type_rounded,
      );
    }
    return choice == source
        ? (
            background: const Color(0xFF19291F),
            stripe: const Color(0xFF70977C),
            text: _fg,
            mark: Icons.check_rounded,
          )
        : (
            background: const Color(0xFF201A17),
            stripe: const Color(0xFF574033),
            text: const Color(0xFFA89B94),
            mark: null,
          );
  }

  TextStyle _lineStyle(String? text, bool compact, Color color) => _body(
    compact ? 12 : 14,
    color: text?.startsWith('#') == true ? _peach : color,
    height: compact ? 1.5 : 22 / 14,
    weight: text?.startsWith('#') == true ? FontWeight.w600 : FontWeight.w400,
  );

  double _rowHeight(SyncNoteMergeRow row, double columnWidth, bool compact) {
    final size = compact ? 12.0 : 14.0;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final cacheKey = (
      row.id,
      columnWidth,
      scaler.scale(size),
      compact,
      direction,
    );
    return _heights.putIfAbsent(cacheKey, () {
      var height = 32.0;
      final width = math.max(
        1.0,
        columnWidth - (compact ? 20 + 16 + 6 : 34 + 24 + 16) - 2,
      );
      for (final text in row.values.nonNulls) {
        final painter = TextPainter(
          text: TextSpan(
            text: text.replaceFirst(RegExp(r'\r?\n$'), ''),
            style: _lineStyle(text, compact, _fg),
          ),
          textDirection: direction,
          textScaler: scaler,
        )..layout(maxWidth: width);
        height = math.max(height, painter.height + 10);
        painter.dispose();
      }
      return height;
    });
  }

  Widget _cell(SyncNoteMergeRow row, int source, bool compact) {
    final appearance = _appearance(row, source);
    final value = row.values[source];
    return AnimatedContainer(
      key: ValueKey('merge-line-${row.block}-$source-${row.line}'),
      duration: _duration,
      decoration: BoxDecoration(
        color: appearance.background,
        border: Border(left: BorderSide(color: appearance.stripe, width: 2)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: compact ? 20 : 34,
            child: Text(
              row.numbers[source]?.toString() ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: compact ? 10 : 12,
                height: compact ? 1.8 : 22 / 12,
                color: appearance.background == const Color(0xFF19291F)
                    ? const Color(0xFF83A78D)
                    : const Color(0xFF8E827D),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 8),
              child: value == null
                  ? const SizedBox.shrink()
                  : _text(value, _lineStyle(value, compact, appearance.text)),
            ),
          ),
          SizedBox(
            width: compact ? 16 : 24,
            child: appearance.mark == null
                ? null
                : SyncDiffIcon(
                    appearance.mark!,
                    size: compact ? 12 : 14,
                    color: _draft.choices[row.id] == null ? _purple : _green,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _decision(SyncNoteMergeRow row) {
    if (!row.changed) return const SizedBox.shrink();
    final pending = _draft.isUnresolved(row);
    final hasChoice = _draft.choices.containsKey(row.id);
    final merged = hasChoice && _draft.choices[row.id] == null;
    final source = _draft.choices[row.id];
    final color = pending
        ? _peach
        : merged
        ? _purple
        : _green;
    final icon = pending
        ? Icons.error_outline_rounded
        : merged
        ? Icons.merge_type_rounded
        : source == 0
        ? Icons.arrow_back_rounded
        : Icons.arrow_forward_rounded;
    final label = pending
        ? context.l10n.syncDiffUnresolved
        : merged
        ? context.l10n.syncMergeBoth
        : context.l10n.syncMergeUseFragment(widget.sources[source!]);
    return Center(
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? () => _change(() => _draft.cycle(row)) : null,
        onLongPress: widget.enabled && _draft.conflicts.contains(row.id)
            ? () => _change(() => _draft.reset(row))
            : null,
        onSecondaryTap: widget.enabled && _draft.conflicts.contains(row.id)
            ? () => _change(() => _draft.reset(row))
            : null,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: AnimatedContainer(
              duration: _duration,
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                color: pending
                    ? const Color(0xFF352219)
                    : merged
                    ? const Color(0xFF31253C)
                    : const Color(0xFF24372A),
                border: Border.all(
                  color: pending
                      ? const Color(0x40FF5C00)
                      : merged
                      ? const Color(0x35DCB8FF)
                      : const Color(0x40759F80),
                ),
                boxShadow: [
                  BoxShadow(
                    blurRadius: 12,
                    spreadRadius: 0,
                    offset: Offset.zero,
                    color: (pending ? _orange : color).withValues(
                      alpha: pending
                          ? .125
                          : merged
                          ? .13
                          : .145,
                    ),
                  ),
                ],
              ),
              child: IconButton(
                key: ValueKey('merge-choice-${row.block}-${row.line}'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 26,
                  height: 26,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: widget.enabled
                    ? () => _change(() => _draft.cycle(row))
                    : null,
                tooltip: context.l10n.syncDiffCycleHint(
                  row.numbers.first ?? row.numbers.nonNulls.first,
                  label,
                ),
                icon: SyncDiffIcon(icon, size: 15, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fileHeader(int source, bool compact) => Container(
    constraints: const BoxConstraints(minHeight: 54),
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 8 : 15,
      vertical: compact ? 10 : 13,
    ),
    child: Row(
      spacing: compact ? 6 : 10,
      children: [
        if (!compact)
          SyncDiffIcon(
            source == 0
                ? Icons.laptop_windows_outlined
                : Icons.smartphone_outlined,
            size: 20,
            color: _muted,
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (widget.localSources?[source] ?? source == 0)
                    ? context.l10n.syncLocalVersion
                    : context.l10n.syncRemoteVersion,
                style: _body(compact ? 13 : 14, weight: FontWeight.w600),
              ),
              Text(
                widget.sources[source],
                style: _body(compact ? 10 : 11, color: _muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _comparison(bool compact) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final largeText = scaler.scale(compact ? 12 : 14) / (compact ? 12 : 14);
      final documentWidth = compact && largeText > 1.3
          ? math.max(constraints.maxWidth, 520 * largeText)
          : constraints.maxWidth;
      final gutter = compact ? 34.0 : 44.0;
      final columns = widget.sources.length;
      final width = (documentWidth - 2 - gutter * (columns - 1)) / columns;
      final rows = _draft.rows
          .where(
            (row) =>
                (!_onlyConflicts || _draft.conflicts.contains(row.id)) &&
                (_query.isEmpty ||
                    row.values.nonNulls.any(
                      (text) => text.toLowerCase().contains(_query),
                    )),
          )
          .toList();
      final indexes = {
        for (final (index, row) in rows.indexed) 'diff-row:${row.id}': index,
      };
      final content = Container(
        width: documentWidth,
        decoration: BoxDecoration(
          color: _editor,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: const BoxDecoration(
                color: _headerSurface,
                border: Border(bottom: BorderSide(color: _border)),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var source = 0; source < columns; source++) ...[
                      if (source > 0)
                        Container(
                          width: gutter,
                          decoration: const BoxDecoration(
                            color: Color(0xFF100F0F),
                            border: Border.symmetric(
                              vertical: BorderSide(color: _border),
                            ),
                          ),
                          child: const SyncDiffIcon(
                            Icons.vertical_split_outlined,
                            size: 15,
                            color: Color(0xFF736C68),
                          ),
                        ),
                      Expanded(child: _fileHeader(source, compact)),
                    ],
                  ],
                ),
              ),
            ),
            Stack(
              children: [
                Positioned.fill(
                  child: Row(
                    children: [
                      for (var source = 0; source < columns; source++) ...[
                        if (source > 0)
                          Container(
                            width: gutter,
                            decoration: const BoxDecoration(
                              color: Color(0xFF100F0F),
                              border: Border.symmetric(
                                vertical: BorderSide(color: _border),
                              ),
                            ),
                          ),
                        const Expanded(child: SizedBox()),
                      ],
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: rows.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              context.l10n.syncDiffNoResults,
                              style: _body(13, color: _muted),
                            ),
                          ),
                        )
                      : ListView.builder(
                          key: const ValueKey('merge-comparison'),
                          controller: _scroll,
                          primary: false,
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: rows.length,
                          findChildIndexCallback: (key) =>
                              key is ValueKey<String>
                              ? indexes[key.value]
                              : null,
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            return SizedBox(
                              key: ValueKey('diff-row:${row.id}'),
                              height: _rowHeight(row, width, compact),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (
                                    var source = 0;
                                    source < columns;
                                    source++
                                  ) ...[
                                    if (source > 0)
                                      SizedBox(
                                        width: gutter,
                                        child: _decision(row),
                                      ),
                                    Expanded(
                                      child: _cell(row, source, compact),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ],
        ),
      );
      return documentWidth > constraints.maxWidth
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: content,
            )
          : content;
    },
  );

  Future<void> _edit() async {
    if (!widget.enabled || !_draft.canApply) return;
    final edited = await showDialog<String>(
      context: context,
      builder: (context) => _NoteResultDialog(text: _draft.text),
    );
    if (!mounted) return;
    if (edited != null) {
      setState(() => _draft.edit(edited));
      widget.onChanged?.call();
    }
  }

  Widget _preview(bool compact) {
    final lines = _draft.preview(
      unresolvedLabel: context.l10n.syncDiffUnresolvedRow,
    );
    return Container(
      decoration: BoxDecoration(
        color: _editor,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 8 : 10,
            ),
            decoration: const BoxDecoration(
              color: _headerSurface,
              border: Border(bottom: BorderSide(color: _border)),
            ),
            child: Row(
              spacing: 8,
              children: [
                const SyncDiffIcon(
                  Icons.description_outlined,
                  size: 15,
                  color: _muted,
                ),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        context.l10n.syncMergeResult,
                        style: _body(14, weight: FontWeight.w600),
                      ),
                      Text(
                        '· ${context.l10n.syncMergeLineCount(lines.length)}',
                        style: _body(11, color: _muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('merge-edit-result'),
                  tooltip: context.l10n.syncMergeEditResult,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: widget.enabled && _draft.canApply ? _edit : null,
                  icon: const SyncDiffIcon(
                    Icons.edit_outlined,
                    size: 15,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.builder(
              key: const ValueKey('merge-result-preview'),
              primary: false,
              shrinkWrap: true,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(0, 7, 0, 10),
              itemCount: lines.length,
              itemBuilder: (context, index) {
                final origin = lines[index].origin;
                return ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 27),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: compact ? 25 : 34,
                          child: Text(
                            '${index + 1}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 12,
                              height: 22 / 12,
                              color: Color(0xFF736C68),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: _text(
                              lines[index].text,
                              _body(
                                compact ? 12 : 13,
                                height: compact ? 19 / 12 : 22 / 13,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: compact ? 32 : 44,
                          child: origin == 'merge'
                              ? const SyncDiffIcon(
                                  Icons.merge_type_rounded,
                                  size: 14,
                                  color: _purple,
                                )
                              : Text(
                                  origin == 'pending' ? '…' : origin ?? '',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 11,
                                    color: origin == 'pending'
                                        ? _peach
                                        : _green,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: syncConflictScrollBehavior,
    child: Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(
          fontFamily: 'Inter',
          bodyColor: _fg,
          displayColor: _fg,
        ),
        colorScheme: const ColorScheme.dark(
          primary: _orange,
          onPrimary: Color(0xFF0C0B0B),
          surface: _panel,
          onSurface: _fg,
          secondary: _purple,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 680;
          final inset = compact ? 12.0 : 24.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(compact),
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 16),
                child: _toolbar(compact),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _comparison(compact),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 8, 2, 16),
                      child: Row(
                        spacing: 6,
                        children: [
                          const SyncDiffIcon(
                            Icons.mouse_outlined,
                            size: 13,
                            color: _muted,
                          ),
                          Expanded(
                            child: Text(
                              context.l10n.syncDiffClickHint,
                              style: _body(compact ? 10 : 11, color: _muted),
                            ),
                          ),
                          const SyncDiffIcon(
                            Icons.arrow_back_rounded,
                            size: 13,
                            color: _muted,
                          ),
                          const SyncDiffIcon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: _muted,
                          ),
                          const SyncDiffIcon(
                            Icons.merge_type_rounded,
                            size: 13,
                            color: _muted,
                          ),
                        ],
                      ),
                    ),
                    _preview(compact),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _NoteResultDialog extends StatefulWidget {
  const _NoteResultDialog({required this.text});
  final String text;
  @override
  State<_NoteResultDialog> createState() => _NoteResultDialogState();
}

class _NoteResultDialogState extends State<_NoteResultDialog> {
  late final _editor = TextEditingController(text: widget.text);
  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: syncConflictScrollBehavior,
    child: AlertDialog(
      backgroundColor: _panel,
      title: Text(
        context.l10n.syncMergeEditResult,
        style: _body(18, weight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 620,
        child: TextField(
          key: const ValueKey('sync-note-merge-result'),
          controller: _editor,
          minLines: 8,
          maxLines: 20,
          scrollPhysics: const ClampingScrollPhysics(),
          style: _body(14),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _editor.text),
          child: Text(context.l10n.save),
        ),
      ],
    ),
  );
}

class SyncNoteMergeFooter extends StatelessWidget {
  const SyncNoteMergeFooter({
    super.key,
    required this.draft,
    required this.enabled,
    required this.onCancel,
    required this.onDraft,
    required this.onApply,
  });
  final SyncNoteMergeDraft draft;
  final bool enabled;
  final VoidCallback onCancel, onDraft, onApply;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final status = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          SyncDiffIcon(
            draft.canApply ? Icons.check_rounded : Icons.error_outline_rounded,
            size: 14,
            color: draft.canApply ? _green : _peach,
          ),
          Flexible(
            child: Text(
              draft.canApply
                  ? context.l10n.syncDiffAllResolved
                  : context.l10n.syncDiffResolved(
                      draft.conflicts.length - draft.unresolvedCount,
                      draft.conflicts.length,
                    ),
              style: _body(12, color: _muted),
            ),
          ),
        ],
      );
      final actions = Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton(
            onPressed: enabled ? onCancel : null,
            style: TextButton.styleFrom(
              foregroundColor: _muted,
              textStyle: _body(12),
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('merge-save-draft'),
            style: _buttonStyle(),
            onPressed: enabled ? onDraft : null,
            child: Text(context.l10n.syncDiffDraft),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: enabled && draft.canApply
                  ? const [BoxShadow(color: Color(0x26FF5C00), blurRadius: 16)]
                  : null,
            ),
            child: TextButton.icon(
              key: const ValueKey('merge-apply'),
              style: _buttonStyle(primary: true),
              onPressed: enabled && draft.canApply ? onApply : null,
              icon: const SyncDiffIcon(Icons.check_rounded, size: 14),
              label: Text(context.l10n.syncDiffApply),
            ),
          ),
        ],
      );
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: constraints.maxWidth < 680 ? 12 : 24,
          vertical: 13,
        ),
        decoration: const BoxDecoration(
          color: Color(0xE61C1A1A),
          border: Border(top: BorderSide(color: _border)),
        ),
        child: constraints.maxWidth < 680
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  status,
                  Align(alignment: Alignment.centerRight, child: actions),
                ],
              )
            : Row(
                children: [
                  Expanded(child: status),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: actions,
                    ),
                  ),
                ],
              ),
      );
    },
  );
}
