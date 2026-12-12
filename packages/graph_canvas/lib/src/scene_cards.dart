part of '../graph_canvas.dart';

/// One drawing and its local action regions. No widgets are mounted per card.
class GraphSceneCard {
  const GraphSceneCard({
    required this.paint,
    required this.regions,
    this.plus,
    this.remove,
    this.checked = false,
    this.setCheckProgress,
  }) : assert(regions.length > 0);

  final void Function(
    Canvas,
    Size, {
    required double hover,
    required double hoverScale,
    required double selection,
    required double plusHover,
    required double plusScale,
    required double collapse,
    required bool hovered,
  })
  paint;

  /// The first region describes the card. Later regions take priority on tap.
  final List<CustomPainterSemantics> regions;
  final Rect? plus;
  final Rect? remove;
  final bool checked;
  final ValueChanged<double>? setCheckProgress;
}

typedef _SceneCardEntry = ({NodeState state, GraphSceneCard card});
typedef _CardHit = ({String id, Offset local});

/// Only the moving entries are advanced by the shared ticker.
class _CardMotion {
  _CardMotion(NodeState state, this.age, bool isChecked)
    : selection = state.selected ? 1 : 0,
      collapse = state.collapsed ? 1 : 0,
      check = isChecked ? 1 : 0;

  double age, selection, collapse, check;
  double press = 0;
  double hover = 0, scale = 0, plusHover = 0;
  double plusScale = 1, _start = 1, _target = 1, _elapsed = 140;

  bool advance(
    double ms,
    NodeState node,
    bool over,
    bool plus,
    bool down,
    bool checked,
    bool held,
  ) {
    var moving = false;
    double step(double value, bool on, int duration) {
      final result = (value + (on ? ms : -ms) / duration).clamp(0.0, 1.0);
      if (result != (on ? 1 : 0)) moving = true;
      return result;
    }

    age = math.min(900, age + ms);
    hover = step(hover, over, 200);
    scale = step(scale, over, 160);
    selection = step(selection, node.selected, 200);
    collapse = step(collapse, node.collapsed, 180);
    check = step(check, checked, 180);
    press = step(press, held && !down, 120);
    plusHover = step(plusHover, plus, 180);
    final target = down ? .85 : (plus ? 1.14 : 1.0);
    if (_target != target) {
      _start = plusScale;
      _target = target;
      _elapsed = 0;
    }
    _elapsed = math.min(140, _elapsed + ms);
    plusScale = ui.lerpDouble(
      _start,
      _target,
      Curves.easeOutBack.transform(_elapsed / 140),
    )!;
    return moving || age < 900 || _elapsed < 140;
  }
}

class _SceneCards extends StatefulWidget {
  const _SceneCards({
    required this.view,
    required this.cards,
    required this.origin,
    required this.animate,
  });
  final _GraphViewState view;
  final Map<String, _SceneCardEntry> cards;
  final Offset origin;
  final bool animate;

  @override
  State<_SceneCards> createState() => _SceneCardsState();
}

