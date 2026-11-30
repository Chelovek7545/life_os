import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_components/graph_components.dart';

class GraphTaskProgress extends StatelessWidget {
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
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 5,
              borderRadius: BorderRadius.circular(8),
              color: color,
              backgroundColor: palette.surfaceContainerHigh,
              semanticsLabel: context.l10n.graphTaskProgress(
                progress.completed,
                progress.total,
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
