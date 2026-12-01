import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';

class ProjectOverviewHeader extends StatelessWidget {
  const ProjectOverviewHeader({
    super.key,
    required this.project,
    required this.progress,
    required this.onClose,
    required this.onEdit,
    this.onCreateTask,
    this.dense = false,
  });

  final Project project;
  final ProjectProgress progress;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback? onCreateTask;
  final bool dense;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (dense) return _denseHeader(context);
      final wide =
          constraints.maxWidth >= 640 &&
          MediaQuery.textScalerOf(context).scale(14) <= 21;
      final percentage = '${(progress.fraction * 100).round()}%';
      final glow = AppColors.primaryContainer.withValues(alpha: .09);
      final ringSize = MediaQuery.textScalerOf(context).scale(20) > 30
          ? 104.0
          : wide
          ? 84.0
          : 72.0;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(.65, -1),
            radius: 1.5,
            colors: [glow, Colors.transparent],
            stops: const [0, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: .25),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: glow,
                          blurRadius: 24,
                          spreadRadius: -5,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.folder_outlined,
                      color: AppColors.primary,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineLgMobile.copyWith(
                            fontSize: wide ? 24 : 20,
                            color: AppColors.onSurface,
                            fontFamilyFallback: const ['Inter'],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceGlass,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            context.l10n.projectTypeLabel,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ..._actions(context),
                ],
              ),
              if (project.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  project.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                key: const ValueKey('projects.details.progress'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.surfaceContainerHigh.withValues(alpha: .65),
                      AppColors.surfaceContainer.withValues(alpha: .85),
                    ],
                  ),
                  border: Border.all(color: AppColors.inputBorderGlass),
                  boxShadow: [
                    BoxShadow(
                      color: glow.withValues(alpha: .035),
                      blurRadius: 24,
                      spreadRadius: -8,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Semantics(
                          label: context.l10n.projectProgressTitle,
                          value: percentage,
                          child: ExcludeSemantics(
                            child: Container(
                              width: ringSize,
                              height: ringSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: glow,
                                    blurRadius: 22,
                                    spreadRadius: -10,
                                  ),
                                ],
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned.fill(
                                    child: CircularProgressIndicator(
                                      value: progress.fraction,
                                      strokeWidth: 6,
                                      strokeCap: StrokeCap.round,
                                      color: AppColors.primary,
                                      backgroundColor:
                                          AppColors.surfaceContainerHigh,
                                    ),
                                  ),
                                  Container(
                                    width: ringSize - 16,
                                    height: ringSize - 16,
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.surfaceContainer,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        percentage,
                                        style: AppTypography.headlineLgMobile
                                            .copyWith(
                                              fontSize: wide ? 24 : 20,
                                              color: AppColors.onSurface,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.projectProgressTitle,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.l10n.projectTaskCount(
                                  progress.completed,
                                  progress.total,
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (wide) ...[
                          _stat(
                            Icons.check_box_outlined,
                            progress.total,
                            context.l10n.projectTasksTotal,
                          ),
                          _stat(
                            Icons.account_tree_outlined,
                            progress.subprojects,
                            context.l10n.projectSubprojectsTotal,
                          ),
                        ],
                      ],
                    ),
                    if (!wide) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _metric(
                            Icons.check_box_outlined,
                            '${context.l10n.projectTasksTotal}: ${progress.total}',
                          ),
                          _metric(
                            Icons.account_tree_outlined,
                            context.l10n.projectSubprojectCount(
                              progress.subprojects,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (project.dueDate != null) ...[
                      const SizedBox(height: 12),
                      _metric(
                        Icons.calendar_today_outlined,
                        context.l10n.dueBefore(
                          MaterialLocalizations.of(
                            context,
                          ).formatCompactDate(project.dueDate!),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _denseHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        const Icon(Icons.folder_outlined, color: AppColors.primary, size: 24),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                project.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headlineLgMobile.copyWith(
                  fontSize: 18,
                  color: AppColors.onSurface,
                  fontFamilyFallback: const ['Inter'],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${(progress.fraction * 100).round()}% · ${context.l10n.projectTaskCount(progress.completed, progress.total)}',
                key: const ValueKey('projects.details.progress'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  height: 1.35,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        ..._actions(context),
      ],
    ),
  );

  List<Widget> _actions(BuildContext context) {
    final glow = AppColors.primaryContainer.withValues(alpha: .09);
    return [
      PopupMenuButton<String>(
        tooltip: context.l10n.projectActions,
        icon: const Icon(
          Icons.more_horiz_rounded,
          color: AppColors.onSurfaceVariant,
        ),
        onSelected: (action) {
          if (action == 'create') onCreateTask?.call();
          if (action == 'edit') onEdit();
        },
        itemBuilder: (_) => [
          if (onCreateTask != null)
            PopupMenuItem(value: 'create', child: Text(context.l10n.addTask)),
          PopupMenuItem(value: 'edit', child: Text(context.l10n.edit)),
        ],
      ),
      const SizedBox(width: 4),
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: glow, blurRadius: 20, spreadRadius: -4)],
        ),
        child: IconButton.filled(
          key: const ValueKey('projects.details.close'),
          tooltip: context.l10n.close,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.primaryContainer.withValues(alpha: .28),
            foregroundColor: AppColors.onSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, size: 22),
        ),
      ),
    ];
  }

  Widget _stat(IconData icon, int value, String label) => Container(
    width: 100,
    padding: const EdgeInsetsDirectional.only(start: 16),
    margin: const EdgeInsetsDirectional.only(start: 12),
    decoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(color: AppColors.inputBorderGlass),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
        const SizedBox(height: 6),
        Text(
          '$value',
          style: const TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget _metric(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: AppColors.onSurfaceVariant),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );
}
