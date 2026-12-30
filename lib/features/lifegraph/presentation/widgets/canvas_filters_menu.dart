import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show CanvasFilterGroup, CanvasFilters;

import 'canvas_options_menu.dart';
import 'canvas_visuals.dart';

class CanvasFiltersMenu extends StatelessWidget {
  const CanvasFiltersMenu({
    super.key,
    required this.controller,
    required this.value,
    required this.availableKinds,
    required this.availableProjects,
    required this.availableTags,
    required this.onChanged,
    required this.onOpen,
    this.groups = const [],
    this.onGroupVisibilityChanged,
    this.onRenameGroup,
    this.onRemoveGroup,
    this.onResetGroups,
  });

  final MenuController controller;
  final CanvasFilters value;
  final Set<String> availableKinds, availableTags;
  final Map<String, String> availableProjects;
  final ValueChanged<CanvasFilters> onChanged;
  final VoidCallback onOpen;
  final List<CanvasFilterGroup> groups;
  final void Function(String id, bool visible)? onGroupVisibilityChanged;
  final ValueChanged<CanvasFilterGroup>? onRenameGroup, onRemoveGroup;
  final VoidCallback? onResetGroups;

  @override
  Widget build(BuildContext context) => CanvasOptionsMenu(
    id: 'canvas-filters',
    title: context.l10n.canvasFilters,
    icon: Icons.filter_alt_outlined,
    controller: controller,
    active: value.active || groups.any((group) => !group.visible),
    onOpen: onOpen,
    onReset: () {
      onChanged(const CanvasFilters());
      onResetGroups?.call();
    },
    contentBuilder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (groups.isNotEmpty) _filterGroups(context),
        _group(
          context,
          id: 'kinds',
          title: context.l10n.cardTypes,
          icon: Icons.dashboard_outlined,
          options: {
            for (final kind in {...availableKinds, ...value.kinds})
              kind: canvasKindLabel(context, kind),
          },
          selection: value.kinds,
          optionIcon: canvasKindIcon,
          onChanged: (kinds) => onChanged(value.copyWith(kinds: kinds)),
        ),
        if (availableKinds.contains('task') || value.statuses.isNotEmpty)
          _group(
            context,
            id: 'statuses',
            title: context.l10n.taskStatuses,
            icon: Icons.check_circle_outline_rounded,
            options: {
              'open': context.l10n.graphTaskOpen,
              'notStarted': context.l10n.graphTaskNotStarted,
              'inProgress': context.l10n.taskStatusInProgress,
              'done': context.l10n.graphTaskDone,
            },
            selection: value.statuses,
            optionIcon: (id) => switch (id) {
              'done' => Icons.task_alt_rounded,
              'inProgress' => Icons.timelapse_rounded,
              'notStarted' => Icons.radio_button_unchecked_rounded,
              _ => Icons.radio_button_checked_rounded,
            },
            onChanged: (statuses) =>
                onChanged(value.copyWith(statuses: statuses)),
          ),
        if (availableProjects.isNotEmpty)
          _group(
            context,
            id: 'projects',
            title: context.l10n.projects,
            icon: Icons.folder_outlined,
            options: availableProjects,
            selection: value.projects,
            optionIcon: (_) => Icons.folder_outlined,
            onChanged: (projects) =>
                onChanged(value.copyWith(projects: projects)),
          ),
        if (availableTags.isNotEmpty || value.tags.isNotEmpty)
          _group(
            context,
            id: 'tags',
            title: context.l10n.taskTags,
            icon: Icons.sell_outlined,
            options: {
              for (final tag in {...availableTags, ...value.tags}) tag: tag,
            },
            selection: value.tags,
            optionIcon: (_) => Icons.tag_rounded,
            onChanged: (tags) => onChanged(value.copyWith(tags: tags)),
          ),
      ],
    ),
  );

  Widget _filterGroups(BuildContext context) => Material(
    color: context.colors.surfaceGlass,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.colors.borderGlass),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.filter_alt_outlined,
                size: 18,
                color: context.colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.canvasFilterGroups,
                  style: context.typography.bodySm.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final group in groups)
            Row(
              children: [
                IconButton(
                  key: ValueKey('canvas-filter-group-toggle-${group.id}'),
                  tooltip: group.visible
                      ? context.l10n.hideCanvasFilterGroup
                      : context.l10n.showCanvasFilterGroup,
                  onPressed: onGroupVisibilityChanged == null
                      ? null
                      : () =>
                            onGroupVisibilityChanged!(group.id, !group.visible),
                  isSelected: group.visible,
                  selectedIcon: const Icon(Icons.visibility_outlined, size: 19),
                  icon: const Icon(Icons.visibility_off_outlined, size: 19),
                  style:
                      IconButton.styleFrom(
                        foregroundColor: context.colors.onSurfaceVariant,
                      ).copyWith(
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                      ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.bodySm.copyWith(
                          color: group.visible
                              ? context.colors.onSurface
                              : context.colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        context.l10n.canvasCardCount(group.length),
                        style: context.typography.bodySm.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Theme(
                  data: Theme.of(context).copyWith(
                    popupMenuTheme: AppMenuStyles.popupFor(context.colors),
                  ),
                  child: PopupMenuButton<String>(
                    key: ValueKey('canvas-filter-group-more-${group.id}'),
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 20,
                      color: context.colors.onSurfaceVariant,
                    ),
                    onSelected: (action) {
                      if (action == 'rename') onRenameGroup?.call(group);
                      if (action == 'remove') onRemoveGroup?.call(group);
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'rename',
                        child: Row(
                          children: [
                            const Icon(Icons.edit_outlined, size: 18),
                            const SizedBox(width: 10),
                            Text(context.l10n.rename),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'remove',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 10),
                            Text(context.l10n.removeCanvasFilterGroup),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _group(
    BuildContext context, {
    required String id,
    required String title,
    required IconData icon,
    required Map<String, String> options,
    required Set<String> selection,
    required IconData Function(String) optionIcon,
    required ValueChanged<Set<String>> onChanged,
  }) => Material(
    color: context.colors.surfaceGlass,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.colors.borderGlass),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: context.typography.bodySm.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (selection.isNotEmpty)
                Text(
                  '${selection.length}',
                  style: context.typography.codeLabel.copyWith(
                    color: context.colors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (options.isEmpty)
            Text(context.l10n.nothingFound, style: context.typography.bodySm)
          else
            LayoutBuilder(
              builder: (_, constraints) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in options.entries)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                      ),
                      child: FilterChip(
                        key: ValueKey('canvas-filter-$id-${option.key}'),
                        label: Text(
                          option.value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        labelStyle: context.typography.bodySm.copyWith(
                          fontSize: 13,
                          color: selection.contains(option.key)
                              ? context.colors.primary
                              : context.colors.onSurface,
                        ),
                        avatar: Icon(
                          selection.contains(option.key)
                              ? Icons.check_rounded
                              : optionIcon(option.key),
                          size: 16,
                          color: selection.contains(option.key)
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                        selected: selection.contains(option.key),
                        showCheckmark: false,
                        backgroundColor: context.colors.inputGlass,
                        selectedColor: context.colors.primary.withValues(
                          alpha: .12,
                        ),
                        side: BorderSide(
                          color: selection.contains(option.key)
                              ? context.colors.primary.withValues(alpha: .4)
                              : context.colors.borderGlass,
                        ),
                        shape: const StadiumBorder(),
                        onSelected: (selected) {
                          final next = {...selection};
                          if (selected) {
                            next.add(option.key);
                          } else {
                            next.remove(option.key);
                          }
                          onChanged(next);
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
