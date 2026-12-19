part of '../graph_canvas.dart';

/// Touch navigation survives an arena already won by a card's single-finger
/// drag. Cancel recognizers through their routes, retaining the binding's hit
/// paths so subsequent physical events still reach this listener.
class _CanvasTouchNavigation extends StatefulWidget {
  const _CanvasTouchNavigation({required this.view, required this.child});
  final _GraphViewState view;
  final Widget child;

  @override
  State<_CanvasTouchNavigation> createState() => _CanvasTouchNavigationState();
}

class _CanvasTouchNavigationState extends State<_CanvasTouchNavigation> {
  final _touches = <int, PointerEvent>{};
  bool _usingCamera = false;
  bool _cancelPending = false;
  Offset _anchor = Offset.zero;
  double _span = 1, _scale = 1;
  _GraphViewState get view => widget.view;

  (Offset, double)? _geometry() {
    final box = view._viewerBox;
    if (_touches.length < 2 || box == null) return null;
    final points = _touches.values
        .take(2)
        .map((event) => box.globalToLocal(event.position))
        .toList();
    return ((points[0] + points[1]) / 2, (points[0] - points[1]).distance);
  }

  void _rebase() {
    final geometry = _geometry();
    if (geometry == null) return;
    _anchor = view._ctrl.toScene(geometry.$1);
    _span = math.max(1, geometry.$2);
    _scale = view._ctrl.value.getMaxScaleOnAxis();
  }

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    _touches[event.pointer] = event;
    if (_touches.length < 2 && !_usingCamera) return;
    _usingCamera = true;
    view._touchCameraActive = true;
    _cancelPending = true;
    view._flyCtrl.stop();
    view._ctrl.clearPinchAnchor();
    _rebase();
  }

  void _cancelRecognizers(PointerEvent event) {
    if (!_cancelPending) return;
    _cancelPending = false;
    // Let the second down finish entering and closing its gesture arenas.
    // Cancel before its next move/up is routed to any recognizer.
    // A real cancel sent through handlePointerEvent would discard the hit
    // paths. Route only to recognizers, cancelling drags, taps and connections
    // in both card engines and nested previews, without losing future moves.
    for (final touch in _touches.values.toList()) {
      GestureBinding.instance.pointerRouter.route(
        PointerCancelEvent(
          pointer: touch.pointer,
          kind: PointerDeviceKind.touch,
          position: touch.position,
          timeStamp: event.timeStamp,
          viewId: event.viewId,
        ),
      );
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event;
    if (!_usingCamera) return;
    _cancelRecognizers(event);
    final geometry = _geometry();
    final box = view._viewerBox;
    if (geometry == null || box == null) return;
    final scale = (_scale * geometry.$2 / _span).clamp(
      view._minScale,
      view.widget.maxScale,
    );
    var translation = geometry.$1 - _anchor * scale;
    if (!view.widget.unbounded) {
      final world = view.widget.layout.worldSize;
      translation = Offset(
        translation.dx.clamp(
          math.min(0, box.size.width - world.width * scale),
          0,
        ),
        translation.dy.clamp(
          math.min(0, box.size.height - world.height * scale),
          0,
        ),
      );
    }
    view._ctrl.value = Matrix4.identity()
      ..translateByDouble(translation.dx, translation.dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  void _up(PointerEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _cancelRecognizers(event);
    if (_touches.remove(event.pointer) == null) return;
    if (_touches.isEmpty) {
      _usingCamera = false;
      view._touchCameraActive = false;
    } else if (_usingCamera) {
      // Rebase when a third contact is added or removed. With one contact left,
      // keep the camera gesture latched until the final contact is released.
      _rebase();
    }
  }

  @override
  void dispose() {
    view._touchCameraActive = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: widget.child,
  );
}
