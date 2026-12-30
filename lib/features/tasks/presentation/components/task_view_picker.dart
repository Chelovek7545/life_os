import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/l10n/l10n.dart';

class TaskViewPicker extends StatefulWidget {
  const TaskViewPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final int selected;
  final ValueChanged<int> onChanged;
  @override
  State<TaskViewPicker> createState() => _TaskViewPickerState();
}

class _TaskViewPickerState extends State<TaskViewPicker> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final icons = [Icons.view_kanban_outlined, Icons.check_box, Icons.event];
    final labels = [
      context.l10n.taskKanbanView,
      context.l10n.taskListView,
      context.l10n.taskCalendarView,
    ];
    final indexes = _open ? [1, 2, 0] : [widget.selected];
    return MouseRegion(
      onEnter: (_) => setState(() => _open = true),
      onExit: (_) => setState(() => _open = false),
      child: HeaderGlass(
        child: AnimatedContainer(
          key: const ValueKey('tasks.view-picker'),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: _open ? 132 : 44,
          height: 44,
          decoration: BoxDecoration(
            color: context.colors.surfaceContainer.withValues(alpha: .76),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: context.colors.borderGlass),
          ),
          clipBehavior: Clip.hardEdge,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: [
                for (final i in indexes)
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: labels[i],
                      isSelected: widget.selected == i,
                      style: IconButton.styleFrom(
                        foregroundColor: widget.selected == i
                            ? context.colors.primaryContainer
                            : context.colors.onSurface,
                      ),
                      onPressed: () {
                        if (!_open) {
                          setState(() => _open = true);
                        } else {
                          widget.onChanged(i);
                          setState(() => _open = false);
                        }
                      },
                      icon: Icon(icons[i], size: 21),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
