import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';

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
              color: AppColors.onSurfaceVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}
