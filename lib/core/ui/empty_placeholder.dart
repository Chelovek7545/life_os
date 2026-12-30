import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

class EmptyPlaceholder extends StatelessWidget {
  const EmptyPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        context.l10n.noTasks,
        style: context.typography.headlineLgMobile.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
