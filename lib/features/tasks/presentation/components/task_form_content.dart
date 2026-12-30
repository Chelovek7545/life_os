import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/features/tasks/presentation/task_status_visuals.dart';
import 'package:tasks_api/tasks_api.dart' show WorkLogsApi, Task, TaskStatus;
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/month_calendar.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/base_container.dart';
import 'package:life_os/core/ui/app_dropdown_menu.dart';
import 'package:life_os/core/ui/date_and_time_pick_button.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/features/tasks/presentation/components/work_logs_section.dart';
import 'task_sequence_section.dart';

export 'task_sequence_section.dart' show OnTaskSequenceChange;

typedef OnTaskSubmit = void Function(Task task);

/// Содержимое формы задачи: поля, выбор дат/проекта/статуса и сохранение.
/// Не зависит от того, где показано — в шторке, панели или диалоге.
/// Прогрессы [midProgress]/[maxProgress] используются для анимаций раскрытия.
class TaskFormContent extends StatefulWidget {
  const TaskFormContent({
    super.key,
    required this.task,
    required this.projects,
    required this.isEditMode,
    required this.onSubmit,
    required this.onDelete,
    required this.onChanged,
    required this.midProgress,
    required this.maxProgress,
    this.workLogs,
    this.watchTasks,
    this.onSequenceChange,
    this.onOpenLinkedTask,
    this.resetAfterSubmit = true,
  });

  final Task task;
  final WorkLogsApi? workLogs;
  final Stream<List<Task>> Function()? watchTasks;
  final OnTaskSequenceChange? onSequenceChange;
  final Future<void> Function(Task draft, String linkedId)? onOpenLinkedTask;
  final bool resetAfterSubmit;
  final Stream<List<Project>> projects;
  final bool isEditMode;
  final OnTaskSubmit onSubmit;
  final Function(String) onDelete;

  /// Нужно чтобы хранить значения при изменении ориентации.
  final ValueChanged<Task>? onChanged;

  final double midProgress;
  final double maxProgress;

  @override
  State<TaskFormContent> createState() => TaskFormContentState();
}

