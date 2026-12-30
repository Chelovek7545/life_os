import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';

class BaseContainer extends StatelessWidget {
  const BaseContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.all(color: context.colors.borderGlass, width: 1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      padding: EdgeInsets.all(AppSpacing.xl),
      child: child,
    );
  }
}
