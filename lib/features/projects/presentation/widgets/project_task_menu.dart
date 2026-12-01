import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';

/// A shared task creation menu for mouse and touch gestures in Projects.
class ProjectTaskMenu extends StatelessWidget {
  const ProjectTaskMenu({
    super.key,
    required this.label,
    required this.onCreate,
    required this.child,
  });

  final String label;
  final VoidCallback? onCreate;
  final Widget child;

  Future<void> _open(BuildContext context, Offset position) async {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final point = overlay.globalToLocal(position);
    final create = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(point.dx, point.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      color: AppColors.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.inputBorderGlass),
      ),
      items: [
        PopupMenuItem(
          value: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.add_task_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 12),
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ],
    );
    if (context.mounted && create == true) onCreate?.call();
  }

  @override
  Widget build(BuildContext context) => onCreate == null
      ? child
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onSecondaryTapDown: (details) =>
              _open(context, details.globalPosition),
          onLongPressStart: (details) => _open(context, details.globalPosition),
          child: child,
        );
}
