import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';

class ProjectTreeSurface extends StatefulWidget {
  const ProjectTreeSurface({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.muted = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final bool muted;

  @override
  State<ProjectTreeSurface> createState() => _ProjectTreeSurfaceState();
}

class _ProjectTreeSurfaceState extends State<ProjectTreeSurface> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected || _hovered || _focused;
    final radius = BorderRadius.circular(12);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: widget.muted
              ? [AppColors.surfaceContainerLow, AppColors.surface]
              : [AppColors.surfaceBright, AppColors.surfaceContainerLow],
        ),
        border: Border.all(
          color: active
              ? AppColors.primary.withValues(alpha: .42)
              : AppColors.inputBorderGlass,
        ),
        boxShadow: [
          if (active)
            BoxShadow(
              color: AppColors.primaryContainer.withValues(alpha: .14),
              blurRadius: 20,
              spreadRadius: -7,
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          hoverColor: AppColors.primary.withValues(alpha: .04),
          focusColor: AppColors.primary.withValues(alpha: .08),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
