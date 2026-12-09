import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'compression_overscroll.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior({
    this.fadeColor,
    this.fadeExtent = 24,
    this.fadeStart = true,
    this.fadeEnd = true,
    this.stretchOverscroll = true,
    this.showScrollbar = true,
  }) : assert(fadeExtent > 0 && fadeExtent < double.infinity);

  // A background color preserves BackdropFilter access to the outer backdrop.
  final Color? fadeColor;
  final double fadeExtent;
  final bool fadeStart;
  final bool fadeEnd;
  final bool stretchOverscroll;
  final bool showScrollbar;

  @override
  bool shouldNotify(covariant AppScrollBehavior oldDelegate) =>
      oldDelegate.fadeColor != fadeColor ||
      oldDelegate.fadeExtent != fadeExtent ||
      oldDelegate.fadeStart != fadeStart ||
      oldDelegate.fadeEnd != fadeEnd ||
      oldDelegate.stretchOverscroll != stretchOverscroll ||
      oldDelegate.showScrollbar != showScrollbar;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(parent: RangeMaintainingScrollPhysics()),
      );

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => showScrollbar ? super.buildScrollbar(context, child, details) : child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (details.controller is PageController) return child;
    final reduceMotion =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        (MediaQuery.maybeAccessibleNavigationOf(context) ?? false);
    final stretch = stretchOverscroll && !reduceMotion;
    Widget result = child;
    if (stretch) {
      result = CompressionOverscroll(
        direction: details.direction,
        child: StretchingOverscrollIndicator(
          axisDirection: details.direction,
          clipBehavior: Clip.hardEdge,
          notificationPredicate: (notification) =>
              notification.depth == 0 &&
              (notification is! OverscrollNotification ||
                  (notification.metrics.hasContentDimensions &&
                      notification.metrics.maxScrollExtent -
                              notification.metrics.minScrollExtent >
                          .5)),
          child: result,
        ),
      );
    }
    if (fadeStart || fadeEnd) {
      result = _ScrollFade(
        controller: details.controller,
        direction: details.direction,
        fadeColor: fadeColor,
        extent: fadeExtent,
        fadeStart: fadeStart,
        fadeEnd: fadeEnd,
        child: result,
      );
    }
    return ClipRect(child: result);
  }
}

class _ScrollFade extends StatefulWidget {
  const _ScrollFade({
    required this.controller,
    required this.direction,
    required this.fadeColor,
    required this.extent,
    required this.fadeStart,
    required this.fadeEnd,
    required this.child,
  });
  final ScrollController? controller;
  final AxisDirection direction;
  final Color? fadeColor;
  final double extent;
  final bool fadeStart;
  final bool fadeEnd;
  final Widget child;

  @override
  State<_ScrollFade> createState() => _ScrollFadeState();
}

class _ScrollFadeState extends State<_ScrollFade> {
  final _distances = ValueNotifier<Offset>(Offset.zero);

  @override
  void initState() {
    super.initState();
    _readInitialPosition();
  }

  @override
  void didUpdateWidget(covariant _ScrollFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.direction != widget.direction) {
      _distances.value = Offset.zero;
      _readInitialPosition();
    }
  }

  void _readInitialPosition() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final positions = widget.controller?.positions;
      // Shared controllers are resolved by each viewport's own notifications.
      if (positions != null && positions.length == 1) {
        _updateMetrics(positions.single);
      }
    });
  }

  void _updateMetrics(ScrollMetrics metrics) {
    if (!metrics.hasContentDimensions ||
        !metrics.hasPixels ||
        metrics.axisDirection != widget.direction) {
      return;
    }
    final scrollable = metrics.maxScrollExtent > metrics.minScrollExtent;
    double distance(double value) => value.isNaN ? 0 : math.max(0, value);
    _distances.value = scrollable
        ? Offset(distance(metrics.extentBefore), distance(metrics.extentAfter))
        : Offset.zero;
  }

  @override
  void dispose() {
    _distances.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget result = widget.child;
    if (widget.fadeStart || widget.fadeEnd) {
      result = _FadeRenderWidget(
        distances: _distances,
        direction: widget.direction,
        extent: widget.extent,
        fadeStart: widget.fadeStart,
        fadeEnd: widget.fadeEnd,
        fadeColor: widget.fadeColor,
        child: result,
      );
      if (widget.fadeColor != null) result = ClipRect(child: result);
    }
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) _updateMetrics(notification.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _updateMetrics(notification.metrics);
          return false;
        },
        child: result,
      ),
    );
  }
}

