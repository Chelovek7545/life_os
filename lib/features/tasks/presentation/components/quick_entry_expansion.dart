import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// A single surface that grows from the live FAB bounds into its content.
/// The content keeps its final layout and is revealed by the expanding clip.
class QuickEntryExpansion extends StatelessWidget {
  static const maxWidth = 660.0;

  const QuickEntryExpansion({
    super.key,
    required this.animation,
    required this.sourceBounds,
    required this.label,
    required this.child,
  });

  final Animation<double> animation;
  final Rect Function() sourceBounds;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, content) {
        final value = Curves.easeInOutCubic.transform(animation.value);
        final geometry = _ExpansionGeometry(
          source: sourceBounds(),
          progress: value,
          insets: EdgeInsets.fromLTRB(
            padding.left + 16,
            padding.top + 16,
            padding.right + 16,
            math.max(padding.bottom, keyboard.bottom) + 16,
          ),
        );
        final contentOpacity = const Interval(.2, .8).transform(value);
        final iconOpacity = 1 - const Interval(0, .35).transform(value);
        final body = IgnorePointer(
          ignoring: animation.status != AnimationStatus.completed,
          child: Opacity(
            opacity: contentOpacity,
            child: Material(type: MaterialType.transparency, child: content),
          ),
        );
        return CustomPaint(
          painter: _ExpansionPainter(context.colors, geometry),
          child: ClipPath(
            key: const ValueKey('pulse.quick-task.panel'),
            clipper: _ExpansionClipper(geometry),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomSingleChildLayout(
                  delegate: _ExpansionLayout(geometry),
                  child: reduceMotion
                      ? body
                      : AnimatedSize(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeInOutCubic,
                          alignment: Alignment.topLeft,
                          clipBehavior: Clip.none,
                          child: body,
                        ),
                ),
                Positioned.fromRect(
                  rect: geometry.source,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: iconOpacity,
                        child: OverflowBox(
                          minWidth: math.max(56, geometry.source.width),
                          maxWidth: math.max(56, geometry.source.width),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.edit_note_rounded,
                                  size: 24,
                                  color: context.colors.isDark
                                      ? Colors.black
                                      : context.colors.onAccentFill,
                                ),
                                if (geometry.source.width > 70) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.clip,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: context.colors.isDark
                                                ? Colors.black
                                                : context.colors.onAccentFill,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ExpansionGeometry extends ChangeNotifier {
  _ExpansionGeometry({
    required this.source,
    required this.progress,
    required this.insets,
  });

  final Rect source;
  final double progress;
  final EdgeInsets insets;
  Rect _target = Rect.zero;
  Rect get target => _target;
  set target(Rect value) {
    if (_target == value) return;
    _target = value;
    // AnimatedSize keeps relaying out after the route animation settles.
    // Refresh the cached clip and surface paint without rebuilding the form.
    notifyListeners();
  }

  Rect get rect => Rect.lerp(source, target, progress)!;
  RRect get shape => RRect.fromRectAndRadius(
    rect,
    Radius.circular(lerpDouble(source.height / 2, 24, progress)!),
  );
}

class _ExpansionLayout extends SingleChildLayoutDelegate {
  _ExpansionLayout(this.geometry);
  final _ExpansionGeometry geometry;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = math.min(
      QuickEntryExpansion.maxWidth,
      math.max(0.0, constraints.maxWidth - geometry.insets.horizontal),
    );
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, constraints.maxHeight - geometry.insets.vertical),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    geometry.target = Rect.fromLTWH(
      size.width - geometry.insets.right - childSize.width,
      size.height - geometry.insets.bottom - childSize.height,
      childSize.width,
      childSize.height,
    );
    return geometry.rect.topLeft;
  }

  @override
  bool shouldRelayout(_ExpansionLayout oldDelegate) =>
      oldDelegate.geometry != geometry;
}

class _ExpansionClipper extends CustomClipper<Path> {
  _ExpansionClipper(this.geometry) : super(reclip: geometry);
  final _ExpansionGeometry geometry;

  @override
  Path getClip(Size size) => Path()..addRRect(geometry.shape);
  @override
  bool shouldReclip(_ExpansionClipper oldClipper) =>
      oldClipper.geometry != geometry;
}

class _ExpansionPainter extends CustomPainter {
  final AppPalette colors;

  _ExpansionPainter(this.colors, this.geometry) : super(repaint: geometry);
  final _ExpansionGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = geometry.shape;
    canvas.drawShadow(
      Path()..addRRect(shape),
      Colors.black.withValues(alpha: .5),
      10,
      true,
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            for (final color
                in colors.isDark
                    ? const [
                        Color(0xFF242123),
                        Color(0xFF171619),
                        Color(0xFF211B1B),
                      ]
                    : [
                        colors.surface,
                        colors.surfaceContainerLow,
                        colors.surface,
                      ])
              Color.lerp(colors.accentFill, color, geometry.progress)!,
          ],
        ).createShader(geometry.rect),
    );
    canvas.drawRRect(
      shape.deflate(.5),
      Paint()
        ..color = Color.lerp(
          colors.accentFill,
          colors.neutralInk.withValues(alpha: .15),
          geometry.progress,
        )!
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool hitTest(Offset position) => geometry.shape.contains(position);
  @override
  bool shouldRepaint(_ExpansionPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.geometry != geometry;
}
