part of '../graph_canvas.dart';

/// Coordinates belong to the scene. Children only lay out their local content.
class _SceneSlot extends ParentDataWidget<_SceneData> {
  const _SceneSlot({
    super.key,
    required super.child,
    this.position = Offset.zero,
    this.extent,
    this.visibility = 1,
    this.dragPosition,
    this.painter,
  });

  final Offset position;
  final Size? extent;
  final double visibility;
  final Offset Function()? dragPosition;
  final CustomPainter? painter;

  @override
  Type get debugTypicalAncestorWidgetClass => _GraphScene;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _SceneData;
    final scene = renderObject.parent! as _RenderGraphScene;
    if (data.painter != painter) {
      data.painter = painter;
      scene.markNeedsPaint();
    }
    if (data.dragPosition != dragPosition) {
      data.dragPosition = dragPosition;
      if (dragPosition == null) {
        scene._dragging.remove(data);
      } else {
        scene._dragging.add(data);
      }
    }
    if (data.extent != extent) {
      data.extent = extent;
      scene.markNeedsLayout();
    }
    if (data.offset != position || data.visibility != visibility) {
      data.offset = position;
      data.visibility = visibility;
      scene.markNeedsPaint();
      scene.markNeedsSemanticsUpdate();
    }
  }
}

class _SceneData extends ContainerBoxParentData<RenderBox> {
  CustomPainter? painter;
  Size? extent;
  double visibility = 1;
  Offset Function()? dragPosition;
}

class _GraphScene extends MultiChildRenderObjectWidget {
  const _GraphScene({required this.painter, required super.children});
  final _ScenePainter painter;

  @override
  _RenderGraphScene createRenderObject(BuildContext context) =>
      _RenderGraphScene(painter);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGraphScene renderObject,
  ) {
    renderObject.painter = painter;
  }
}

/// One coordinate system for painting, hit tests, accessibility and overlays.
/// The enclosing SizedBox supplies the finite size of the buffered world.
class _RenderGraphScene extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _SceneData> {
  _RenderGraphScene(this._painter);
  _ScenePainter _painter;
  final _dragging = <_SceneData>{};

  @override
  void dropChild(RenderObject child) {
    _dragging.remove(child.parentData);
    super.dropChild(child);
  }

  set painter(_ScenePainter value) {
    if (attached) _painter.removeListener(_repaint);
    final repaint = value.shouldRepaint(_painter);
    _painter = value;
    if (attached) _painter.addListener(_repaint);
    if (repaint) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _painter.addListener(_repaint);
  }

  @override
  void detach() {
    _painter.removeListener(_repaint);
    super.detach();
  }

  void _repaint() {
    if (_painter.refreshDrag()) {
      for (final data in _dragging) {
        data.offset = data.dragPosition!();
      }
      markNeedsSemanticsUpdate();
    }
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SceneData) child.parentData = _SceneData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _SceneData;
      // Frame labels choose their own width. Cards have a fixed footprint.
      child.layout(
        BoxConstraints.tightFor(
          width: data.extent?.width,
          height: data.extent?.height,
        ),
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final data = child.parentData! as _SceneData;
      if (data.visibility < 1 ||
          !(data.offset & child.size).contains(position)) {
        continue;
      }
      final candidate = child;
      if (result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, point) => candidate.hitTest(result, position: point),
      )) {
        return true;
      }
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if ((child.parentData! as _SceneData).visibility > 0) visitor(child);
    }
  }

  Matrix4 _foldTransform(RenderBox child, double scale) {
    final center = child.size.center(Offset.zero) * (1 - scale);
    return Matrix4.translationValues(center.dx, center.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    final visibility = (child.parentData! as _SceneData).visibility;
    if (visibility < 1) transform.multiply(_foldTransform(child, visibility));
  }

  // Only folding cards need an opacity layer. Ordinary cards paint directly.
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    _painter.paint(canvas, size);
    canvas.restore();
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _SceneData;
      final at = offset + data.offset;
      if (data.visibility == 1) {
        if (data.painter case final painter?) {
          final canvas = context.canvas;
          canvas.save();
          canvas.translate(at.dx, at.dy);
          painter.paint(canvas, child.size);
          canvas.restore();
        }
        context.paintChild(child, at);
      } else if (data.visibility > 0) {
        final card = child;
        context.pushOpacity(at, (255 * data.visibility).round(), (ctx, pos) {
          ctx.pushTransform(
            true,
            pos,
            _foldTransform(card, data.visibility),
            (ctx, pos) => ctx.paintChild(card, pos),
          );
        });
      }
    }
  }
}

