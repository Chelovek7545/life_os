import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:life_os/features/settings/settings_service.dart';

import '../life_graph_screen.dart';
import 'canvas_visuals.dart';
import 'confirm_graph_deletion.dart';
import 'create_canvas_dialog.dart';
import 'package:life_os/core/ui/pulse_style.dart';

enum _CanvasAction { open, delete }

enum _CanvasFilter {
  all,
  structured,
  free;

  String label(BuildContext context) => switch (this) {
    all => context.l10n.allCanvases,
    structured => context.l10n.canvasFromStructure,
    free => context.l10n.freeCanvases,
  };
}

enum _CanvasSort {
  recent,
  name;

  String label(BuildContext context) => switch (this) {
    recent => context.l10n.recentCanvasesFirst,
    name => context.l10n.sortCanvasesByName,
  };
}

class CanvasesPanel extends StatefulWidget {
  const CanvasesPanel({
    super.key,
    required this.model,
    this.embedded = false,
    this.dashboard = false,
  });
  final PulseScreenViewModel model;
  final bool embedded;
  final bool dashboard;

  @override
  State<CanvasesPanel> createState() => _CanvasesPanelState();
}

class _CanvasesPanelState extends State<CanvasesPanel> {
  static final _searchBlur = ImageFilter.blur(sigmaX: 8, sigmaY: 8);

  final _headerSizeKey = GlobalKey();
  double _headerHeight = 0;
  bool _headerMeasureQueued = false;

  String _query = '';
  _CanvasFilter _filter = _CanvasFilter.all;
  _CanvasSort _sort = _CanvasSort.recent;

  @override
  void initState() {
    super.initState();
    _measureHeader();
  }