class TaskFormContentState extends State<TaskFormContent> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  VoidCallback? _onTitleChanged;
  VoidCallback? _onDescChanged;
  String? _selectedProjectId;
  DateTime? _dueDate;
  DateTime? _startsAt;
  DateTime? _endsAt;
  List<DateTime> _selectedDates = [];
  DateTime _datesMonth = DateTime.now();

  TaskStatus _taskStatus = TaskStatus.notStarted;

  bool get isEditMode => widget.isEditMode;

  bool _isUpdating = false;
  bool _openingLinkedTask = false;

  Future<void> _openLinkedTask(String linkedId) async {
    if (_openingLinkedTask) return;
    final open = widget.onOpenLinkedTask;
    if (open == null) return;
    setState(() => _openingLinkedTask = true);
    try {
      await open(_currentDraft, linkedId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.taskSaveError)));
      }
    } finally {
      if (mounted) setState(() => _openingLinkedTask = false);
    }
  }

  Task get _currentDraft => widget.task.copyWith(
    title: _titleController.text.trim().isEmpty
        ? 'Untitled'
        : _titleController.text.trim(),
    description: _descController.text.trim(),
    projectId: Wrapped(_selectedProjectId),
    startsAt: Wrapped(_startsAt),
    endsAt: Wrapped(_endsAt),
    selectedDates: _selectedDates,
    dueDate: Wrapped(_dueDate),
    status: _taskStatus,
  );

  void _emitChanged() {
    if (_isUpdating) return;
    widget.onChanged?.call(
      widget.task.copyWith(
        title: _titleController.text.trim().isEmpty
            ? 'Untitled'
            : _titleController.text.trim(),
        description: _descController.text.trim(),
        projectId: Wrapped(_selectedProjectId),
        startsAt: Wrapped(_startsAt),
        endsAt: Wrapped(_endsAt),
        selectedDates: _selectedDates,
        dueDate: Wrapped(_dueDate),
        status: _taskStatus,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _initFields();
    _onTitleChanged = _emitChanged;
    _onDescChanged = _emitChanged;
    _titleController.addListener(_onTitleChanged!);
    _descController.addListener(_onDescChanged!);
  }

  @override
  void didUpdateWidget(covariant TaskFormContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.task.id != oldWidget.task.id) {
      _initFields();
    }
  }

  void _initFields() {
    _isUpdating = true;
    _titleController.text = widget.task.title;
    _descController.text = widget.task.description;
    _selectedProjectId = widget.task.projectId;
    _startsAt = widget.task.startsAt;
    _endsAt = widget.task.endsAt;
    _selectedDates = List.of(widget.task.selectedDates);
    _datesMonth = _selectedDates.firstOrNull ?? _startsAt ?? DateTime.now();
    _dueDate = widget.task.dueDate;
    _taskStatus = widget.task.status;
    _isUpdating = false;
  }

  @override
  void dispose() {
    _titleController.removeListener(_onTitleChanged!);
    _descController.removeListener(_onDescChanged!);
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  //--------------------- Methods for fields ------------------------
  void submit() {
    final title = _titleController.text.trim();
    final updatedTask = widget.task.copyWith(
      title: title.isEmpty ? 'Untitled' : title,
      description: _descController.text.trim(),
      projectId: Wrapped(_selectedProjectId),
      startsAt: Wrapped(_startsAt),
      endsAt: Wrapped(_endsAt),
      selectedDates: _selectedDates,
      dueDate: Wrapped(_dueDate),
      status: _taskStatus,
    );

    widget.onSubmit(updatedTask);

    if (!isEditMode && widget.resetAfterSubmit) {
      _titleController.clear();
      _descController.clear();
      _selectedProjectId = null;
      _dueDate = null;
      _selectedDates = [];
      _taskStatus = TaskStatus.notStarted;
    }
  }

  void _deleteTask() {
    widget.onDelete(widget.task.id);
  }

  void _onProjectChange(String? newValue) {
    setState(() {
      _selectedProjectId = newValue;
    });
    _emitChanged();
  }

  void _onTaskStatusChange(TaskStatus? v) {
    setState(() {
      _taskStatus = v ?? _taskStatus;
    });
    _emitChanged();
  }

  void _onDueDateChange(DateTime? selected) {
    setState(() => _dueDate = selected);
    _emitChanged();
  }

  //WORKING WITH DATES
  void _onStartsAtChange(DateTime? selected) {
    if (selected != null) _selectedDates = [];
    if (selected != null && _endsAt != null) {
      final end = _endsAt!;
      // Старт переехал на более позднюю дату — конец переезжает на ту же дату
      if (selected.startOfDay.isAfter(end.startOfDay)) {
        _endsAt = end.copyWith(
          year: selected.year,
          month: selected.month,
          day: selected.day,
        );
      } else if (selected.startOfDay.isAtSameMomentAs(end.startOfDay) &&
          !selected.isDateOnly &&
          !selected.isBefore(end)) {
        // Тот же день: время конца подстраиваем под старт + 1 час
        _endsAt = selected.add(const Duration(hours: 1));
      }
    }
    setState(() => _startsAt = selected);
    _emitChanged();
  }

  void _onEndsAtChange(DateTime? selected) {
    if (selected != null) _selectedDates = [];
    if (selected != null && _startsAt != null) {
      final start = _startsAt!;
      // Конец переехал на более раннюю дату — старт переезжает на ту же дату
      if (selected.startOfDay.isBefore(start.startOfDay)) {
        _startsAt = start.copyWith(
          year: selected.year,
          month: selected.month,
          day: selected.day,
        );
      } else if (selected.startOfDay.isAtSameMomentAs(start.startOfDay) &&
          !selected.isDateOnly &&
          !selected.isAfter(start)) {
        // Тот же день: время старта подстраиваем под конец - 1 час
        _startsAt = selected.subtract(const Duration(hours: 1));
      }
    }
    setState(() => _endsAt = selected);
    _emitChanged();
  }

  //Валидация не блокирует выбор: порядок дат/времён автоматически выравнивается в _onStartsAtChange/_onEndsAtChange
  bool _validateEndsAt(DateTime date) {
    return true;
  }

  bool _validateStartsAt(DateTime date) {
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _openingLinkedTask,
      child: _buildFormContent(widget.midProgress, widget.maxProgress),
    );
  }

  Widget _buildFormContent(double midProgress, double maxProgress) {
    final l10n = context.l10n;
    final formatDate = MaterialLocalizations.of(context).formatCompactDate;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: midProgress,
            child: Transform.scale(
              scale:
                  0.95 +
                  (0.05 * midProgress), // Слегка увеличивается при открытии
              child: TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  //fillColor: AppColors.surfaceContainer,
                  labelText: l10n.taskTitle,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.task_alt),
                ),
              ),
            ),
          ),

          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            firstChild: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _QuickActionChip(
                        Icons.calendar_month,
                        _startsAt == null
                            ? l10n.taskSetDay
                            : '${formatDate(_startsAt!)} ${_endsAt != null && _startsAt!.startOfDay != _endsAt!.startOfDay ? "- ${formatDate(_endsAt!)}" : ""}',
                        isActive: _startsAt != null,
                        onPressed: () async {
                          final selected = await chooseDateOnly(
                            context,
                            _startsAt,
                          );
                          if (selected != null) {
                            _onStartsAtChange(
                              selected.copyWith(
                                hour: _startsAt?.hour,
                                minute: _startsAt?.minute,
                              ),
                            );
                            _onEndsAtChange(
                              selected.copyWith(
                                hour: _endsAt?.hour,
                                minute: _endsAt?.minute,
                                second: _endsAt?.second,
                                millisecond: _endsAt?.millisecond,
                                microsecond: _endsAt?.microsecond,
                              ),
                            );
                          }
                        },
                        onCancel: () {
                          _onStartsAtChange(null);
                          _onEndsAtChange(null);
                        },
                      ),
                      SizedBox(width: AppSpacing.sm),

                      _QuickActionChip(
                        Icons.access_time,
                        _startsAt != null && !_startsAt!.isDateOnly
                            ? TimeOfDay.fromDateTime(_startsAt!).format(context)
                            : l10n.taskSetStartTime,
                        isActive: _startsAt != null && !_startsAt!.isDateOnly,
                        onPressed: () async {
                          if (_startsAt == null) return;
                          final selected = await chooseTimeForDate(
                            context,
                            _startsAt!,
                          );
                          if (selected != null && _validateStartsAt(selected)) {
                            _onStartsAtChange(selected);
                          }
                        },
                        onCancel: () =>
                            _onStartsAtChange(_startsAt!.startOfDay),
                      ),
                      SizedBox(width: AppSpacing.sm),

                      Text('-'),
                      SizedBox(width: AppSpacing.sm),

                      _QuickActionChip(
                        Icons.access_time,
                        _endsAt != null && !_endsAt!.isDateOnly
                            ? TimeOfDay.fromDateTime(_endsAt!).format(context)
                            : l10n.taskSetEndTime,
                        isActive: _endsAt != null && !_endsAt!.isDateOnly,
                        onPressed: () async {
                          if (_endsAt == null && _startsAt == null) return;

                          final selected = await chooseTimeForDate(
                            context,
                            _endsAt ?? _startsAt!,
                          );
                          if (selected != null && _validateEndsAt(selected)) {
                            _onEndsAtChange(
                              _startsAt?.copyWith(
                                hour: selected.hour,
                                minute: selected.minute,
                              ),
                            );
                          }
                        },
                        onCancel: () => _onEndsAtChange(_endsAt?.startOfDay),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            secondChild: Column(
              //crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                TextField(
                  controller: _descController,
                  minLines: 3,
                  maxLines: 10,
                  decoration: InputDecoration(
                    fillColor: context.colors.surface,
                    hoverColor: context.colors.surfaceBright,
                    labelText: l10n.taskDescription,
                    prefixIcon: const Icon(Icons.description),
                  ),
                ),
                SizedBox(height: AppMargins.md),
                Row(
                  children: [
                    Expanded(
                      child: dateAndTimePickButton(
                        context,
                        label: l10n.taskStartsAt,
                        date: _startsAt,
                        onDateChange: _onStartsAtChange,
                        validate: _validateStartsAt,
                      ),
                    ),
                    SizedBox(
                      width: AppMargins.lg,
                      child: Center(child: Text("-")),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          dateAndTimePickButton(
                            context,
                            label: l10n.taskEndsAt,
                            date: _endsAt,
                            onDateChange: _onEndsAtChange,
                            validate: _validateEndsAt,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  key: const ValueKey('task.selected-dates-toggle'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.taskTypeMulti),
                  value: _selectedDates.isNotEmpty,
                  onChanged: (enabled) {
                    setState(() {
                      _selectedDates = enabled
                          ? [DateUtils.dateOnly(_startsAt ?? DateTime.now())]
                          : [];
                      if (enabled) {
                        _datesMonth = _selectedDates.first;
                        _startsAt = null;
                        _endsAt = null;
                      }
                    });
                    _emitChanged();
                  },
                ),
                if (_selectedDates.isNotEmpty) ...[
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => setState(
                          () => _datesMonth = DateTime(
                            _datesMonth.year,
                            _datesMonth.month - 1,
                          ),
                        ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatMonthYear(_datesMonth),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(
                          () => _datesMonth = DateTime(
                            _datesMonth.year,
                            _datesMonth.month + 1,
                          ),
                        ),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  MonthCalendar(
                    month: _datesMonth,
                    selectedDates: _selectedDates,
                    onDaySelected: (day) {
                      setState(() {
                        if (_selectedDates.any(
                          (d) => DateUtils.isSameDay(d, day),
                        )) {
                          _selectedDates.removeWhere(
                            (d) => DateUtils.isSameDay(d, day),
                          );
                        } else {
                          _selectedDates.add(DateUtils.dateOnly(day));
                          _selectedDates.sort();
                        }
                      });
                      _emitChanged();
                    },
                  ),
                ],
                const SizedBox(height: AppMargins.lg),
                BaseContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.taskStatus,
                            style: context.typography.codeLabel.copyWith(
                              color: context.colors.neutralInk,
                            ),
                          ),
                          Flexible(
                            child: AppDropdownMenu<TaskStatus>(
                              key: ValueKey(l10n.localeName),
                              width: 180,
                              selectOnly: true,
                              onSelected: _onTaskStatusChange,
                              initialSelection: _taskStatus,
                              dropdownMenuEntries: [
                                ...TaskStatus.values.map((e) {
                                  return DropdownMenuEntry(
                                    value: e,
                                    label: e.localizedTitle(context),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppMargins.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.projects,
                            style: context.typography.codeLabel.copyWith(
                              color: context.colors.neutralInk,
                            ),
                          ),
                          Flexible(
                            child: StreamBuilder<List<Project>>(
                              stream: widget.projects,
                              builder: (_, snapshot) {
                                final projectsAsync = snapshot.data;
                                return AppDropdownMenu<String?>(
                                  //key чтобы перестраивалось меню и был виден initial
                                  key: ValueKey(
                                    'project_${_selectedProjectId}_${projectsAsync?.length ?? 0}',
                                  ),
                                  initialSelection: _selectedProjectId,
                                  hintText: l10n.chooseProject,
                                  width: 180,
                                  dropdownMenuEntries: [
                                    DropdownMenuEntry<String?>(
                                      label: l10n.noProject,
                                      value: null,
                                      style: context.buttons.menuButtonStyle(),
                                    ),
                                    if (projectsAsync != null)
                                      ...projectsAsync.map((project) {
                                        return DropdownMenuEntry<String?>(
                                          style: context.buttons
                                              .menuButtonStyle(
                                                bgColor: parseHexColor(
                                                  project.color,
                                                ),
                                              ),
                                          value: project.id,
                                          label: project.name,
                                          labelWidget: Row(
                                            children: [
                                              Icon(
                                                Icons.circle,
                                                size: 12,
                                                color: parseHexColor(
                                                  project.color,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  project.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                  ],
                                  onSelected: _onProjectChange,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppMargins.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.taskDueDate,
                              style: context.typography.codeLabel.copyWith(
                                color: context.colors.neutralInk,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: context.colors.primary
                                    .withValues(alpha: 0.05),
                                overlayColor: context.colors.primary,
                              ),
                              onPressed: () async {
                                final selected = await showDatePicker(
                                  context: context,
                                  initialDate: _dueDate ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2040),
                                );
                                _onDueDateChange(selected);
                              },
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    _dueDate == null
                                        ? l10n.choose
                                        : formatDate(_dueDate!),
                                    style: context.typography.codeLabel
                                        .copyWith(
                                          color: context.colors.primary,
                                        ),
                                  ),
                                  const Icon(Icons.calendar_today, size: 16),
                                  if (_dueDate != null)
                                    GestureDetector(
                                      onTap: () => _onDueDateChange(null),
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: Icon(
                                          Icons.close,
                                          size: 16,
                                          color: context.colors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isEditMode &&
                    widget.watchTasks != null &&
                    widget.onSequenceChange != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  TaskSequenceSection(
                    key: ValueKey(widget.task.id),
                    taskId: widget.task.id,
                    watchTasks: widget.watchTasks!,
                    projects: widget.projects,
                    onSequenceChange: widget.onSequenceChange,
                    onOpenLinkedTask: widget.onOpenLinkedTask == null
                        ? null
                        : _openLinkedTask,
                  ),
                ],
                if (widget.task.id.isNotEmpty && widget.isEditMode) ...[
                  const SizedBox(height: 16),
                  if (widget.workLogs != null)
                    WorkLogsSection(
                      taskId: widget.task.id,
                      repository: widget.workLogs!,
                    ),
                ],
                if (isEditMode) ...[
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _deleteTask,
                      style: OutlinedButton.styleFrom(
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        foregroundColor: (context.colors.isDark
                            ? const Color(0xFFFF8077)
                            : Theme.of(context).colorScheme.error),
                        backgroundColor: (context.colors.isDark
                            ? const Color(0xFF2C1C1B)
                            : Theme.of(context).colorScheme.errorContainer),
                        side: BorderSide(
                          color: context.colors.isDark
                              ? const Color(0xFF5F3331)
                              : Theme.of(
                                  context,
                                ).colorScheme.error.withValues(alpha: .3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text(l10n.deleteTask),
                    ),
                  ),
                ],
              ],
            ),
            crossFadeState: maxProgress > 0.1
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
          ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip(
    this.icon,
    this.label, {
    required this.isActive,
    required this.onPressed,
    required this.onCancel,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onPressed;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final color = isActive
        ? context.colors.primaryContainer
        : context.colors.mutedInk(0xB3);
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? context.colors.overdueGlow
              : context.colors.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? context.colors.overdueGlow
                : context.colors.inputGlass,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: onCancel,
              icon: Icon(isActive ? Icons.close : icon, size: 16, color: color),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              splashRadius: 16,
            ),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