/// Background passes share a canvas and the same world origin. Drag updates
/// invalidate the edge list without replacing the mounted children.
class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.grid,
    required this.frames,
    required this.motion,
    required this.buildEdges,
  }) : _revision = motion.value,
       _edges = buildEdges(),
       super(repaint: Listenable.merge([motion, grid]));

  final _GridPainter? grid;
  final List<GraphFrame> frames;
  final ValueListenable<int> motion;
  final _EdgesPainter Function() buildEdges;
  int _revision;
  _EdgesPainter _edges;
  bool _edgesDirty = false;

  bool refreshDrag() {
    if (_revision == motion.value) return false;
    _revision = motion.value;
    _edgesDirty = true;
    return true;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Multiple pointer updates may arrive between two frames.
    if (_edgesDirty) {
      _edges = buildEdges();
      _edgesDirty = false;
    }
    grid?.paint(canvas, size);
    if (frames.isNotEmpty) {
      final accent = _edges.theme.accentFor(0);
      final fill = Paint()..color = accent.withValues(alpha: .06);
      final outline = Paint()
        ..color = accent.withValues(alpha: .48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final frame in frames) {
        final rect = RRect.fromRectAndRadius(
          frame.bounds.shift(-_edges.origin),
          const Radius.circular(16),
        );
        canvas.drawRRect(rect, fill);
        canvas.drawRRect(rect.deflate(.75), outline);
      }
    }
    _edges.paint(canvas, size);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      _edges.shouldRepaint(old._edges) ||
      !listEquals(frames, old.frames) ||
      (grid == null) != (old.grid == null) ||
      (grid != null && grid!.shouldRepaint(old.grid!));
}

/// Default node and note chrome. The header stripe is part of the same paint
/// pass as the body; text, editors and scrollable previews remain accessible.
class _CanvasPaper extends StatelessWidget {
  const _CanvasPaper({
    required this.theme,
    required this.size,
    required this.surface,
    required this.accent,
    required this.selected,
    required this.child,
    this.note = false,
  });

  final GraphViewTheme theme;
  final Size size;
  final Color surface;
  final Color accent;
  final bool selected;
  final bool note;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Decoration?>(
    duration: const Duration(milliseconds: 200),
    tween: DecorationTween(
      end: BoxDecoration(
        color: surface,
        border: Border.all(
          color: selected ? accent : theme.border,
          width: selected ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: selected ? accent.withValues(alpha: .30) : theme.shadow,
            blurRadius: selected ? 22 : (note ? 12 : 10),
            spreadRadius: selected ? 1 : 0,
            offset: Offset(0, note ? 5 : 4),
          ),
        ],
      ),
    ),
    builder: (_, decoration, child) {
      final style = decoration! as BoxDecoration;
      return SizedBox.fromSize(
        size: size,
        child: CustomPaint(
          painter: _PaperPainter(style, accent, note),
          child: Padding(padding: style.border!.dimensions, child: child),
        ),
      );
    },
    child: child,
  );
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.style, this.accent, this.note);
  final BoxDecoration style;
  final Color accent;
  final bool note;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(note ? 12 : 13),
    );
    final shadow = style.boxShadow!.single;
    canvas.drawRRect(
      shape.shift(shadow.offset).inflate(shadow.spreadRadius),
      shadow.toPaint(),
    );
    canvas.drawRRect(shape, Paint()..color = style.color!);
    final border = style.border!.top;
    canvas.drawRRect(
      shape.deflate(border.width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = border.width
        ..color = border.color,
    );
    final inside = bounds.deflate(border.width);
    final stripe = Rect.fromLTWH(
      inside.left,
      inside.top,
      note ? inside.width : 5,
      note ? 8 : inside.height,
    );
    final radii = note
        ? const BorderRadius.vertical(top: Radius.circular(11))
        : const BorderRadius.horizontal(left: Radius.circular(12));
    canvas.drawRRect(
      radii.toRRect(stripe),
      Paint()..color = note ? accent.withValues(alpha: .8) : accent,
    );
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      style != old.style || accent != old.accent || note != old.note;
}

class _SceneOutline extends CustomPainter {
  const _SceneOutline(this.color, {this.selection = false});
  final Color color;
  final bool selection;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (selection) {
      canvas.drawRect(rect, Paint()..color = color.withValues(alpha: .12));
    }
    final width = selection ? 1.0 : 2.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(selection ? 0 : 15),
      ).deflate(width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SceneOutline old) =>
      color != old.color || selection != old.selection;
}
