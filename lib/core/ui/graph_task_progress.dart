import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_components/graph_components.dart';

class GraphTaskProgress extends StatelessWidget implements GraphCardPaintValue {
  @override
  Future<void> Function()? get graphPaintTap => null;
  @override
  String get graphPaintText => showPercentage
      ? '${((progress.total == 0 ? 0 : progress.completed / progress.total) * 100).round()}%'
      : '${progress.completed}/${progress.total}';
  @override
  double get graphPaintProgress =>
      (progress.total == 0 ? 0.0 : progress.completed / progress.total).clamp(
        0,
        1,
      );
  @override
  IconData? get graphPaintIcon => null;
  @override
  Color get graphPaintColor => color;
  const GraphTaskProgress({
    super.key,
    required this.progress,
    required this.color,
    this.showPercentage = false,
  });

  final ({int total, int completed}) progress;
  final Color color;
  final bool showPercentage;

  @override
  Widget build(BuildContext context) {
    final palette = GraphComponentPalette.of(context);
    final fraction = progress.total == 0
        ? 0.0
        : progress.completed / progress.total;
    final label = showPercentage
        ? '${(fraction * 100).round()}%'
        : '${progress.completed}/${progress.total}';

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: 6,
        children: [
          Expanded(
            child: Semantics(
              label: context.l10n.graphTaskProgress(
                progress.completed,
                progress.total,
              ),
              value: '${(fraction * 100).round()}%',
              child: SizedBox(
                height: 5,
                child: CustomPaint(
                  painter: _ProgressPainter(
                    fraction.clamp(0, 1),
                    color,
                    palette.surfaceContainerHigh,
                    Directionality.of(context),
                  ),
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(color: palette.onSurfaceVariant, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  const _ProgressPainter(this.fraction, this.color, this.track, this.direction);
  final double fraction;
  final Color color;
  final Color track;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, radius),
      Paint()..color = track,
    );
    if (fraction <= 0) return;
    final width = size.width * fraction;
    final bar = Rect.fromLTWH(
      direction == TextDirection.rtl ? size.width - width : 0,
      0,
      width,
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, radius),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      fraction != old.fraction ||
      color != old.color ||
      track != old.track ||
      direction != old.direction;
}
