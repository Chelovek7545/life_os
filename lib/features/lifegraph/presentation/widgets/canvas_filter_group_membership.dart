import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:graph_canvas/graph_canvas.dart' show GraphSelection;
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasFilterGroup;

class CanvasFilterGroupMembership extends StatelessWidget {
  const CanvasFilterGroupMembership({
    super.key,
    required this.groups,
    required this.selection,
    this.onRemoveFromGroup,
  });

  final List<CanvasFilterGroup> groups;
  final GraphSelection selection;
  final ValueChanged<String>? onRemoveFromGroup;

  @override
  Widget build(BuildContext context) {
    final removable = onRemoveFromGroup != null;
    final memberships = [
      for (final group in groups)
        (
          group: group,
          count:
              group.nodeIds.intersection(selection.nodeIds).length +
              group.noteIds.intersection(selection.noteIds).length,
        ),
    ].where((entry) => entry.count > 0);
    return Padding(
      key: const ValueKey('canvas-context-filter-groups'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.filter_alt_outlined,
                size: 14,
                color: context.colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.canvasFilterGroups,
                  style: context.typography.bodySm.copyWith(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (memberships.isEmpty)
            Text(
              context.l10n.canvasNoFilterGroupMembership,
              style: context.typography.bodySm.copyWith(fontSize: 12),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final entry in memberships)
                  Tooltip(
                    message: entry.group.name,
                    child: Container(
                      key: ValueKey(
                        'canvas-context-filter-group-${entry.group.id}',
                      ),
                      constraints: const BoxConstraints(maxWidth: 240),
                      padding: EdgeInsets.fromLTRB(
                        10,
                        removable ? 2 : 4,
                        removable ? 2 : 10,
                        removable ? 2 : 4,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.inputGlass,
                        border: Border.all(color: context.colors.borderGlass),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              entry.group.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.typography.bodySm.copyWith(
                                color: context.colors.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (selection.length > 1) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${entry.count}/${selection.length}',
                              style: context.typography.codeLabel.copyWith(
                                fontSize: 10,
                              ),
                            ),
                          ],
                          if (removable) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              key: ValueKey(
                                'canvas-context-filter-group-remove-${entry.group.id}',
                              ),
                              tooltip: context.l10n
                                  .removeFromNamedCanvasFilterGroup(
                                    entry.group.name,
                                  ),
                              onPressed: () =>
                                  onRemoveFromGroup!(entry.group.id),
                              icon: const Icon(Icons.close_rounded, size: 14),
                              style: IconButton.styleFrom(
                                foregroundColor:
                                    context.colors.onSurfaceVariant,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size.square(28),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
