import 'package:flutter/material.dart';

class CompressionOverscroll extends StatefulWidget {
  const CompressionOverscroll({
    super.key,
    required this.child,
    required this.direction,
    this.maxCompression = .06,
    this.maxStretch = .08,
    this.dragRange = 160,
    this.returnDuration = const Duration(milliseconds: 320),
  }) : assert(maxCompression >= 0 && maxCompression < 1),
       assert(maxStretch >= 0 && maxStretch < double.infinity),
       assert(dragRange > 0 && dragRange < double.infinity);

  final Widget child;
  final AxisDirection direction;
  final double maxCompression;
  final double maxStretch;
  final double dragRange;
  final Duration returnDuration;

  @override
  State<CompressionOverscroll> createState() => _CompressionOverscrollState();
}

class _CompressionOverscrollState extends State<CompressionOverscroll>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );

  bool _isShort(ScrollMetrics metrics) =>
      metrics.hasContentDimensions &&
      metrics.maxScrollExtent - metrics.minScrollExtent <= .5;

  void _release() {
    if (!mounted || _controller.value == 0 || _controller.isAnimating) return;
    _controller.animateTo(
      0,
      duration: widget.returnDuration,
      curve: Curves.easeOutCubic,
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (!mounted ||
        notification.depth != 0 ||
        notification.metrics.axisDirection != widget.direction) {
      return false;
    }
    if (!_isShort(notification.metrics)) {
      _release();
      return false;
    }
    if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      _controller.stop();
      _controller.value =
          (_controller.value + notification.overscroll / widget.dragRange)
              .clamp(-1, 1)
              .toDouble();
    } else if (notification is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant CompressionOverscroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.direction != widget.direction) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  Alignment get _anchor => switch (widget.direction) {
    AxisDirection.down => Alignment.topCenter,
    AxisDirection.up => Alignment.bottomCenter,
    AxisDirection.right => Alignment.centerLeft,
    AxisDirection.left => Alignment.centerRight,
  };

  @override
  Widget build(BuildContext context) => Listener(
    onPointerUp: (_) => _release(),
    onPointerCancel: (_) => _release(),
    child: NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            notification.metrics.axisDirection == widget.direction &&
            !_isShort(notification.metrics)) {
          _release();
        }
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: AnimatedBuilder(
          animation: _controller,
          child: widget.child,
          builder: (_, child) {
            final value = _controller.value;
            final strength = Curves.easeOutCubic.transform(value.abs());
            final scale = value >= 0
                ? 1 - widget.maxCompression * strength
                : 1 + widget.maxStretch * strength;
            final vertical =
                axisDirectionToAxis(widget.direction) == Axis.vertical;
            return Transform.scale(
              alignment: _anchor,
              scaleX: vertical ? 1 : scale,
              scaleY: vertical ? scale : 1,
              child: child,
            );
          },
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