class _SceneCardsState extends State<_SceneCards>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _changes = ValueNotifier<int>(0);
  final _motions = <String, _CardMotion>{};
  final _moving = <String>{};
  Duration _last = Duration.zero;
  String? _hover, _plus, _pressed, _dragging, _held;
  _CardHit? _down;
  Drag? _link;
  String? _lastTap;
  Duration? _lastTapTime;
  Duration _downTime = Duration.zero;

  _GraphViewState get view => widget.view;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _sync(null);
  }

  @override
  void didUpdateWidget(_SceneCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(oldWidget);
  }

  void _sync(_SceneCards? old) {
    _motions.removeWhere((id, _) => !widget.cards.containsKey(id));
    _moving.removeWhere((id) => !widget.cards.containsKey(id));
    if (!widget.cards.containsKey(_hover)) _hover = _plus = null;
    for (final entry in widget.cards.entries) {
      final id = entry.key;
      final node = entry.value.state;
      final previous = old?.cards[id]?.state;
      if (previous == null) {
        // Scrolling into an already populated area must not replay the intro.
        final intro =
            !view._booted || (old != null && old.origin == widget.origin);
        _motions[id] = _CardMotion(
          node,
          !widget.animate || !intro
              ? 900
              : view._booted
              ? 0
              : -math.min(node.node.index * 120.0, 600.0),
          entry.value.card.checked,
        );
      }
      if (previous == null ||
          previous.selected != node.selected ||
          previous.collapsed != node.collapsed ||
          old?.cards[id]?.card.checked != entry.value.card.checked ||
          !widget.animate) {
        _schedule(id);
      }
    }
  }

  void _schedule(String? id) {
    if (id == null || !widget.cards.containsKey(id)) return;
    if (!widget.animate) {
      _advance(id, 2000);
      return;
    }
    _moving.add(id);
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  bool _advance(String id, double ms) => _motions[id]!.advance(
    ms,
    widget.cards[id]!.state,
    id == _hover,
    id == _plus,
    id == _pressed,
    widget.cards[id]!.card.checked,
    id == _held,
  );

  void _tick(Duration elapsed) {
    final ms = (elapsed - _last).inMicroseconds / 1000;
    _last = elapsed;
    _moving.removeWhere((id) => !_advance(id, ms));
    if (_moving.isEmpty) _ticker.stop();
    _changes.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _changes.dispose();
    super.dispose();
  }

  _CardHit? _hit(Offset local) {
    final world = local + widget.origin;
    // Include the controls protruding from the body, in reverse paint order.
    for (final id
        in view._nodeIndex
            .query(Rect.fromCircle(center: world, radius: 17))
            .reversed) {
      final entry = widget.cards[id];
      final visual = view._nodeVisuals[id];
      if (entry == null || visual == null || visual.vis < 1) continue;
      final point = world - visual.rect.topLeft;
      if (visual.rect.contains(world) ||
          entry.card.regions.any(
            (region) =>
                region.properties.button == true &&
                region.rect.contains(point) &&
                (region.rect != entry.card.remove || _hover == id),
          )) {
        return (id: id, local: point);
      }
    }
    return null;
  }

  void _onHover(_CardHit? hit) {
    final id = hit?.id;
    final plus =
        hit != null && widget.cards[id]!.card.plus?.contains(hit.local) == true
        ? id
        : null;
    if (id == _hover && plus == _plus) return;
    final old = _hover;
    _hover = id;
    _plus = plus;
    _schedule(old);
    _schedule(id);
    _changes.value++;
  }

  void _press(String? id) {
    if (_pressed == id) return;
    final old = _pressed;
    _pressed = id;
    _schedule(old);
    _schedule(id);
    _changes.value++;
  }

  void _pointerDown(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton) return;
    final hit = _down = _hit(event.localPosition);
    if (hit == null) return;
    _downTime = event.timeStamp;
    _hold(hit.id);
    view._tapModifiers[(false, hit.id)] = view._additive;
    if (widget.cards[hit.id]!.card.plus?.contains(hit.local) == true) {
      _press(hit.id);
    }
  }

  void _hold(String? id) {
    final old = _held;
    _held = id;
    _schedule(old);
    _schedule(id);
    _changes.value++;
  }

  void _tap(TapUpDetails details) {
    final hit = _hit(details.localPosition);
    if (hit == null || hit.id != _down?.id) return;
    final entry = widget.cards[hit.id]!;
    final regions = entry.card.regions;
    for (var i = regions.length - 1; i > 0; i--) {
      final region = regions[i];
      if (region.rect == entry.card.remove && _hover != hit.id) continue;
      if (region.rect.contains(hit.local) &&
          region.rect.contains(_down!.local) &&
          (region.properties.onTap != null || region.rect == entry.card.plus)) {
        _lastTap = null;
        region.properties.onTap?.call();
        return;
      }
    }
    if (_lastTap == hit.id &&
        _lastTapTime != null &&
        _downTime - _lastTapTime! <= kDoubleTapTimeout &&
        (entry.state.hasChildren || entry.state.collapsed)) {
      _lastTap = null;
      entry.state.toggleCollapse();
    } else {
      _lastTap = hit.id;
      _lastTapTime = _downTime;
      entry.state.select();
    }
  }

  void _longPress(LongPressStartDetails details) {
    final hit = _down;
    final entry = widget.cards[hit?.id];
    if (hit == null || entry == null) return;
    if (entry.state.selected && view._selection.length > 1) {
      view._contextSelection(details.globalPosition, node: hit.id);
      return;
    }
    entry.state.select();
    entry.card.regions.first.properties.onLongPress?.call();
  }

  void _start(DragStartDetails details) {
    final hit = _down;
    final entry = widget.cards[hit?.id];
    if (hit == null || entry == null) return;
    _lastTap = null;
    if (entry.card.plus?.contains(hit.local) == true &&
        entry.state.startConnection != null) {
      _link = entry.state.startConnection!(details.globalPosition);
    } else {
      _dragging = hit.id;
      entry.state.dragStart(details);
    }
  }

  void _update(DragUpdateDetails details) {
    final link = _link;
    if (link is _ConnectionDrag) {
      link.globalPosition = details.globalPosition;
      view._updateConnection(link, Offset.zero);
    } else if (link != null) {
      link.update(details);
    } else if (_dragging != null) {
      view._updateGroup(details);
    }
  }

  void _end(DragEndDetails? details) {
    final link = _link;
    _link = null;
    if (link != null) {
      if (details == null) {
        link.cancel();
      } else {
        link.end(details);
      }
    }
    if (_dragging != null) {
      _dragging = null;
      view._endGroup();
    }
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    hitTestBehavior: HitTestBehavior.deferToChild,
    cursor: SystemMouseCursors.grab,
    onEnter: (e) => _onHover(_hit(e.localPosition)),
    onHover: (e) => _onHover(_hit(e.localPosition)),
    onExit: (_) => _onHover(null),
    child: Listener(
      onPointerDown: _pointerDown,
      onPointerUp: (_) {
        _press(null);
        _hold(null);
      },
      onPointerCancel: (_) {
        _press(null);
        _hold(null);
      },
      child: GestureDetector(
        excludeFromSemantics: true,
        supportedDevices: _objectDragDevices,
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: _tap,
        onLongPressStart: _longPress,
        onSecondaryTapDown: view.widget.onSelectionContextMenu == null
            ? null
            : (details) {
                final hit = _hit(details.localPosition);
                if (hit != null) {
                  view._contextSelection(details.globalPosition, node: hit.id);
                }
              },
        onPanStart: _start,
        onPanUpdate: _update,
        onPanEnd: _end,
        onPanCancel: () => _end(null),
        child: CustomPaint(
          isComplex: true,
          painter: _CardsPainter(this),
          size: Size.infinite,
        ),
      ),
    ),
  );
}

