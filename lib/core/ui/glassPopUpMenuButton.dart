import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';

class PopUpMenuAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool selected;
  final Key? key;

  const PopUpMenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.selected = false,
    this.key,
  });
}

class GlassPopUpMenuButton extends StatelessWidget {
  const GlassPopUpMenuButton({
    super.key,
    required this.overflowActions,
    this.tooltip,
    this.child,
    this.buttonKey,
    this.enabled = true,
    this.position = PopupMenuPosition.over,
    this.offset = Offset.zero,
    this.constraints,
  });

  final List<PopUpMenuAction> overflowActions;
  final String? tooltip;
  final Widget? child;
  final GlobalKey<PopupMenuButtonState<PopUpMenuAction>>? buttonKey;
  final bool enabled;
  final PopupMenuPosition position;
  final Offset offset;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) => PopupMenuTheme(
    data: AppMenuStyles.popupFor(context.colors),
    child: PopupMenuButton<PopUpMenuAction>(
      key: buttonKey,
      tooltip: tooltip,
      enabled: enabled,
      position: position,
      offset: offset,
      constraints: constraints,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      padding: EdgeInsets.zero,
      icon: child == null ? const Icon(Icons.more_vert) : null,
      borderRadius: BorderRadius.circular(12),
      onSelected: (action) => action.onTap(),
      itemBuilder: (_) => [
        for (final action in overflowActions)
          PopupMenuItem(
            key: action.key,
            value: action,
            enabled: action.enabled,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Semantics(
              selected: action.selected ? true : null,
              child: Row(
                children: [
                  Icon(
                    action.icon,
                    size: 18,
                    color: context.colors.primary.withValues(
                      alpha: action.enabled ? 1 : .38,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(action.label)),
                  if (action.selected) ...[
                    const SizedBox(width: 12),
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: context.colors.primary,
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
      child: child,
    ),
  );
}
