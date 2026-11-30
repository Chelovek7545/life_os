import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/l10n/l10n.dart';

class EmptyPlaceholder extends StatelessWidget {
  const EmptyPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        context.l10n.noTasks,
        style: AppTypography.headlineLgMobile.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}
