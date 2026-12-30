import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';

class PillSwitcher extends StatefulWidget {
  final List<Widget> options;
  final List<Color>? colors;
  final Function(int) onSelectionChanged;
  final double? outerPadding;
  final double? paddingBetweenOptions;
  final double? innerPadding;
  final int selectedIndex;

  const PillSwitcher({
    super.key,
    required this.options,
    required this.onSelectionChanged,
    required this.selectedIndex,
    this.outerPadding,
    this.paddingBetweenOptions,
    this.innerPadding,
    this.colors,
  });

  @override
  State<PillSwitcher> createState() => _PillSwitcherState();
}

class _PillSwitcherState extends State<PillSwitcher> {
  BorderRadius radiusForIndex(int index, Radius inner, Radius outer) {
    if (index == 0) {
      return BorderRadius.only(
        topLeft: outer,
        bottomLeft: outer,
        topRight: inner,
        bottomRight: inner,
      );
    }

    if (index == widget.options.length - 1) {
      return BorderRadius.only(
        topLeft: inner,
        bottomLeft: inner,
        topRight: outer,
        bottomRight: outer,
      );
    }

    return BorderRadius.all(inner);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(widget.outerPadding ?? AppSpacing.sm),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: context.colors.borderGlass),
      ),
      child: Row(
        //mainAxisSize: MainAxisSize.max,
        children: List.generate(widget.options.length, (index) {
          final isSelected = index == widget.selectedIndex;
          final child = widget.options[index];
          return Flexible(
            child: Padding(
              padding: EdgeInsets.all(widget.paddingBetweenOptions ?? 1),
              child: GestureDetector(
                onTap: () {
                  widget.onSelectionChanged(index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.all(widget.innerPadding ?? AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? widget.colors != null
                              ? widget.colors![index]
                              : context.colors.primaryContainer
                        : context.colors.surfaceContainerLow,
                    borderRadius: radiusForIndex(
                      index,
                      Radius.circular(AppRadius.md),
                      Radius.circular(AppRadius.xxl),
                      //AppRadius.xl - AppSpacing.sm
                    ),

                    border: Border.all(
                      color: isSelected
                          ? Colors.transparent
                          : context.colors.inputGlass,
                    ),
                  ),
                  child: Center(child: child),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
