import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SettingsIcon extends StatelessWidget {
  const SettingsIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    final tint =
        color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    return SvgPicture.asset(
      'assets/icons/settings.svg',
      width: dimension,
      height: dimension,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(
        tint.withValues(alpha: tint.a * (theme.opacity ?? 1)),
        BlendMode.srcIn,
      ),
    );
  }
}
