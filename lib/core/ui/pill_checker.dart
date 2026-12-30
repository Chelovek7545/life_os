//TO DO: Доделать
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';

class PillChecker extends StatefulWidget {
  final List<String> options;
  final Function(int) onSelectionChanged;

  const PillChecker({
    super.key,
    required this.options,
    required this.onSelectionChanged,
  });

  static Widget preview() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: PillChecker(
        options: const ['Morning', 'Afternoon', 'Evening'],
        onSelectionChanged: (_) {},
      ),
    );
  }

  @override
  State<PillChecker> createState() => _PillCheckerState();
}

class _PillCheckerState extends State<PillChecker> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.borderGlass),
      ),
      child: Row(
        children: List.generate(widget.options.length, (index) {
          final isSelected = index == selectedIndex;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.all(1.0),
              child: GestureDetector(
                onTap: () {
                  setState(() => selectedIndex = index);
                  widget.onSelectionChanged(index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? context.colors.accentFill
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? Colors.transparent
                          : context.colors.neutralInk.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.options[index],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isSelected
                            ? (context.colors.isDark
                                  ? Colors.white
                                  : context.colors.onAccentFill)
                            : context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
