import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';

class PopUpMenuAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  const PopUpMenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });
}

class GlassPopUpMenuButton extends StatelessWidget {
  const GlassPopUpMenuButton({
    super.key,
    required this.overflowActions,
    this.tooltip,
  });

  final List<PopUpMenuAction> overflowActions;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => PopupMenuTheme(
    data: AppMenuStyles.popup,
    child: PopupMenuButton<PopUpMenuAction>(
      tooltip: tooltip,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => action.onTap(),
      itemBuilder: (_) => [
        for (final action in overflowActions)
          PopupMenuItem(
            value: action,
            enabled: action.enabled,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Icon(
                  action.icon,
                  size: 18,
                  color: AppColors.primary.withValues(
                    alpha: action.enabled ? 1 : .38,
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(child: Text(action.label)),
              ],
            ),
          ),
      ],
    ),
  );
}
