import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/l10n/l10n.dart';

import 'canvas_visuals.dart';
import 'graph_theme.dart';

typedef CanvasSearchResult = ({
  String id,
  String kind,
  String title,
  String details,
});

class CanvasSearchController extends ChangeNotifier {
  bool _expanded = false;
  bool _notesOnly = false;
  bool get isExpanded => _expanded;
  bool get notesOnly => _notesOnly;

  void open({bool notesOnly = false}) {
    _expanded = true;
    _notesOnly = notesOnly;
    notifyListeners();
  }

  void close() {
    if (!_expanded) return;
    _expanded = false;
    notifyListeners();
  }
}

class CanvasSearchControl extends StatefulWidget {
  const CanvasSearchControl({
    super.key,
    required this.controller,
    required this.cards,
    required this.onSelected,
    this.expandedWidth = 320,
  });
  final CanvasSearchController controller;
  final List<CanvasSearchResult> cards;
  final ValueChanged<CanvasSearchResult> onSelected;
  final double expandedWidth;

  @override
  State<CanvasSearchControl> createState() => _CanvasSearchControlState();
}

class _CanvasSearchControlState extends State<CanvasSearchControl> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _menu = MenuController();
  final _scroll = ScrollController();
  final _tapGroup = Object();
  List<CanvasSearchResult> _matches = const [];
  int _active = 0;
  bool _queued = false;
  bool get _expanded => widget.controller.isExpanded;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_controllerChanged);
    if (_expanded) _scheduleMenu();
  }

  @override
  void didUpdateWidget(CanvasSearchControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_controllerChanged);
      widget.controller.addListener(_controllerChanged);
    }
    _match();
    _scheduleMenu();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_controllerChanged);
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _controllerChanged() {
    if (!_expanded) {
      _menu.close();
      _focus.unfocus();
      _text.clear();
    }
    setState(() {
      _active = 0;
      _match();
    });
    _scheduleMenu(focus: _expanded);
  }

  void _match() {
    final query = _text.text.trim().toLowerCase();
    _matches = query.isEmpty
        ? const []
        : widget.cards
              .where(
                (card) =>
                    (!widget.controller.notesOnly || card.kind == 'note') &&
                    '${card.title}\n${card.details}'.toLowerCase().contains(
                      query,
                    ),
              )
              .toList();
    int rank(CanvasSearchResult card) {
      final title = card.title.toLowerCase();
      return title.startsWith(query) ? 0 : (title.contains(query) ? 1 : 2);
    }

    if (_matches.isNotEmpty) {
      _matches.sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.title.compareTo(b.title);
      });
    }
    _active = _matches.isEmpty ? 0 : _active.clamp(0, _matches.length - 1);
  }

  void _scheduleMenu({bool focus = false}) {
    if (focus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _expanded) _focus.requestFocus();
      });
    }
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted) return;
      if (_expanded && _text.text.trim().isNotEmpty) {
        if (!_menu.isOpen) _menu.open();
      } else {
        _menu.close();
      }
    });
  }

  void _select(CanvasSearchResult card) {
    widget.controller.close();
    widget.onSelected(card);
  }

  double _rowHeight(BuildContext context) =>
      math.max(60, MediaQuery.textScalerOf(context).scale(44) + 16);

  void _move(int delta) {
    if (_matches.isEmpty) return;
    setState(() => _active = (_active + delta) % _matches.length);
    if (_scroll.hasClients) {
      final position = _scroll.position;
      final height = _rowHeight(context);
      final offset =
          (_active * height - position.viewportDimension / 2 + height / 2)
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(offset);
      } else {
        _scroll.animateTo(
          offset,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: _control(context),
  );

  Widget _control(BuildContext context) => TapRegion(
    groupId: _tapGroup,
    onTapOutside: (_) => widget.controller.close(),
    child: RawMenuAnchor(
      controller: _menu,
      consumeOutsideTaps: false,
      useRootOverlay: true,
      overlayBuilder: _results,
      builder: (context, _, _) => LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(widget.expandedWidth, constraints.maxWidth);
          return AnimatedContainer(
            key: const ValueKey('canvas-search-control'),
            width: _expanded ? width : 38,
            height: 38,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeInOutCubic,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppGraphThemes.of(context).controlsBg,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(
                color: _expanded
                    ? context.colors.primary.withValues(alpha: .5)
                    : AppGraphThemes.of(context).border,
              ),
            ),
            child: _expanded
                ? OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: width,
                    maxWidth: width,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 38,
                          child: Icon(
                            widget.controller.notesOnly
                                ? Icons.find_in_page_outlined
                                : Icons.search,
                            size: 19,
                            color: context.colors.primary,
                          ),
                        ),
                        Expanded(
                          child: Focus(
                            onKeyEvent: (_, event) {
                              if (event is! KeyDownEvent &&
                                  event is! KeyRepeatEvent) {
                                return KeyEventResult.ignored;
                              }
                              if (event.logicalKey ==
                                  LogicalKeyboardKey.escape) {
                                widget.controller.close();
                              } else if (event.logicalKey ==
                                  LogicalKeyboardKey.arrowDown) {
                                _move(1);
                              } else if (event.logicalKey ==
                                  LogicalKeyboardKey.arrowUp) {
                                _move(-1);
                              } else {
                                return KeyEventResult.ignored;
                              }
                              return KeyEventResult.handled;
                            },
                            child: TextField(
                              key: const ValueKey('canvas-search-field'),
                              groupId: _tapGroup,
                              controller: _text,
                              focusNode: _focus,
                              textInputAction: TextInputAction.search,
                              style: context.typography.bodySm.copyWith(
                                color: context.colors.onSurface,
                                height: 1.2,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                hintText: widget.controller.notesOnly
                                    ? context.l10n.searchNotes
                                    : context.l10n.titleOrText,
                                hintStyle: context.typography.bodySm.copyWith(
                                  color: context.colors.onSurfaceVariant
                                      .withValues(alpha: .65),
                                ),
                              ),
                              onChanged: (_) {
                                setState(() {
                                  _active = 0;
                                  _match();
                                });
                                _scheduleMenu();
                              },
                              onSubmitted: (_) {
                                if (_matches.isNotEmpty) {
                                  _select(_matches[_active]);
                                }
                              },
                              onTapOutside: (_) => widget.controller.close(),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.close,
                          onPressed: widget.controller.close,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 36,
                          ),
                          icon: Icon(
                            Icons.close,
                            size: 16,
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  )
                : graph.ControlButton(
                    theme: AppGraphThemes.of(context),
                    icon: Icons.search,
                    tooltip: context.l10n.searchCanvas,
                    size: 38,
                    onTap: widget.controller.open,
                  ),
          );
        },
      ),
    ),
  );

  Widget _results(BuildContext context, RawMenuOverlayInfo info) {
    final media = MediaQuery.of(context);
    final width = math.min(
      math.max(280.0, info.anchorRect.width),
      info.overlaySize.width - media.padding.horizontal - 32,
    );
    final left = info.anchorRect.left.clamp(
      media.padding.left + 16,
      info.overlaySize.width - media.padding.right - width - 16,
    );
    final top = info.anchorRect.bottom + 8;
    final available = math.max(
      0.0,
      info.overlaySize.height -
          media.viewInsets.bottom -
          media.padding.bottom -
          top -
          16,
    );
    return Stack(
      children: [
        Positioned(
          top: top,
          left: left,
          width: width,
          child: TextFieldTapRegion(
            groupId: _tapGroup,
            child: TapRegion(
              groupId: info.tapRegionGroupId,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                builder: (_, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, (1 - value) * -4),
                    child: child,
                  ),
                ),
                child: GlassPanel(
                  key: const ValueKey('canvas-search-results'),
                  borderRadius: 16,
                  color: context.colors.surface.withValues(alpha: .93),
                  child: Material(
                    color: Colors.transparent,
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.min(360, available),
                      ),
                      child: _matches.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                context.l10n.nothingFound,
                                style: context.typography.bodySm,
                              ),
                            )
                          : ListView.builder(
                              controller: _scroll,
                              primary: false,
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(4),
                              itemExtent: _rowHeight(context),
                              itemCount: _matches.length,
                              itemBuilder: (context, index) {
                                final card = _matches[index];
                                return Semantics(
                                  selected: index == _active,
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      color: index == _active
                                          ? context.colors.primary.withValues(
                                              alpha: .1,
                                            )
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: InkWell(
                                      key: ValueKey(
                                        'canvas-search-result-${card.id}',
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _select(card),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              canvasKindIcon(card.kind),
                                              size: 19,
                                              color: canvasKindColor(
                                                card.kind,
                                                context.colors,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    card.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: context
                                                        .typography
                                                        .bodySm
                                                        .copyWith(
                                                          color: context
                                                              .colors
                                                              .onSurface,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                  Text(
                                                    canvasKindLabel(
                                                      context,
                                                      card.kind,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: context
                                                        .typography
                                                        .bodySm
                                                        .copyWith(
                                                          fontSize: 11,
                                                          color: context
                                                              .colors
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Icon(
                                              Icons.north_west,
                                              size: 14,
                                              color: context
                                                  .colors
                                                  .onSurfaceVariant,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

@Preview(name: 'Поиск на канвасе', size: Size(720, 440))
@Preview(name: 'Поиск на узком канвасе', size: Size(360, 440))
Widget canvasSearchPreview() => const _SearchPreview();

class _SearchPreview extends StatefulWidget {
  const _SearchPreview();
  @override
  State<_SearchPreview> createState() => _SearchPreviewState();
}

class _SearchPreviewState extends State<_SearchPreview> {
  final _controller = CanvasSearchController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.surfaceDim,
    body: Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: CanvasSearchControl(
          controller: _controller,
          cards: const [
            (
              id: 'project',
              kind: 'project',
              title: 'Pulse',
              details: 'Приложение',
            ),
            (
              id: 'task',
              kind: 'task',
              title: 'Pulse — новый поиск',
              details: '',
            ),
            (id: 'note', kind: 'note', title: 'Идеи для Pulse', details: ''),
          ],
          onSelected: (_) {},
        ),
      ),
    ),
  );
}
