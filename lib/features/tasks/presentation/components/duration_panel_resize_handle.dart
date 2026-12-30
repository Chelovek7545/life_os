import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';

class DurationPanelResizeHandle extends StatelessWidget {
  const DurationPanelResizeHandle({super.key, required this.onResize});
  final ValueChanged<double> onResize;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeUpDown,
    child: GestureDetector(
      key: const ValueKey('duration.panel-resize'),
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (details) => onResize(details.delta.dy),
      child: SizedBox(
        height: 12,
        width: double.infinity,
        child: Center(
          child: Container(
            width: 40,
            height: 3,
            decoration: BoxDecoration(
              color: context.colors.onSurfaceVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}
