import 'package:flutter/material.dart';

import 'pulse_greeting.dart';

/// The first-run route provides one timeline to the greeting and all tiles.
class PulseIntro extends InheritedWidget {
  const PulseIntro._({required this.animation, required super.child});

  final Animation<double> animation;

  static PageRoute<void> route(Widget home) => PageRouteBuilder<void>(
    settings: const RouteSettings(name: Navigator.defaultRouteName),
    transitionDuration: const Duration(milliseconds: 740),
    pageBuilder: (_, animation, _) =>
        PulseIntro._(animation: animation, child: home),
    transitionsBuilder: (_, animation, _, child) => AbsorbPointer(
      absorbing: !animation.isCompleted,
      child: FadeTransition(
        opacity: animation.drive(
          CurveTween(curve: const Interval(0, .45, curve: Curves.easeOut)),
        ),
        child: child,
      ),
    ),
  );

  @override
  bool updateShouldNotify(PulseIntro oldWidget) =>
      animation != oldWidget.animation;

  static Widget greeting(PulseGreetingText text) => Hero(
    tag: 'pulse.first-run.greeting',
    curve: const Interval(0, .78, curve: Curves.easeInOutCubic),
    createRectTween: (begin, end) => RectTween(begin: begin, end: end),
    flightShuttleBuilder: (_, progress, _, from, to) {
      final source = (from.widget as Hero).child as PulseGreetingText;
      final target = (to.widget as Hero).child as PulseGreetingText;
      return ExcludeSemantics(
        child: AnimatedBuilder(
          animation: progress,
          builder: (_, _) => PulseGreetingText(
            textKey: const ValueKey('pulse.intro.flight'),
            name: target.name,
            maxLines: progress.value < 1 ? source.maxLines : target.maxLines,
            style: TextStyle.lerp(
              source.style,
              target.style,
              progress.value,
            )!.copyWith(inherit: false, decoration: TextDecoration.none),
          ),
        ),
      );
    },
    child: text,
  );

  static Widget tile(
    BuildContext context, {
    required int row,
    required int column,
    required Widget child,
  }) {
    final intro = context.dependOnInheritedWidgetOfExactType<PulseIntro>();
    if (intro == null) return child;
    // Let the greeting clear the top row before revealing its titles.
    final start = row < 4
        ? .55 + column * .005
        : .34 + ((row - 4) * .014 + column * .01).clamp(0, .28);
    final reveal = intro.animation.drive(
      CurveTween(
        curve: Interval(start, start + .38, curve: Curves.easeOutCubic),
      ),
    );
    return FadeTransition(
      opacity: reveal,
      child: SlideTransition(
        position: reveal.drive(
          Tween(begin: const Offset(0, .07), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}
