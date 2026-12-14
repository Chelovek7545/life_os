import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Removes tooltip portals before their scrolling anchors can be clipped out of
/// semantics. The controller listener runs before the next layout; scroll
/// notifications alone arrive too late for that frame.
class ScrollTooltipGuard extends StatefulWidget {
  const ScrollTooltipGuard({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  State<ScrollTooltipGuard> createState() => _ScrollTooltipGuardState();
}

class _ScrollTooltipGuardState extends State<ScrollTooltipGuard> {
  final _visible = ValueNotifier(true);
  final _scrollingDepths = <int>{};
  Timer? _idle;
  bool _requestedVisibility = true;
  bool _visibilityScheduled = false;

  void _setVisible(bool visible) {
    _requestedVisibility = visible;
    // Filtering/resizing can correct the scroll offset during layout. Defer
    // that notification; user-driven scrolling outside layout stays immediate.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_visibilityScheduled) return;
      _visibilityScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _visibilityScheduled = false;
        if (mounted) _visible.value = _requestedVisibility;
      });
    } else {
      _visible.value = visible;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_moving);
  }

  @override
  void didUpdateWidget(covariant ScrollTooltipGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_moving);
      widget.controller.addListener(_moving);
      _scrollingDepths.clear();
      _restoreWhenIdle();
    }
  }

  void _moving() {
    _idle?.cancel();
    _setVisible(false);
    _restoreWhenIdle();
  }

  void _restoreWhenIdle() {
    _idle?.cancel();
    _idle = Timer(const Duration(milliseconds: 150), () {
      if (_scrollingDepths.isEmpty &&
          !widget.controller.positions.any(
            (position) => position.isScrollingNotifier.value,
          )) {
        _setVisible(true);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_moving);
    _idle?.cancel();
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification) {
            _scrollingDepths.add(notification.depth);
            _moving();
          }
          if (notification is ScrollEndNotification) {
            _scrollingDepths.remove(notification.depth);
            _restoreWhenIdle();
          }
          return false;
        },
        child: ValueListenableBuilder<bool>(
          valueListenable: _visible,
          child: widget.child,
          builder: (context, visible, child) =>
              TooltipVisibility(visible: visible, child: child!),
        ),
      );
}