  @override
  void didUpdateWidget(covariant CanvasesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.embedded != widget.embedded) _measureHeader();
  }

  void _measureHeader() {
    if (_headerMeasureQueued) return;
    _headerMeasureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _headerMeasureQueued = false;
      if (!mounted) return;
      final box = _headerSizeKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize && box.size.height != _headerHeight) {
        setState(() => _headerHeight = box.size.height);
      }
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<CanvasSummary>>(
    stream: widget.model.canvasesStream,
    initialData: widget.model.canvases,
    builder: (context, snapshot) {
      final all = snapshot.data ?? widget.model.canvases;
      final boards =
          all.where((board) {
            final matches = switch (_filter) {
              _CanvasFilter.structured => board.sourceId != null,
              _CanvasFilter.free => board.sourceId == null,
              _CanvasFilter.all => true,
            };
            return matches && board.title.toLowerCase().contains(_query);
          }).toList()..sort((left, right) {
            if (_sort == _CanvasSort.recent) {
              final order = (right.updatedAt?.millisecondsSinceEpoch ?? 0)
                  .compareTo(left.updatedAt?.millisecondsSinceEpoch ?? 0);
              if (order != 0) return order;
            }
            return left.title.toLowerCase().compareTo(
              right.title.toLowerCase(),
            );
          });
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = switch (constraints.maxWidth) {
            >= 820 => 3,
            >= 510 => 2,
            _ => 1,
          };
          final header = Padding(
            key: const ValueKey('canvases.header'),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(context, constraints.maxWidth),
                if (all.isNotEmpty) ...[const SizedBox(height: 12), _toolbar()],
              ],
            ),
          );
          final cards = CustomScrollView(
            key: const ValueKey('canvases.cards'),
            primary: false,
            shrinkWrap: widget.embedded,
            physics: widget.embedded
                ? const NeverScrollableScrollPhysics()
                : widget.dashboard
                ? null
                : const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (!widget.embedded)
                SliverToBoxAdapter(child: SizedBox(height: _headerHeight + 24)),
              if (snapshot.hasError)
                SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverToBoxAdapter(
                    child: OutlinedButton.icon(
                      onPressed: widget.model.retryCanvasCatalog,
                      icon: const Icon(Icons.refresh),
                      label: Text(context.l10n.retryCanvases),
                    ),
                  ),
                ),
              if (boards.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(23),
                    child: Column(
                      children: [
                        Icon(
                          canvasIcon,
                          size: 29,
                          color: canvasKindColor('sphere', context.colors),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          all.isEmpty
                              ? context.l10n.noCanvases
                              : context.l10n.noMatchingCanvases,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          all.isEmpty
                              ? context.l10n.noCanvasesHelp
                              : context.l10n.noMatchingCanvasesHelp,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: canvasMutedFor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: columns == 1 ? 147 : 164,
                    ),
                    itemCount: boards.length,
                    itemBuilder: (context, i) => _CanvasTile(
                      key: ValueKey('canvas:${boards[i].id}'),
                      canvas: boards[i],
                      onOpen: () =>
                          openCanvasBoard(context, widget.model, boards[i]),
                      onDelete: () => confirmGraphDeletion(
                        this.context,
                        title: context.l10n.deleteCanvasTitle(boards[i].title),
                        description: context.l10n.deleteCanvasDescription,
                        failureMessage: context.l10n.deleteCanvasError,
                        delete: () => widget.model.deleteCanvas(boards[i]),
                      ),
                    ),
                  ),
                ),
            ],
          );
          if (widget.embedded) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, const SizedBox(height: 12), cards],
            );
          }
          final headerBackground = widget.dashboard
              ? context.colors.surface
              : context.colors.surfaceDim;
          final catalog = Stack(
            children: [
              Positioned.fill(child: cards),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _headerHeight + 24,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const ValueKey('canvases.header.gradient'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          headerBackground,
                          headerBackground.withValues(alpha: .85),
                          headerBackground.withValues(alpha: .48),
                          headerBackground.withValues(alpha: 0),
                        ],
                        stops: const [0, .35, .76, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    _measureHeader();
                    return false;
                  },
                  child: SizeChangedLayoutNotifier(
                    key: _headerSizeKey,
                    child: header,
                  ),
                ),
              ),
            ],
          );
          if (!widget.dashboard || all.isEmpty) return catalog;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: catalog),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.onSurface,
                    side: BorderSide(
                      color: context.colors.surfaceContainerHigh,
                    ),
                  ),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => Dialog(
                      insetPadding: const EdgeInsets.all(14),
                      child: SizedBox(
                        width: 900,
                        height: MediaQuery.sizeOf(context).height * .8,
                        child: Column(
                          children: [
                            const Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: CloseButton(),
                            ),
                            Expanded(child: CanvasesPanel(model: widget.model)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  child: Text(
                    context.l10n.allCanvases,
                    style: PulseStyle.controlText,
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  Widget _header(BuildContext context, double width) {
    final compact =
        width < (widget.dashboard ? 320 : 390) ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final primary = widget.dashboard
        ? canvasPrimaryButton(context).copyWith(
            backgroundColor: WidgetStatePropertyAll(
              context.colors.primaryContainer,
            ),
            foregroundColor: WidgetStatePropertyAll(context.colors.surfaceDim),
          )
        : canvasPrimaryButton(context);
    void create() => showCreateCanvas(context, widget.model);
    return Row(
      children: [
        const CanvasBadge(size: 34),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            context.l10n.canvases,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        if (compact)
          Tooltip(
            message: context.l10n.newCanvas,
            child: FilledButton(
              key: const ValueKey('canvas-create'),
              onPressed: create,
              style: primary.copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(38, 38)),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              child: const Icon(Icons.add, size: 19),
            ),
          )
        else
          FilledButton.icon(
            key: const ValueKey('canvas-create'),
            onPressed: create,
            style: primary,
            icon: const Icon(Icons.add, size: 19),
            label: Text(
              context.l10n.newCanvas,
              style: widget.dashboard ? PulseStyle.controlText : null,
            ),
          ),
      ],
    );
  }

  Widget _toolbar() => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ValueListenableBuilder<bool>(
            valueListenable: SettingsService.hasBlur,
            builder: (context, blur, child) => BackdropFilter(
              filter: _searchBlur,
              enabled: blur,
              child: child,
            ),
            child: TextField(
              onChanged: (text) =>
                  setState(() => _query = text.trim().toLowerCase()),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: context.l10n.searchCanvases,
                prefixIcon: const Icon(Icons.search, size: 18),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 4),
      PopupMenuButton<_CanvasFilter>(
        tooltip: context.l10n.canvasFilterTooltip(_filter.label(context)),
        icon: Icon(
          Icons.filter_alt_outlined,
          color: _filter == _CanvasFilter.all
              ? canvasMutedFor(context)
              : context.colors.primary,
        ),
        initialValue: _filter,
        onSelected: (value) => setState(() => _filter = value),
        itemBuilder: (_) => [
          for (final value in _CanvasFilter.values)
            PopupMenuItem(value: value, child: Text(value.label(context))),
        ],
      ),
      PopupMenuButton<_CanvasSort>(
        tooltip: context.l10n.canvasSortTooltip(_sort.label(context)),
        icon: Icon(Icons.sort, color: canvasMutedFor(context)),
        initialValue: _sort,
        onSelected: (value) => setState(() => _sort = value),
        itemBuilder: (_) => [
          for (final value in _CanvasSort.values)
            PopupMenuItem(value: value, child: Text(value.label(context))),
        ],
      ),
    ],
  );
}

class _CanvasTile extends StatelessWidget {
  const _CanvasTile({
    super.key,
    required this.canvas,
    required this.onOpen,
    required this.onDelete,
  });
  final CanvasSummary canvas;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final labelHeight = 18 + scaler.scale(15) + scaler.scale(12);
    final kind = canvas.sourceKind ?? 'entity';
    return Material(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: canvasStrokeFor(context)),
      ),
      color: context.colors.surfaceContainer,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Ink(child: CanvasThumbnail.document(canvas.preview)),
            ),
            Divider(height: 1, color: canvasStrokeFor(context)),
            SizedBox(
              height: labelHeight,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          canvas.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(
                              canvasKindIcon(kind),
                              color: canvasKindColor(kind, context.colors),
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                [
                                  context.l10n.canvasCardCount(
                                    canvas.cardCount,
                                  ),
                                  if (canvas.updatedAt case final date?)
                                    MaterialLocalizations.of(
                                      context,
                                    ).formatCompactDate(date.toLocal()),
                                ].join(' · '),
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.12,
                                  color: canvasMutedFor(context),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_CanvasAction>(
                    tooltip: context.l10n.canvasActions,
                    icon: Icon(
                      Icons.more_horiz,
                      size: 19,
                      color: canvasMutedFor(context),
                    ),
                    onSelected: (action) => switch (action) {
                      _CanvasAction.open => onOpen(),
                      _CanvasAction.delete => onDelete(),
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: _CanvasAction.open,
                        child: Text(context.l10n.openCanvas),
                      ),
                      PopupMenuItem(
                        value: _CanvasAction.delete,
                        child: Text(context.l10n.deleteCanvas),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreateCanvas(
  BuildContext context,
  PulseScreenViewModel model, {
  String? sourceId,
}) async {
  final canvas = await showDialog<CanvasSummary>(
    context: context,
    builder: (_) => CreateCanvasDialog(model: model, sourceId: sourceId),
  );
  if (canvas != null && context.mounted) {
    await openCanvasBoard(context, model, canvas);
  }
}

Future<void> openCanvasBoard(
  BuildContext context,
  PulseScreenViewModel model,
  CanvasSummary canvas, {
  String? focusId,
}) async {
  final navigator = Navigator.of(context);
  try {
    CanvasSummary? next = canvas;
    while (context.mounted && next != null) {
      final graph = await model.openCanvas(next);
      try {
        if (!navigator.mounted) return;
        next = await navigator.push(
          MaterialPageRoute<CanvasSummary>(
            builder: (_) => LifeGraphScreen(
              viewModel: graph,
              canvasChoices: model.canvases,
              initialFocusId: focusId,
            ),
          ),
        );
        focusId = null;
      } finally {
        await graph.dispose();
      }
      if (context.mounted) await model.reloadCanvases();
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.openCanvasError(error.toString()))),
      );
    }
  }
}

enum _RelatedCanvasAction { create }

Future<void> showRelatedCanvases(
  BuildContext context,
  PulseScreenViewModel model, {
  required String sourceId,
  required String title,
}) async {
  final result = await showDialog<Object>(
    context: context,
    builder: (context) {
      final related = model.canvases.where(
        (canvas) => canvas.sourceId == sourceId,
      );
      return SimpleDialog(
        title: Text(context.l10n.relatedCanvasesTitle(title)),
        children: [
          for (final canvas in related)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, canvas),
              child: Text(canvas.title),
            ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(context, _RelatedCanvasAction.create),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add),
              title: Text(context.l10n.newCanvas),
            ),
          ),
        ],
      );
    },
  );
  if (!context.mounted) return;
  if (result is CanvasSummary) {
    await openCanvasBoard(context, model, result);
  } else if (result == _RelatedCanvasAction.create) {
    await showCreateCanvas(context, model, sourceId: sourceId);
  }
}
