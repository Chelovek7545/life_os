import 'package:flutter/material.dart';
import 'package:life_os/core/ui/app_color_picker.dart';

/// Совместимая точка входа для формы проекта.
class ProjectColorPicker extends StatelessWidget {
  const ProjectColorPicker({
    super.key,
    required this.color,
    required this.onChanged,
    required this.enabled,
  });

  final Color color;
  final ValueChanged<Color> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) =>
      AppColorPicker(color: color, onChanged: onChanged, enabled: enabled);
}