class _FadeRenderWidget extends SingleChildRenderObjectWidget {
  const _FadeRenderWidget({
    required this.distances,
    required this.direction,
    required this.extent,
    required this.fadeStart,
    required this.fadeEnd,
    required this.fadeColor,
    required super.child,
  });
  final ValueListenable<Offset> distances;
  final AxisDirection direction;
  final double extent;
  final bool fadeStart;
  final bool fadeEnd;
  final Color? fadeColor;

  @override
  _RenderScrollFade createRenderObject(BuildContext context) =>
      _RenderScrollFade(
        distances: distances,
        direction: direction,
        extent: extent,
        fadeStart: fadeStart,
        fadeEnd: fadeEnd,
        fadeColor: fadeColor,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScrollFade renderObject,
  ) {
    renderObject
      ..distances = distances
      ..direction = direction
      ..extent = extent
      ..fadeStart = fadeStart
      ..fadeEnd = fadeEnd
      ..fadeColor = fadeColor;
  }
}

class _RenderScrollFade extends RenderProxyBox {
  _RenderScrollFade({
    required this._distances,
    required this._direction,
    required this._extent,
    required this._fadeStart,
    required this._fadeEnd,
    required this._fadeColor,
  });

  ValueListenable<Offset> _distances;
  AxisDirection _direction;
  double _extent;
  bool _fadeStart;
  bool _fadeEnd;
  Color? _fadeColor;

  set distances(ValueListenable<Offset> value) {
    if (_distances == value) return;
    if (attached) _distances.removeListener(markNeedsPaint);
    _distances = value;
    if (attached) _distances.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  set direction(AxisDirection value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsPaint();
  }

  set extent(double value) {
    assert(value > 0 && value.isFinite);
    if (_extent == value) return;
    _extent = value;
    markNeedsPaint();
  }

  set fadeStart(bool value) {
    if (_fadeStart == value) return;
    _fadeStart = value;
    markNeedsPaint();
  }

  set fadeEnd(bool value) {
    if (_fadeEnd == value) return;
    _fadeEnd = value;
    markNeedsPaint();
  }

  set fadeColor(Color? value) {
    if (_fadeColor == value) return;
    final wasMask = _fadeColor == null;
    _fadeColor = value;
    if (wasMask != (value == null)) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _distances.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _distances.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _fadeColor == null;

  double _strength(double distance) => Curves.easeOutCubic.transform(
    (distance / _extent).clamp(0, 1).toDouble(),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    final distances = _distances.value;
    var leading = _fadeStart ? _strength(distances.dx) : 0.0;
    var trailing = _fadeEnd ? _strength(distances.dy) : 0.0;
    if (axisDirectionIsReversed(_direction)) {
      (leading, trailing) = (trailing, leading);
    }
    final vertical = axisDirectionToAxis(_direction) == Axis.vertical;
    final length = vertical ? size.height : size.width;
    if ((leading == 0 && trailing == 0) || length <= 0 || !length.isFinite) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final stop = (_extent / length).clamp(0, .5).toDouble();
    final color = _fadeColor;
    Color shade(double strength) => color == null
        ? Colors.white.withValues(alpha: 1 - strength)
        : color.withValues(alpha: color.a * strength);
    final gradient = LinearGradient(
      begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
      end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
      colors: [shade(leading), shade(0), shade(0), shade(trailing)],
      stops: [0, stop, 1 - stop, 1],
    );
    if (color != null) {
      layer = null;
      super.paint(context, offset);
      final bounds = offset & size;
      context.canvas.drawRect(
        bounds,
        Paint()..shader = gradient.createShader(bounds),
      );
      return;
    }
    final mask = layer is ShaderMaskLayer
        ? layer! as ShaderMaskLayer
        : ShaderMaskLayer();
    mask
      ..shader = gradient.createShader(Offset.zero & size)
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    layer = mask;
    context.pushLayer(mask, super.paint, offset);
  }
}
