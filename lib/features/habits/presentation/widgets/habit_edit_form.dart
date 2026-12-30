import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import '../habit_labels.dart';
import 'package:habits_api/habits_api.dart';
import 'package:habits_plugin/habits_panels.dart'
    show
        HabitTimePresentation,
        habitColorFor,
        habitIconFor,
        habitTimeFromTimeOfDay,
        kHabitColors,
        kHabitIcons;
import 'package:life_os/features/habits/presentation/widgets/habit_panel_style.dart';

const _timeOptions = [
  (Icons.wb_sunny_outlined, MorningHabit()),
  (Icons.restaurant, LunchHabit()),
  (Icons.nightlight_outlined, EveningHabit()),
  (Icons.schedule, AnytimeHabit()),
];

Map<String, String> _iconLabels(BuildContext context) => {
  'task_alt': context.l10n.habitIconCheck,
  'fitness_center': context.l10n.habitIconWorkout,
  'directions_run': context.l10n.habitIconRun,
  'medication': context.l10n.habitIconMedicine,
  'restaurant': context.l10n.habitIconFood,
  'menu_book': context.l10n.habitIconReading,
  'self_improvement': context.l10n.habitIconMeditation,
  'spa': context.l10n.habitIconPlant,
  'bedtime': context.l10n.habitIconSleep,
  'water_drop': context.l10n.habitIconWater,
  'mood': context.l10n.habitIconMood,
  'school': context.l10n.habitIconStudy,
  'laptop': context.l10n.habitIconComputer,
  'local_drink': context.l10n.habitIconDrink,
  'payments': context.l10n.habitIconFinance,
};

List<String> _colorLabels(BuildContext context) => [
  context.l10n.habitColorOrange,
  context.l10n.habitColorLavender,
  context.l10n.habitColorLightBlue,
  context.l10n.habitColorGreen,
  context.l10n.habitColorPink,
  context.l10n.habitColorYellow,
  context.l10n.habitColorCoral,
  context.l10n.habitColorTurquoise,
];

class HabitEditForm extends StatefulWidget {
  const HabitEditForm({
    super.key,
    required this.initial,
    required this.onSave,
    this.onDelete,
  });

  final Habit? initial;
  final FutureOr<void> Function(Habit) onSave;
  final FutureOr<void> Function()? onDelete;

  @override
  State<HabitEditForm> createState() => _HabitEditFormState();
}

class _HabitEditFormState extends State<HabitEditForm> {
  late final TextEditingController _titleController;
  late HabitType _type;
  late Set<int> _days;
  int? _durationWeeks;
  late String _icon;
  late String _color;
  late TimeOfDay _reminderTime;
  late bool _reminderEnabled;

