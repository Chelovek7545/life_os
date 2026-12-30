import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'graph_theme.dart';

const canvasToolInk = Color(0xFFE5BEB2);

class CanvasToolSurface extends StatelessWidget {
  const CanvasToolSurface({
    super.key,
    required this.child,
    this.circular = false,
  });
  final Widget child;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final theme = AppGraphThemes.of(context);
    final radius = BorderRadius.circular(100);
    final side = BorderSide(color: theme.border);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : radius,
        boxShadow: [
          BoxShadow(
            color: theme.shadow,
            blurRadius: 10,
            offset: circular ? const Offset(0, 3) : const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: theme.controlsBg,
        clipBehavior: Clip.antiAlias,
        shape: circular
            ? CircleBorder(side: side)
            : RoundedRectangleBorder(borderRadius: radius, side: side),
        child: child,
      ),
    );
  }
}

class CanvasBreadcrumb extends StatelessWidget {
  const CanvasBreadcrumb({
    super.key,
    required this.title,
    required this.onPressed,
    required this.compact,
  });
  final String title;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) => CanvasToolSurface(
    child: Semantics(
      container: true,
      child: Tooltip(
        message: onPressed == null ? title : context.l10n.switchCanvas,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.account_tree_outlined,
                  size: 18,
                  color: context.colors.onSurfaceVariant,
                ),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.graphSettings,
                    style: TextStyle(color: context.colors.onSurfaceVariant),
                  ),
                ],
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right,
                  size: 17,
                  color: context.colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
