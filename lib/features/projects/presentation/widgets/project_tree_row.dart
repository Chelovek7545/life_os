import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'project_tree_surface.dart';

class ProjectTreeRow extends StatelessWidget {
  const ProjectTreeRow({
    super.key,
    required this.project,
    required this.progress,
    required this.onOpen,
    required this.onToggle,
    required this.expanded,
    required this.hasChildren,
    this.selected = false,
    this.branch = const [],
  });

  final Project project;
  final ProjectProgress progress;
  final VoidCallback? onOpen;
  final VoidCallback onToggle;
  final bool expanded;
  final bool hasChildren;
  final bool selected;
  final List<bool> branch;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final textScaler = MediaQuery.textScalerOf(context);
      final showBar = constraints.maxWidth >= 360 && textScaler.scale(12) <= 18;
      return ProjectTreeBranch(
        branch: branch,
        width: constraints.maxWidth,
        onToggle: hasChildren ? onToggle : null,
        expanded: expanded,
        child: ProjectTreeSurface(
          selected: selected,
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: context.colors.primary.withValues(alpha: .13),
                          blurRadius: 16,
                          spreadRadius: -7,
                        ),
                      ],
                    ),
                    child: Icon(
                      expanded && hasChildren
                          ? Icons.folder_open_outlined
                          : Icons.folder_outlined,
                      color: project.isArchived
                          ? context.colors.onSurfaceVariant
                          : context.colors.primary,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: project.name,
                    triggerMode: TooltipTriggerMode.manual,
                    child: Text(
                      project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: branch.length <= 1
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: project.isArchived
                            ? context.colors.onSurfaceVariant
                            : context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: textScaler.scale(12) * 4,
                  child: Text(
                    '${(progress.fraction * 100).round()}%',
                    key: ValueKey('project.tree.progress.${project.id}'),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.colors.onSurface,
                    ),
                  ),
                ),
                if (showBar) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: constraints.maxWidth >= 500 ? 80 : 36,
                    child: LinearProgressIndicator(
                      value: progress.fraction,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(8),
                      color: context.colors.primary,
                      backgroundColor: context.colors.surfaceContainerHigh,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Each entry says whether a branch at that depth continues below this row.
class ProjectTreeBranch extends StatelessWidget {
  const ProjectTreeBranch({
    super.key,
    required this.branch,
    required this.width,
    required this.child,
    this.divider = false,
    this.onToggle,
    this.expanded = false,
    this.rootIndent = 32,
  });

  final List<bool> branch;
  final double width;
  final Widget child;
  final bool divider;
  final VoidCallback? onToggle;
  final bool expanded;
  final double rootIndent;

  @override
  Widget build(BuildContext context) {
    final step = width < 400 ? 16.0 : 20.0;
    final levels = width < 400 ? 3 : 6;
    final visible = branch.length > levels
        ? branch.sublist(0, levels - 1).followedBy([branch.last]).toList()
        : branch;
    final inset = rootIndent + visible.length * step;
    final content = CustomPaint(
      painter: _BranchGuides(
        context.colors,
        visible,
        step,
        divider,
        Directionality.of(context),
        onToggle != null,
        rootIndent,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: inset, end: 12),
        child: child,
      ),
    );
    if (onToggle == null) return content;
    final junction = visible.isEmpty ? rootIndent / 2 : inset - step / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        content,
        PositionedDirectional(
          start: junction - 16,
          top: 0,
          bottom: 0,
          width: 32,
          child: IconButton(
            tooltip: expanded
                ? context.l10n.projectCollapse
                : context.l10n.projectExpand,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
            color: context.colors.onSurface,
            onPressed: onToggle,
            icon: Icon(
              expanded
                  ? Icons.keyboard_arrow_down_rounded
                  : Icons.chevron_right_rounded,
              size: 16,
            ),
          ),
        ),
      ],
    );
  }
}

class _BranchGuides extends CustomPainter {
  final AppPalette colors;

  _BranchGuides(
    this.colors,
    this.branch,
    this.step,
    this.divider,
    this.direction,
    this.toggle,
    this.rootIndent,
  );

  final List<bool> branch;
  final double step;
  final bool divider;
  final TextDirection direction;
  final bool toggle;
  final double rootIndent;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final paint = Paint()
      ..color = colors.onSurfaceVariant.withValues(alpha: .28)
      ..strokeWidth = 1;
    final center = size.height / 2;
    for (var level = 0; level < branch.length; level++) {
      final x = rootIndent + level * step + step / 2;
      final isParentGuide = level == branch.length - 1;
      if (isParentGuide && toggle) {
        canvas.drawLine(Offset(x, 0), Offset(x, center - 8), paint);
        if (branch[level]) {
          canvas.drawLine(Offset(x, center + 8), Offset(x, size.height), paint);
        }
        continue;
      }
      if (isParentGuide || branch[level]) {
        final bottom = branch[level] ? size.height : center;
        canvas.drawLine(Offset(x, 0), Offset(x, bottom), paint);
      }
      if (isParentGuide) {
        canvas.drawLine(
          Offset(x, center),
          Offset(x + step / 2 - 2, center),
          paint,
        );
      }
    }
    if (divider) {
      paint.color = colors.inputBorderGlass;
      canvas.drawLine(
        Offset(rootIndent + branch.length * step, size.height - .5),
        Offset(size.width, size.height - .5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BranchGuides oldDelegate) =>
      oldDelegate.colors != colors ||
      step != oldDelegate.step ||
      divider != oldDelegate.divider ||
      direction != oldDelegate.direction ||
      toggle != oldDelegate.toggle ||
      rootIndent != oldDelegate.rootIndent ||
      !listEquals(branch, oldDelegate.branch);
}