  bool _busy = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _type = initial?.type ?? const MorningHabit();
    _days = (initial?.schedule.daysOfWeek ?? kAllWeekdays).toSet();
    _durationWeeks = initial?.schedule.durationWeeks;
    _icon = initial?.icon ?? 'task_alt';
    _color = initial?.colorHex ?? kHabitColors.first;
    _reminderEnabled = initial?.reminderTime != null;
    _reminderTime =
        initial?.reminderTime?.toTimeOfDay() ??
        const TimeOfDay(hour: 8, minute: 0);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initialTime) =>
      showTimePicker(context: context, initialTime: initialTime);

  Future<void> _pickScheduledTime() async {
    final picked = await _pickTime(
      _type.time?.toTimeOfDay() ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() => _type = TimeHabit(time: habitTimeFromTimeOfDay(picked)));
    }
  }

  Future<void> _pickReminder() async {
    final picked = await _pickTime(_reminderTime);
    if (picked != null && mounted) {
      setState(() => _reminderTime = picked);
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    await _run(
      () => widget.onSave(
        (widget.initial ?? Habit.create(title: title, type: _type)).copyWith(
          title: title,
          type: _type,
          schedule: HabitSchedule(
            daysOfWeek: kAllWeekdays.where(_days.contains).toList(),
            durationWeeks: _durationWeeks,
          ),
          icon: _icon,
          colorHex: _color,
          reminderTime: _reminderEnabled
              ? habitTimeFromTimeOfDay(_reminderTime)
              : null,
          clearReminderTime: !_reminderEnabled,
        ),
      ),
    );
  }

  Future<void> _run(FutureOr<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => _saveFailed = true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Material(
        color: habitPanelBackgroundFor(context),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(habitPanelRadius),
          ),
          side: BorderSide(color: habitPanelBorderFor(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 560;
            final duration = _buildDuration();
            final reminder = _buildReminder();

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                wide ? 24 : 14,
                16,
                wide ? 24 : 14,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 16),
                  _buildTitleField(),
                  const SizedBox(height: 14),
                  _buildTimeOptions(wide),
                  const SizedBox(height: 12),
                  _buildDays(),
                  const SizedBox(height: 12),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: duration),
                        const SizedBox(width: 12),
                        Expanded(child: reminder),
                      ],
                    )
                  else ...[
                    duration,
                    const SizedBox(height: 12),
                    reminder,
                  ],
                  const SizedBox(height: 12),
                  _buildIcons(),
                  const SizedBox(height: 12),
                  _buildColors(),
                  if (_saveFailed) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        context.l10n.taskSaveError,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _buildSaveButton(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final isEditing = widget.initial != null;
    return Row(
      children: [
        HabitIconBadge(
          icon: Icons.layers_outlined,
          color: habitPanelAccentFor(context),
        ),
        const SizedBox(width: 12),
        Container(width: 1, height: 24, color: habitPanelBorderFor(context)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            isEditing ? context.l10n.editHabit : context.l10n.newHabit,
            style: TextStyle(
              color: context.colors.neutralInk,
              fontSize: 19,
              height: 1.15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 4),
        if (isEditing && widget.onDelete != null) ...[
          _headerButton(
            tooltip: context.l10n.deleteHabit,
            icon: Icons.delete_outline_rounded,
            color: (context.colors.isDark
                ? const Color(0xFFFF6D6D)
                : Theme.of(context).colorScheme.error),
            onPressed: () => _run(widget.onDelete!),
          ),
          const SizedBox(width: 6),
        ],
        _headerButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: Icons.close_rounded,
          color: habitPanelLabelFor(context),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  Widget _headerButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: _busy ? null : onPressed,
    icon: Icon(icon, size: 22),
    style: IconButton.styleFrom(
      foregroundColor: color,
      backgroundColor: context.colors.neutralInk.withValues(alpha: .05),
      minimumSize: const Size.square(42),
      side: BorderSide(color: habitPanelBorderFor(context)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget _buildTitleField() => DecoratedBox(
    decoration: habitPanelCard(context),
    child: TextField(
      controller: _titleController,
      enabled: !_busy,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      cursorColor: habitPanelAccentFor(context),
      style: TextStyle(color: context.colors.neutralInk, fontSize: 17),
      decoration: InputDecoration(
        hintText: context.l10n.habitTitle,
        hintStyle: TextStyle(
          color: (context.colors.isDark
              ? const Color(0xFFB9AAA5)
              : context.colors.onSurfaceVariant),
        ),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: habitPanelAccentFor(context)),
        ),
        disabledBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 18,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
          child: HabitIconBadge(
            icon: habitIconFor(_icon),
            color: habitColorFor(_color),
          ),
        ),
      ),
    ),
  );

  Widget _buildTimeOptions(bool wide) {
    final options = [
      for (final (icon, type) in _timeOptions)
        _HabitOption(
          label: habitTypeLabel(context, type.kind),
          icon: icon,
          selected: _type.kind == type.kind,
          strong: true,
          onPressed: _busy ? null : () => setState(() => _type = type),
        ),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: _sectionTitle(
            Icons.calendar_today_outlined,
            context.l10n.habitWhen,
            trailing: TextButton.icon(
              onPressed: _busy ? null : _pickScheduledTime,
              style: TextButton.styleFrom(
                foregroundColor: habitPanelLabelFor(context),
                textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12),
              ),
              icon: const Icon(Icons.more_time, size: 18),
              label: Text(
                _type.time?.toTimeOfDay().format(context) ??
                    context.l10n.habitExactTime,
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(7),
          decoration: habitPanelCard(context),
          child: wide
              ? _optionRow(options)
              : Column(
                  children: [
                    _optionRow(options.take(2)),
                    const SizedBox(height: 6),
                    _optionRow(options.skip(2)),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildDays() {
    final weekdayLabels = context.dateFormat('E').dateSymbols.SHORTWEEKDAYS;
    final weekdays = kAllWeekdays.take(5).toSet();
    final weekends = kAllWeekdays.skip(5).toSet();
    final label = _days.length == 7
        ? context.l10n.habitEveryDay
        : _days.length == 5 && _days.containsAll(weekdays)
        ? context.l10n.habitWeekdays
        : _days.length == 2 && _days.containsAll(weekends)
        ? context.l10n.habitWeekends
        : context.l10n.habitCustomDays;

    return _section(
      icon: Icons.calendar_today_outlined,
      title: context.l10n.habitDaysOfWeek,
      trailing: PopupMenuButton<Set<int>>(
        enabled: !_busy,
        tooltip: context.l10n.habitDaySchedule,
        color: (context.colors.isDark
            ? const Color(0xFF302828)
            : context.colors.surfaceContainer),
        onSelected: (days) => setState(() => _days = days),
        itemBuilder: (context) => [
          for (final (label, days) in [
            (context.l10n.habitEveryDay, kAllWeekdays.toSet()),
            (context.l10n.habitWeekdays, weekdays),
            (context.l10n.habitWeekends, weekends),
          ])
            PopupMenuItem(
              value: days,
              child: Text(
                label,
                style: TextStyle(color: habitPanelLabelFor(context)),
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: habitPanelLabelFor(context),
                    fontSize: 12,
                  ),
                ),
              ),
              Icon(
                Icons.expand_more,
                size: 18,
                color: habitPanelLabelFor(context),
              ),
            ],
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => _optionRow([
          for (final day in kAllWeekdays)
            _HabitOption(
              label: weekdayLabels[day % DateTime.daysPerWeek],
              selected: _days.contains(day),
              icon: _days.contains(day) && constraints.maxWidth >= 410
                  ? Icons.check_rounded
                  : null,
              horizontalPadding: 1,
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        if (!_days.remove(day)) _days.add(day);
                        if (_days.isEmpty) _days.addAll(kAllWeekdays);
                      });
                    },
            ),
        ], spacing: 4),
      ),
    );
  }

  Widget _buildDuration() {
    final initialWeeks = widget.initial?.schedule.durationWeeks;

    return _section(
      icon: Icons.repeat_rounded,
      title: context.l10n.habitDuration,
      child: _optionRow([
        for (final weeks in [
          null,
          1,
          2,
          3,
          if (initialWeeks != null && initialWeeks > 3) initialWeeks,
        ])
          _HabitOption(
            label: weeks == null ? '∞' : context.l10n.habitWeeks(weeks),
            tooltip: weeks == null ? context.l10n.habitUnlimited : null,
            selected: _durationWeeks == weeks,
            horizontalPadding: 2,
            onPressed: _busy
                ? null
                : () => setState(() => _durationWeeks = weeks),
          ),
      ]),
    );
  }

  Widget _buildReminder() => _section(
    icon: Icons.notifications_none_rounded,
    title: context.l10n.habitReminder,
    trailing: Semantics(
      label: context.l10n.habitReminder,
      child: Switch(
        value: _reminderEnabled,
        onChanged: _busy
            ? null
            : (enabled) => setState(() => _reminderEnabled = enabled),
        activeThumbColor: context.colors.isDark ? Colors.white : null,
        activeTrackColor: context.colors.isDark
            ? (context.colors.usesOriginalDarkAccent
                  ? const Color(0xFFDD713D)
                  : context.colors.accentFill)
            : null,
        inactiveThumbColor: habitPanelLabelFor(context),
        inactiveTrackColor: (context.colors.isDark
            ? const Color(0xFF322B2B)
            : context.colors.surfaceContainerHigh),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    child: _HabitOption(
      label: _reminderTime.format(context),
      icon: Icons.notifications_none_rounded,
      trailingIcon: Icons.expand_more,
      onPressed: _busy || !_reminderEnabled ? null : _pickReminder,
    ),
  );

  Widget _buildIcons() {
    final labels = _iconLabels(context);
    return _section(
      icon: Icons.view_in_ar_outlined,
      title: context.l10n.habitIcon,
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          for (final entry in kHabitIcons.entries)
            SizedBox(
              width: 46,
              child: _HabitOption(
                icon: entry.value,
                tooltip: labels[entry.key],
                selected: _icon == entry.key,
                onPressed: _busy
                    ? null
                    : () => setState(() => _icon = entry.key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildColors() => _section(
    icon: Icons.palette_outlined,
    title: context.l10n.habitColor,
    child: Material(
      type: MaterialType.transparency,
      child: _buildColorOptions(),
    ),
  );

  Widget _buildColorOptions() {
    final labels = _colorLabels(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (index, hex) in kHabitColors.indexed)
          Tooltip(
            message: labels[index],
            child: Semantics(
              button: true,
              selected: _color == hex,
              child: InkWell(
                onTap: _busy ? null : () => setState(() => _color = hex),
                customBorder: const CircleBorder(),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Ink(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: habitColorFor(hex),
                      shape: BoxShape.circle,
                      border: _color == hex
                          ? Border.all(
                              color: context.colors.neutralInk,
                              width: 2,
                            )
                          : null,
                      boxShadow: _color == hex
                          ? [
                              BoxShadow(
                                color: habitColorFor(
                                  hex,
                                ).withValues(alpha: .35),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    child: _color == hex
                        ? Icon(
                            Icons.check,
                            color: context.colors.isDark
                                ? Colors.white
                                : context.colors.foregroundOn(
                                    habitColorFor(hex),
                                  ),
                            size: 22,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSaveButton() => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _titleController,
    builder: (context, value, _) {
      final enabled = !_busy && value.text.trim().isNotEmpty;
      return ElevatedButton.icon(
        onPressed: enabled ? _save : null,
        icon: const Icon(Icons.check_rounded, size: 24),
        label: Text(context.l10n.save),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          backgroundColor: context.colors.habitAccentFill,
          disabledBackgroundColor: (context.colors.isDark
              ? const Color(0xFF2D2523)
              : context.colors.surfaceContainerHigh),
          foregroundColor: context.colors.onAccentFill,
          disabledForegroundColor: context.colors.mutedInk(0x62),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          side: BorderSide(
            color: enabled
                ? habitPanelAccentFor(context)
                : habitPanelBorderFor(context),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
    },
  );

  Widget _section({
    required IconData icon,
    required String title,
    required Widget child,
    Widget? trailing,
  }) => Container(
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
    decoration: habitPanelCard(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(icon, title, trailing: trailing),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  Widget _sectionTitle(IconData icon, String title, {Widget? trailing}) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          children: [
            Icon(icon, color: habitPanelLabelFor(context), size: 21),
            const SizedBox(width: 8),
            Flexible(
              fit: FlexFit.tight,
              flex: 3,
              child: Text(
                title,
                style: TextStyle(
                  color: context.colors.neutralInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              Flexible(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: trailing),
              ),
            ],
          ],
        ),
      );

  Widget _optionRow(Iterable<Widget> options, {double spacing = 6}) => Row(
    children: [
      for (final (index, option) in options.indexed) ...[
        if (index > 0) SizedBox(width: spacing),
        Expanded(child: option),
      ],
    ],
  );
}

class _HabitOption extends StatelessWidget {
  const _HabitOption({
    this.label,
    this.icon,
    this.trailingIcon,
    this.tooltip,
    this.selected,
    this.strong = false,
    this.horizontalPadding = 6,
    required this.onPressed,
  });

  final String? label;
  final IconData? icon;
  final IconData? trailingIcon;
  final String? tooltip;
  final bool? selected;
  final bool strong;
  final double horizontalPadding;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final active = selected == true;
    final fill = active
        ? (strong
              ? context.colors.habitAccentFill
              : context.colors.habitSelectedFill)
        : context.colors.neutralInk.withValues(alpha: .025);
    final button = Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 6,
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: fill,
          disabledBackgroundColor: fill,
          foregroundColor: active && strong
              ? context.colors.onAccentFill
              : active && label == null
              ? habitPanelAccentFor(context)
              : habitPanelLabelFor(context),
          disabledForegroundColor: context.colors.mutedInk(0x62),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide(
            color: active
                ? habitPanelAccentFor(context)
                : habitPanelBorderFor(context),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) Icon(icon, size: label == null ? 21 : 17),
            if (label != null) ...[
              if (icon != null) const SizedBox(width: 4),
              Flexible(child: Text(label!, textAlign: TextAlign.center)),
            ],
            if (trailingIcon != null) ...[
              const Spacer(),
              Icon(trailingIcon, size: 17),
            ],
          ],
        ),
      ),
    );

    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
