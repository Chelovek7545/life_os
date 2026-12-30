import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_logic.dart'
    show CanvasDisplayOptions;

import 'canvas_options_menu.dart';

class CanvasDisplayMenu extends StatelessWidget {
  const CanvasDisplayMenu({
    super.key,
    required this.controller,
    required this.value,
    required this.onChanged,
    required this.onOpen,
    required this.canResetSizes,
    required this.resetSizes,
    this.saveInCanvas = false,
    this.onSaveInCanvasChanged,
  });

  final MenuController controller;
  final CanvasDisplayOptions value;
  final ValueChanged<CanvasDisplayOptions> onChanged;
  final VoidCallback onOpen;
  final bool canResetSizes;
  final Future<void> Function() resetSizes;
  final bool saveInCanvas;
  final ValueChanged<bool>? onSaveInCanvasChanged;

  @override
  Widget build(BuildContext context) => CanvasOptionsMenu(
    id: 'canvas-display',
    title: context.l10n.displaySettings,
    icon: Icons.settings_outlined,
    iconWidget: const SettingsIcon(),
    controller: controller,
    onOpen: onOpen,
    onReset: () => onChanged(CanvasDisplayOptions()),
    contentBuilder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onSaveInCanvasChanged != null) ...[
          _group([
            _toggle(
              'save-in-canvas',
              Icons.save_outlined,
              context.l10n.saveCanvasDisplaySettings,
              saveInCanvas,
              onSaveInCanvasChanged!,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                context.l10n.saveCanvasDisplaySettingsHelp,
                style: context.typography.bodySm.copyWith(fontSize: 12),
              ),
            ),
          ]),
          const SizedBox(height: 12),
        ],
        _group([
          _slider(
            context,
            id: 'canvas-node-scale',
            icon: Icons.aspect_ratio_rounded,
            title: context.l10n.nodeSizePercent(
              (value.nodeScale * 100).round(),
            ),
            amount: value.nodeScale,
            min: .8,
            max: 1.4,
            divisions: 6,
            onChanged: (v) => onChanged(value.copyWith(nodeScale: v)),
          ),
          Divider(
            height: 1,
            indent: 12,
            endIndent: 12,
            color: context.colors.borderGlass,
          ),
          _slider(
            context,
            id: 'canvas-focus-zoom',
            icon: Icons.center_focus_strong_outlined,
            title: context.l10n.canvasFocusZoomPercent(
              (value.focusZoom * 100).round(),
            ),
            help: context.l10n.canvasFocusZoomHelp,
            amount: value.focusZoom,
            min: .5,
            max: 1.5,
            divisions: 20,
            onChanged: (v) => onChanged(value.copyWith(focusZoom: v)),
          ),
        ]),
        const SizedBox(height: 12),
        _group([
          _toggle(
            'grid',
            Icons.grid_4x4_rounded,
            context.l10n.grid,
            value.grid,
            (v) => onChanged(value.copyWith(grid: v)),
          ),
          _toggle(
            'straight',
            Icons.timeline_rounded,
            context.l10n.straightConnections,
            value.straight,
            (v) => onChanged(value.copyWith(straight: v)),
          ),
          _toggle(
            'animations',
            Icons.animation_rounded,
            context.l10n.animations,
            value.animations,
            (v) => onChanged(value.copyWith(animations: v)),
          ),
        ]),
        const SizedBox(height: 12),
        _group([
          _toggle(
            'experimental-engine',
            Icons.layers_outlined,
            context.l10n.canvasExperimentalEngine,
            value.experimentalEngine,
            (v) => onChanged(value.copyWith(experimentalEngine: v)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text(
              context.l10n.canvasExperimentalEngineHelp,
              style: context.typography.bodySm.copyWith(fontSize: 12),
            ),
          ),
          if (!value.experimentalEngine) ...[
            _toggle(
              'passive-cards',
              Icons.speed_rounded,
              context.l10n.canvasPassiveCards,
              value.passiveCards,
              (v) => onChanged(value.copyWith(passiveCards: v)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                context.l10n.canvasPassiveCardsHelp,
                style: context.typography.bodySm.copyWith(fontSize: 12),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        _group([
          _toggle(
            'labels',
            Icons.title_rounded,
            context.l10n.cardLabels,
            value.labels,
            (v) => onChanged(value.copyWith(labels: v)),
          ),
          _toggle(
            'details',
            Icons.notes_rounded,
            context.l10n.cardDetails,
            value.details,
            (v) => onChanged(value.copyWith(details: v)),
          ),
          _toggle(
            'projects',
            Icons.folder_outlined,
            context.l10n.projectTaskProgress,
            value.projectProgress,
            (v) => onChanged(value.copyWith(projectProgress: v)),
          ),
          _toggle(
            'goals',
            Icons.flag_outlined,
            context.l10n.goalTaskProgress,
            value.goalProgress,
            (v) => onChanged(value.copyWith(goalProgress: v)),
          ),
          _toggle(
            'centering',
            Icons.filter_center_focus_rounded,
            context.l10n.centerTaskWhenEditing,
            value.centerEditedTask,
            (v) => onChanged(value.copyWith(centerEditedTask: v)),
          ),
        ]),
        if (canResetSizes) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: resetSizes,
            icon: const Icon(Icons.aspect_ratio_rounded, size: 18),
            label: Text(context.l10n.resetSavedSizes),
          ),
        ],
      ],
    ),
  );

  Widget _group(List<Widget> children) => Builder(
    builder: (context) => Material(
      color: context.colors.surfaceGlass,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.colors.borderGlass),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _slider(
    BuildContext context, {
    required String id,
    required IconData icon,
    required String title,
    required double amount,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    String? help,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: context.typography.bodySm.copyWith(
                  color: context.colors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(left: 28, top: 4),
            child: Text(
              help,
              style: context.typography.bodySm.copyWith(fontSize: 12),
            ),
          ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            activeTrackColor: context.colors.primary,
            inactiveTrackColor: context.colors.borderGlass,
            thumbColor: context.colors.primary,
            overlayColor: context.colors.primary.withValues(alpha: .1),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          ),
          child: Slider(
            key: ValueKey(id),
            value: amount,
            min: min,
            max: max,
            divisions: divisions,
            label: '${(amount * 100).round()}%',
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );

  Widget _toggle(
    String id,
    IconData icon,
    String title,
    bool enabled,
    ValueChanged<bool> onChanged,
  ) => Builder(
    builder: (context) => SwitchListTile(
      key: ValueKey('canvas-display-$id'),
      secondary: Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
      title: Text(
        title,
        style: context.typography.bodySm.copyWith(
          color: context.colors.onSurface,
          fontSize: 13,
        ),
      ),
      value: enabled,
      onChanged: onChanged,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      visualDensity: VisualDensity.compact,
      activeThumbColor: context.colors.primary,
      activeTrackColor: context.colors.primary.withValues(alpha: .3),
      inactiveTrackColor: context.colors.inputGlass,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
