import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';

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
      final wide = constraints.maxWidth >= 500;
      return Material(
        color: selected ? AppColors.surfaceBright : Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: ProjectTreeBranch(
            branch: branch,
            width: constraints.maxWidth,
            divider: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: hasChildren
                        ? IconButton(
                            tooltip: expanded
                                ? context.l10n.projectCollapse
                                : context.l10n.projectExpand,
                            padding: EdgeInsets.zero,
                            onPressed: onToggle,
                            icon: Icon(
                              expanded
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.chevron_right_rounded,
                              size: 20,
                            ),
                          )
                        : null,
                  ),
                  const Icon(
                    Icons.folder_outlined,
                    color: AppColors.onSurface,
                    size: 23,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: branch.length <= 1
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: project.isArchived
                            ? AppColors.onSurfaceVariant
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${(progress.fraction * 100).round()}%',
                    key: ValueKey('project.tree.progress.${project.id}'),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  if (constraints.maxWidth >= 300) ...[
                    SizedBox(width: wide ? 10 : 6),
                    SizedBox(
                      width: wide ? 112 : 36,
                      child: LinearProgressIndicator(
                        value: progress.fraction,
                        minHeight: 9,
                        borderRadius: BorderRadius.circular(8),
                        color: AppColors.primary,
                        backgroundColor: AppColors.surfaceContainerHigh,
                      ),
                    ),
                  ],
                ],
              ),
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
  });

  final List<bool> branch;
  final double width;
  final Widget child;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final step = width < 400 ? 18.0 : 28.0;
    final levels = width < 400 ? 2 : 5;
    final visible = branch.length > levels
        ? branch.sublist(0, levels - 1).followedBy([branch.last]).toList()
        : branch;
    return CustomPaint(
      painter: _BranchGuides(
        visible,
        step,
        divider,
        Directionality.of(context),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: visible.length * step,
          end: 12,
        ),
        child: child,
      ),
    );
  }
}

class _BranchGuides extends CustomPainter {
  _BranchGuides(this.branch, this.step, this.divider, this.direction);

  final List<bool> branch;
  final double step;
  final bool divider;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final paint = Paint()..color = AppColors.borderGlass;
    final center = size.height / 2;
    for (var level = 0; level < branch.length; level++) {
      final x = level * step + step / 2;
      final isParentGuide = level == branch.length - 1;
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
      canvas.drawLine(
        Offset(branch.length * step, size.height - .5),
        Offset(size.width, size.height - .5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BranchGuides oldDelegate) =>
      step != oldDelegate.step ||
      divider != oldDelegate.divider ||
      direction != oldDelegate.direction ||
      !listEquals(branch, oldDelegate.branch);
}
