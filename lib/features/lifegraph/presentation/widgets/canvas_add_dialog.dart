import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';

import 'canvas_visuals.dart';

enum CanvasAddAction { existingObject, frame, fileLibrary }

class CanvasAddPanel extends StatelessWidget {
  const CanvasAddPanel({
    super.key,
    required this.editors,
    required this.onSelected,
    required this.onClose,
  });
  final List<GraphNodeEditor> editors;
  final ValueChanged<Object> onSelected;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final options = <_CanvasAddOption>[
      for (final editor in editors.where(
        (editor) => !const {'task', 'project', 'goal'}.contains(editor.kind),
      ))
        _CanvasAddOption(
          onSelected: onSelected,
          value: editor,
          icon: canvasKindIcon(editor.kind),
          title: editor.standaloneForm!.labelFor(context),
          accented: true,
        ),
      _CanvasAddOption(
        onSelected: onSelected,
        value: CanvasAddAction.existingObject,
        icon: Icons.dashboard_customize_outlined,
        title: context.l10n.addFromList,
        detail: context.l10n.existingCanvasKinds,
      ),
      _CanvasAddOption(
        onSelected: onSelected,
        value: CanvasAddAction.fileLibrary,
        icon: Icons.perm_media_outlined,
        title: context.l10n.filesFromLibrary,
      ),
      _CanvasAddOption(
        onSelected: onSelected,
        value: CanvasAddAction.frame,
        icon: Icons.crop_square_rounded,
        title: context.l10n.createFrame,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 540 ||
            MediaQuery.textScalerOf(context).scale(16) > 20;
        final padding = compact ? AppSpacing.lg : AppSpacing.xl;
        return FocusTraversalGroup(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const _OptionIcon(
                      Icons.add_rounded,
                      accented: true,
                      size: 44,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          context.l10n.addToCanvas,
                          style: AppTypography.headlineLgMobile.copyWith(
                            color: AppColors.onSurface,
                            fontFamilyFallback: const ['Inter'],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      tooltip: context.l10n.close,
                      onPressed: onClose,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surfaceBright,
                        foregroundColor: AppColors.onSurfaceVariant,
                        minimumSize: const Size.square(44),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                SizedBox(height: padding),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: compact ? AppSpacing.sm : AppSpacing.md,
                      children: compact
                          ? options
                          : [
                              for (var i = 0; i < options.length; i += 2)
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: options[i]),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: i + 1 < options.length
                                            ? options[i + 1]
                                            : const SizedBox(),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CanvasAddOption extends StatelessWidget {
  const _CanvasAddOption({
    required this.value,
    required this.onSelected,
    required this.icon,
    required this.title,
    this.detail,
    this.accented = false,
  });

  final Object value;
  final ValueChanged<Object> onSelected;
  final IconData icon;
  final String title;
  final String? detail;
  final bool accented;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () => onSelected(value),
    style: ButtonStyle(
      alignment: Alignment.centerLeft,
      padding: const WidgetStatePropertyAll(EdgeInsets.all(AppSpacing.lg)),
      minimumSize: const WidgetStatePropertyAll(Size(0, 80)),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl)),
        ),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.focused)
              ? AppColors.primaryContainer
              : states.contains(WidgetState.hovered)
              ? AppColors.primary.withValues(alpha: .34)
              : AppColors.borderGlass,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)
            ? AppColors.surfaceBright
            : AppColors.surfaceContainerLow,
      ),
      overlayColor: WidgetStatePropertyAll(
        AppColors.primary.withValues(alpha: .08),
      ),
      animationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
    ),
    child: Row(
      children: [
        _OptionIcon(icon, accented: accented),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              if (detail case final description?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(description, style: AppTypography.bodySm),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: AppColors.onSurfaceVariant,
        ),
      ],
    ),
  );
}

class _OptionIcon extends StatelessWidget {
  const _OptionIcon(this.icon, {required this.accented, this.size = 40});
  final IconData icon;
  final bool accented;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: accented
          ? AppColors.primaryContainer.withValues(alpha: .12)
          : AppColors.surfaceBright,
      border: Border.all(
        color: accented
            ? AppColors.primaryContainer.withValues(alpha: .22)
            : AppColors.borderGlass,
      ),
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Icon(
      icon,
      size: 21,
      color: accented ? AppColors.primary : AppColors.onSurfaceVariant,
    ),
  );
}