class _CardsPainter extends CustomPainter {
  _CardsPainter(this.layer)
    : super(repaint: Listenable.merge([layer._changes, layer.view._motion]));
  final _SceneCardsState layer;

  @override
  bool hitTest(Offset position) => layer._hit(position) != null;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = layer.widget.origin;
    for (final entry in layer.widget.cards.entries) {
      final id = entry.key;
      final visual = layer.view._nodeVisuals[id];
      final m = layer._motions[id]!;
      if (visual == null || visual.vis <= 0 || m.age <= 0) continue;
      final rect = visual.rect;
      final center = rect.size.center(Offset.zero);
      canvas.save();
      canvas.translate(rect.left - origin.dx, rect.top - origin.dy);
      final opacity = visual.vis * math.min(1.0, m.age / 225);
      if (visual.vis < 1) {
        canvas.translate(center.dx, center.dy);
        canvas.scale(visual.vis);
        canvas.translate(-center.dx, -center.dy);
      }
      if (m.age < 900) {
        canvas.translate(0, center.dy);
        canvas.scale(Curves.elasticOut.transform(m.age / 900));
        canvas.translate(0, -center.dy);
      }
      if (opacity < 1) {
        canvas.saveLayer(
          (Offset.zero & rect.size).inflate(48),
          Paint()..color = Colors.white.withValues(alpha: opacity),
        );
      }
      entry.value.card.setCheckProgress?.call(
        Curves.easeInOut.transform(m.check),
      );
      entry.value.card.paint(
        canvas,
        rect.size,
        hover: m.hover,
        selection: m.selection,
        plusHover: m.plusHover,
        plusScale: m.plusScale,
        collapse: Curves.easeOut.transform(m.collapse),
        hovered: layer._hover == id,
        hoverScale:
            (1 + .03 * Curves.easeOut.transform(m.scale)) *
            (1 - .02 * Curves.easeOut.transform(m.press)),
      );
      if (opacity < 1) canvas.restore();
      canvas.restore();
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final regions = <CustomPainterSemantics>[];
    for (final entry in layer.widget.cards.entries) {
      final visual = layer.view._nodeVisuals[entry.key];
      if (visual == null || visual.vis < 1) continue;
      final items = entry.value.card.regions;
      for (var i = 0; i < items.length; i++) {
        regions.add(
          CustomPainterSemantics(
            key: ValueKey((entry.key, i)),
            rect: items[i].rect.shift(
              visual.rect.topLeft - layer.widget.origin,
            ),
            properties: items[i].properties,
          ),
        );
      }
    }
    return regions;
  };

  @override
  bool shouldRepaint(_CardsPainter oldDelegate) => true;
}
