import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:life_os/features/settings/settings_service.dart';

/// A clipped glass control in a pinned header. Place sibling controls inside
/// one BackdropGroup so they can share the same background blur operation.
class HeaderGlass extends StatelessWidget {
  const HeaderGlass({super.key, required this.child, this.radius = 24});

  static final _filter = ImageFilter.blur(sigmaX: 8, sigmaY: 8);
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: ValueListenableBuilder<bool>(
      valueListenable: SettingsService.hasBlur,
      builder: (context, enabled, child) => BackdropFilter.grouped(
        filter: _filter,
        enabled: enabled,
        child: child,
      ),
      child: child,
    ),
  );
}
