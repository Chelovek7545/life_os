import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:life_os/core/ui/scroll/scroll_tooltip_guard.dart';
import 'package:life_os/core/ui/pulse_intro.dart';
import 'package:life_os/l10n/l10n.dart';

import '../../data/pulse_board_layout_store.dart';
import '../pulse_board_layout.dart';
import 'package:life_os/core/ui/pulse_style.dart';

class PulseBoardWidget {
  const PulseBoardWidget(
    this.id,
    this.title,
    this.icon,
    this.builder, {
    this.summary,
    this.minHeight = 170,
    this.ownsSurface = false,
  });

  final String id;
  final String title;
  final IconData icon;
  final WidgetBuilder builder;
  final WidgetBuilder? summary;
  final double minHeight;
  final bool ownsSurface;
}

class PulseBoard extends StatefulWidget {
  const PulseBoard({
    super.key,
    required this.widgets,
    this.header,
    this.layoutStore,
  });

  final List<PulseBoardWidget> widgets;
  final Widget Function(BuildContext, Widget)? header;
  final PulseBoardLayoutStore? layoutStore;

  @override
  State<PulseBoard> createState() => _PulseBoardState();
}

enum _LayoutAction { overview, daily, save }

class _PulseBoardState extends State<PulseBoard> {
  late final _layouts = widget.layoutStore ?? PulseBoardLayoutStore();
  PulseBoardLayout _active = PulseBoardLayout.overview;
  PulseBoardLayout? _draft;
  PulseBoardLayout? _draftBase;
  Map<String, PulseBoardLayout> _saved = {};
  bool _ready = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _layouts.changes.addListener(_reloadLayouts);
    unawaited(_restore());
  }

  Future<void> _restore() async {
    PulseBoardLayouts? stored;
    try {
      stored = await _layouts.runExclusive(_layouts.read);
    } on PlatformException {
      // The board still opens when the preferences service is unavailable.
    }
    if (!mounted) return;
    setState(() {
      final layouts = _layouts.changes.value ?? stored;
      _active = layouts?.active ?? PulseBoardLayout.overview;
      _saved = layouts?.saved ?? {};
      _ready = true;
    });
  }

  void _reloadLayouts() {
    final layouts = _layouts.changes.value!;
    setState(() {
      _active = layouts.active;
      _saved = layouts.saved;
    });
  }

  @override
  void dispose() {
    _layouts.changes.removeListener(_reloadLayouts);
    super.dispose();
  }

  Future<void> _save(PulseBoardLayout layout, {String? name}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final base = identical(layout, _draft) ? _draftBase : null;
    try {
      await _layouts.runExclusive(() async {
        final latest = await _layouts.read();
        final active = latest?.active ?? _active;
        final saved = latest?.saved ?? _saved;
        if (name != null &&
            saved.keys.any((key) => key.toLowerCase() == name.toLowerCase())) {
          throw StateError('Pulse layout name already exists');
        }
        final result = base == null
            ? layout
            : PulseBoardLayout(
                wide: identical(base.wide, layout.wide)
                    ? active.wide
                    : layout.wide,
                narrow: identical(base.narrow, layout.narrow)
                    ? active.narrow
                    : layout.narrow,
              );
        await _layouts.write(
          PulseBoardLayouts(result, {...saved, ?name: result}),
        );
      });
      if (!mounted) return;
      setState(() {
        _draft = null;
        _draftBase = null;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.pulseBoardSaveError)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseLayout(Object selected) async {
    switch (selected) {
      case _LayoutAction.overview:
        await _save(PulseBoardLayout.overview);
      case _LayoutAction.daily:
        await _save(PulseBoardLayout.daily);
      case _LayoutAction.save:
        var name = '';
        final chosen = await showDialog<String>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, update) {
              final duplicate = _saved.keys.any(
                (key) => key.toLowerCase() == name.toLowerCase(),
              );
              void submit() {
                if (name.isNotEmpty && !duplicate) {
                  Navigator.of(context).pop(name);
                }
              }

              return AlertDialog(
                title: Text(context.l10n.pulseBoardSaveCopy),
                content: TextField(
                  autofocus: true,
                  maxLength: 48,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: context.l10n.pulseBoardLayoutName,
                    errorText: duplicate
                        ? context.l10n.pulseBoardDuplicateName
                        : null,
                  ),
                  onChanged: (value) => update(() => name = value.trim()),
                  onSubmitted: (_) => submit(),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: name.isEmpty || duplicate ? null : submit,
                    child: Text(context.l10n.save),
                  ),
                ],
              );
            },
          ),
        );
        if (mounted && chosen != null) {
          await _save(_draft ?? _active, name: chosen);
        }
      case String name:
        if (_saved[name] case final layout?) await _save(layout);
    }
  }

  Future<void> _openLibrary(PulseBoardSize size) async {
    final layout = _draft ?? _active;
    final grid = PulseGrid(size, layout.forSize(size));
    final placement = await showDialog<PulsePlacement>(
      context: context,
      builder: (_) => PulseWidgetLibrary(widgets: widget.widgets, grid: grid),
    );
    if (!mounted || placement == null) return;
    setState(() {
      _draftBase ??= layout;
      _draft = layout.withSize(
        size,
        List.unmodifiable([...grid.placements, placement]),
      );
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.maxWidth >= 900
          ? PulseBoardSize.wide
          : PulseBoardSize.narrow;
      final draft = _draft;
      final editing = draft != null;
      final active = draft ?? _active;
      final l10n = context.l10n;
      final catalog = {for (final item in widget.widgets) item.id: item};
      final layouts = PopupMenuButton<Object>(
        iconColor: context.colors.primary,
        tooltip: l10n.pulseBoardLayouts,
        icon: SvgPicture.asset(
          'assets/icons/layouts.svg',
          width: 24,
          height: 24,
          colorFilter: ColorFilter.mode(
            context.colors.primary,
            BlendMode.srcIn,
          ),
        ),
        enabled: _ready && !_saving,
        onSelected: _chooseLayout,
        itemBuilder: (context) => [
          if (!editing) ...[
            PopupMenuItem(
              value: _LayoutAction.overview,
              child: Text(l10n.pulseBoardOverview),
            ),
            PopupMenuItem(
              value: _LayoutAction.daily,
              child: Text(l10n.pulseBoardDaily),
            ),
            for (final name in _saved.keys)
              PopupMenuItem(value: name, child: Text(name)),
            const PopupMenuDivider(),
          ],
          PopupMenuItem(
            value: _LayoutAction.save,
            child: Text(l10n.pulseBoardSaveCopy),
          ),
        ],
      );
      final edit = TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: context.colors.primary,
          textStyle: PulseStyle.controlText,
          padding: const EdgeInsets.symmetric(horizontal: 13),
        ),
        icon: Icon(editing ? Icons.check : Icons.edit_outlined),
        label: Text(editing ? l10n.layoutDone : l10n.layoutEdit),
        onPressed: !_ready || _saving
            ? null
            : () {
                if (draft != null) {
                  unawaited(_save(draft));
                } else {
                  setState(() {
                    _draftBase = _active;
                    _draft = _active;
                  });
                }
              },
      );
      final controls = Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (editing) ...[
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _draft = null;
                      _draftBase = null;
                    }),
              child: Text(l10n.cancel),
            ),
            IconButton(
              color: context.colors.primary,
              tooltip: l10n.pulseWidgetLibrary,
              icon: const Icon(Icons.widgets_outlined),
              onPressed: _ready && !_saving ? () => _openLibrary(size) : null,
            ),
          ],
          DecoratedBox(
            key: const ValueKey('pulse.board.layout-controls'),
            decoration: PulseStyle.surfaceFor(
              context.colors,
              raised: true,
              radius: 12,
            ),
            child: SizedBox(
              height: 48,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  edit,
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    indent: 10,
                    endIndent: 10,
                    color: context.colors.surfaceContainerHigh,
                  ),
                  layouts,
                ],
              ),
            ),
          ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.header?.call(context, controls) ??
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: controls,
                ),
              ),
          if (editing)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                l10n.pulseBoardHelp,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                physics: const ClampingScrollPhysics(
                  parent: RangeMaintainingScrollPhysics(),
                ),
              ),
              child: _BoardCanvas(
                key: ValueKey(size),
                grid: PulseGrid(size, active.forSize(size)),
                rowHeight: widget.header != null && size == PulseBoardSize.wide
                    ? ((constraints.maxHeight - 106) / size.rows).clamp(
                        44.0,
                        62.0,
                      )
                    : 58,
                catalog: catalog,
                editing: editing && !_saving,
                onChange: (placements) => setState(
                  () => _draft = active.withSize(
                    size,
                    List.unmodifiable(placements),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class PulseWidgetLibrary extends StatelessWidget {
  const PulseWidgetLibrary({
    super.key,
    required this.widgets,
    required this.grid,
  });

  final List<PulseBoardWidget> widgets;
  final PulseGrid grid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Dialog(
      backgroundColor: context.colors.surfaceDim,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 600),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.pulseWidgetLibrary,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.close,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              itemCount: widgets.length,
              itemBuilder: (context, index) {
                final item = widgets[index];
                final added = grid.placements.any(
                  (placement) => placement.id == item.id,
                );
                final wide = grid.size == PulseBoardSize.wide;
                final available = grid.availableSpace(
                  item.id,
                  wide ? 6 : 16,
                  wide ? 4 : 5,
                );
                return Card(
                  child: ListTile(
                    leading: Icon(item.icon, color: context.colors.primary),
                    title: Text(item.title),
                    subtitle: available == null
                        ? Text(
                            added
                                ? l10n.pulseBoardAlreadyAdded
                                : l10n.pulseBoardNoSpace,
                          )
                        : Text('${available.cells.w} × ${available.cells.h}'),
                    trailing: IconButton(
                      tooltip: l10n.pulseBoardAddWidget,
                      icon: Icon(added ? Icons.check : Icons.add),
                      onPressed: available == null
                          ? null
                          : () => Navigator.pop(context, available),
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
}

typedef _Drag = ({
  PulsePlacement item,
  PulseEdge? edge,
  PulsePlacement? neighbor,
  Offset start,
  double scroll,
});

class _BoardCanvas extends StatefulWidget {
  const _BoardCanvas({
    super.key,
    required this.grid,
    required this.rowHeight,
    required this.catalog,
    required this.editing,
    required this.onChange,
  });

  final PulseGrid grid;
  final double rowHeight;
  final Map<String, PulseBoardWidget> catalog;
  final bool editing;
  final ValueChanged<List<PulsePlacement>> onChange;

  @override
  State<_BoardCanvas> createState() => _BoardCanvasState();
}

class _BoardCanvasState extends State<_BoardCanvas> {
  static const _gap = 12.0;
  double get _rowHeight => widget.rowHeight;
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  double _cellWidth = 0;
  _Drag? _drag;
  int? _pointerId;
  Offset? _pointer;
  Timer? _autoScroll;
  PulseMove? _preview;

  @override
  void didUpdateWidget(covariant _BoardCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.editing && _drag != null) _clear();
  }

  @override
  void dispose() {
    _clear();
    _scroll.dispose();
    super.dispose();
  }

  void _start(
    Offset position,
    PulsePlacement item, {
    PulseEdge? edge,
    PulsePlacement? neighbor,
  }) {
    if (_drag != null) return;
    _drag = (
      item: item,
      edge: edge,
      neighbor: neighbor,
      start: position,
      scroll: _scroll.offset,
    );
    _pointer = position;
    _autoScroll = Timer.periodic(const Duration(milliseconds: 24), (_) {
      final pointer = _pointer;
      if (edge == PulseEdge.left || edge == PulseEdge.right) return;
      final viewport = _viewport.currentContext?.findRenderObject();
      if (pointer == null || viewport is! RenderBox || !_scroll.hasClients) {
        return;
      }
      final y = viewport.globalToLocal(pointer).dy;
      final height = viewport.size.height;
      if (y < -30 || y > height + 30) return;
      final speed = y < 36
          ? -8.0
          : y > height - 36
          ? 8.0
          : 0.0;
      final next = (_scroll.offset + speed).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (next != _scroll.offset) {
        _scroll.jumpTo(next);
        _update(pointer);
      }
    });
    _update(position);
  }

  void _update(Offset position) {
    final drag = _drag;
    if (drag == null) return;
    _pointer = position;
    final delta = position - drag.start;
    final x = (delta.dx / _cellWidth).round();
    final y = ((delta.dy + _scroll.offset - drag.scroll) / _rowHeight).round();
    final edge = drag.edge;
    final preview = edge == null
        ? widget.grid.move(drag.item, x, y)
        : widget.grid.resize(
            drag.item,
            edge,
            edge == PulseEdge.left || edge == PulseEdge.right ? x : y,
            neighbor: drag.neighbor,
          );
    if (_preview?.target != preview.target ||
        _preview?.swapWith != preview.swapWith ||
        (_preview?.placements == null) != (preview.placements == null)) {
      setState(() => _preview = preview);
    }
  }

  void _clear() {
    _autoScroll?.cancel();
    _autoScroll = null;
    _drag = null;
    _pointerId = null;
    _preview = null;
    _pointer = null;
  }

  void _end({required bool commit}) {
    if (_drag == null) return;
    final result = _preview?.placements;
    setState(_clear);
    if (commit && result != null) widget.onChange(result);
  }

  Rect _rect(PulseCells cells) => Rect.fromLTWH(
    cells.x * _cellWidth + _gap / 2,
    cells.y * _rowHeight + _gap / 2,
    cells.w * _cellWidth - _gap,
    cells.h * _rowHeight - _gap,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final items = widget.grid.placements
          .where((item) => widget.catalog.containsKey(item.id))
          .toList();
      final rows = widget.editing
          ? widget.grid.size.rows
          : items.fold(1, (rows, item) => math.max(rows, item.cells.bottom));
      final width = constraints.maxWidth - 24;
      if (width <= _gap * PulseBoardSize.columns / PulseGrid.minWidth) {
        return const SizedBox.shrink();
      }
      _cellWidth = width / PulseBoardSize.columns;
      return SizedBox.expand(
        key: _viewport,
        child: ScrollTooltipGuard(
          controller: _scroll,
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: width,
              height: rows * _rowHeight,
              child: Stack(
                children: [
                  if (widget.editing)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CellLines(
                          context.colors,
                          Size(_cellWidth, _rowHeight),
                        ),
                      ),
                    ),
                  for (final item in items)
                    _tile(item, widget.catalog[item.id]!),
                  if (widget.editing) ...[
                    for (final item in items)
                      for (final edge in PulseEdge.values)
                        _handle(item, edge, _tileEdge(_rect(item.cells), edge)),
                    for (final first in items)
                      for (final second in items)
                        if (_sharedEdge(first, second) case final shared?
                            when _canResizeTogether(first, second, shared.edge))
                          _handle(
                            first,
                            shared.edge,
                            shared.rect,
                            neighbor: second,
                          ),
                  ],
                  if (_preview case final preview?)
                    ..._previewWidgets(context, preview),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _tile(PulsePlacement item, PulseBoardWidget panel) {
    final rect = _rect(item.cells);
    return Positioned.fromRect(
      key: ValueKey('pulse.board.tile.${item.id}'),
      rect: rect,
      child: PulseIntro.tile(
        context,
        row: item.cells.y,
        column: item.cells.x,
        child: _tileSurface(item, panel, rect),
      ),
    );
  }

  Widget _tileSurface(PulsePlacement item, PulseBoardWidget panel, Rect rect) {
    final showFrame =
        widget.editing ||
        !panel.ownsSurface ||
        rect.width < 220 ||
        rect.height < panel.minHeight;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        key: ValueKey('pulse.board.surface.${item.id}'),
        decoration: showFrame
            ? BoxDecoration(color: context.colors.surface)
            : const BoxDecoration(),
        foregroundDecoration: showFrame
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.colors.surfaceContainerHigh),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.editing)
              Row(
                children: [
                  Expanded(
                    child: _dragSurface(
                      key: ValueKey('pulse.board.move.${item.id}'),
                      item: item,
                      cursor: SystemMouseCursors.move,
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.drag_indicator_rounded,
                                size: 16,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                panel.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.pulseBoardRemoveWidget,
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => widget.onChange(
                      widget.grid.placements
                          .where((placement) => placement.id != item.id)
                          .toList(),
                    ),
                  ),
                ],
              ),
            Expanded(
              child: IgnorePointer(
                ignoring: widget.editing,
                child: ExcludeSemantics(
                  excluding: widget.editing,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      if (bounds.maxWidth < 220 ||
                          bounds.maxHeight < panel.minHeight) {
                        return _CompactTile(panel: panel);
                      }
                      return panel.builder(context);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Rect _tileEdge(Rect rect, PulseEdge edge) {
    const handle = 14.0;
    const corner = 16.0;
    return switch (edge) {
      PulseEdge.left => Rect.fromLTWH(
        rect.left,
        rect.top + corner,
        handle,
        rect.height - 2 * corner,
      ),
      PulseEdge.right => Rect.fromLTWH(
        rect.right - handle,
        rect.top + corner,
        handle,
        rect.height - 2 * corner,
      ),
      PulseEdge.top => Rect.fromLTWH(
        rect.left + corner,
        rect.top - 3,
        math.max(1, rect.width - 2 * corner),
        handle,
      ),
      PulseEdge.bottom => Rect.fromLTWH(
        rect.left + corner,
        rect.bottom - handle,
        math.max(1, rect.width - 2 * corner),
        handle,
      ),
    };
  }

  ({Rect rect, PulseEdge edge})? _sharedEdge(
    PulsePlacement first,
    PulsePlacement second,
  ) {
    final a = first.cells;
    final b = second.cells;
    const zone = 18.0;
    if (a.right == b.x) {
      final start = math.max(a.y, b.y);
      final end = math.min(a.bottom, b.bottom);
      if (end > start) {
        return (
          rect: Rect.fromLTWH(
            a.right * _cellWidth - zone / 2,
            start * _rowHeight + 10,
            zone,
            (end - start) * _rowHeight - 20,
          ),
          edge: PulseEdge.right,
        );
      }
    }
    if (a.bottom == b.y) {
      final start = math.max(a.x, b.x);
      final end = math.min(a.right, b.right);
      if (end > start) {
        return (
          rect: Rect.fromLTWH(
            start * _cellWidth + 3,
            a.bottom * _rowHeight - zone / 2,
            math.max(1, (end - start) * _cellWidth - 6),
            zone,
          ),
          edge: PulseEdge.bottom,
        );
      }
    }
    return null;
  }

  bool _canResizeTogether(
    PulsePlacement first,
    PulsePlacement second,
    PulseEdge edge,
  ) {
    return [-1, 1].any((step) {
      final result = widget.grid.resize(first, edge, step, neighbor: second);
      return result.placements != null && result.target != first.cells;
    });
  }

  Widget _handle(
    PulsePlacement item,
    PulseEdge edge,
    Rect rect, {
    PulsePlacement? neighbor,
  }) {
    final horizontal = edge == PulseEdge.left || edge == PulseEdge.right;
    final shared = neighbor != null;
    return Positioned.fromRect(
      key: ValueKey(
        shared
            ? 'pulse.board.shared.${item.id}.${neighbor.id}'
            : 'pulse.board.resize.${item.id}.${edge.name}',
      ),
      rect: rect,
      child: _dragSurface(
        item: item,
        edge: edge,
        neighbor: neighbor,
        cursor: horizontal
            ? SystemMouseCursors.resizeColumn
            : SystemMouseCursors.resizeRow,
        child: Center(
          child: SizedBox(
            width: horizontal ? 3 : math.min(shared ? 36 : 20, rect.width),
            height: horizontal ? math.min(shared ? 36 : 20, rect.height) : 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: shared
                    ? context.colors.primary
                    : context.colors.onSurface.withValues(alpha: .65),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dragSurface({
    Key? key,
    required PulsePlacement item,
    required MouseCursor cursor,
    required Widget child,
    PulseEdge? edge,
    PulsePlacement? neighbor,
  }) => MouseRegion(
    key: key,
    cursor: cursor,
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (_pointerId != null || event.buttons != kPrimaryButton) return;
          _pointerId = event.pointer;
          _start(event.position, item, edge: edge, neighbor: neighbor);
        },
        onPointerMove: (event) {
          if (event.pointer == _pointerId) _update(event.position);
        },
        onPointerUp: (event) {
          if (event.pointer == _pointerId) _end(commit: true);
        },
        onPointerCancel: (event) {
          if (event.pointer == _pointerId) _end(commit: false);
        },
        child: child,
      ),
    ),
  );

  List<Widget> _previewWidgets(BuildContext context, PulseMove preview) {
    final l10n = context.l10n;
    final drag = _drag!;
    final allowed = preview.placements != null;
    final color = allowed
        ? context.colors.primary
        : Theme.of(context).colorScheme.error;
    final partner = preview.swapWith ?? drag.neighbor?.id;
    return [
      if (partner != null && preview.placements != null)
        for (final item in preview.placements!)
          if (item.id == partner) _outline(_rect(item.cells), color),
      _outline(
        _rect(preview.target),
        color,
        label: !allowed
            ? l10n.pulseBoardBlocked
            : preview.swapWith != null
            ? l10n.pulseBoardSwap
            : '${preview.target.w} × ${preview.target.h}',
      ),
    ];
  }

  Widget _outline(Rect rect, Color color, {String? label}) =>
      Positioned.fromRect(
        rect: rect,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              border: Border.all(color: color, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: label == null
                ? null
                : Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: color),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
}

class _CompactTile extends StatelessWidget {
  const _CompactTile({required this.panel});
  final PulseBoardWidget panel;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: SizedBox(
            width: 580,
            height: math.min(620, MediaQuery.sizeOf(context).height * .8),
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: const CloseButton(),
                ),
                Expanded(child: Builder(builder: panel.builder)),
              ],
            ),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, bounds) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (bounds.maxHeight >= 82)
                Icon(panel.icon, color: context.colors.primary, size: 20),
              Flexible(
                child: Text(
                  panel.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              if (bounds.maxHeight >= 90 && panel.summary != null)
                Flexible(child: panel.summary!(context)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CellLines extends CustomPainter {
  final AppPalette colors;

  const _CellLines(this.colors, this.cell);
  final Size cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colors.borderGlass;
    for (var x = cell.width; x < size.width; x += cell.width) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = cell.height; y < size.height; y += cell.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_CellLines oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.cell != cell;
}
