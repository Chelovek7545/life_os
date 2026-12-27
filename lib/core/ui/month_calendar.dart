import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/l10n.dart';

/// Monday-first month grid. Without builders it is a compact date picker.
/// [month] controls the visible page independently of [selectedDate].
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.onDaySelected,
    this.selectedDate,
    this.selectedDates = const [],
    this.dayContent,
    this.dayTrailing,
    this.cellHeight,
    this.today,
  });

  final DateTime month;
  final DateTime? selectedDate;
  final List<DateTime> selectedDates;
  final DateTime? today;
  final ValueChanged<DateTime> onDaySelected;
  final Widget? Function(DateTime day)? dayContent;
  final Widget? Function(DateTime day)? dayTrailing;
  final double? cellHeight;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - DateTime.monday;
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final rows = (days + offset + 6) ~/ 7;
    final now = today ?? DateTime.now();
    final weekday = context.dateFormat('E');
    final height =
        cellHeight ??
        MediaQuery.textScalerOf(context).scale(44).clamp(44.0, 68.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 560;
        final gap = narrow ? 3.0 : 6.0;
        Widget week(int index, Widget Function(DateTime) buildCell) => Row(
          children: [
            for (int i = 0; i < 7; i++) ...[
              if (i != 0) SizedBox(width: gap),
              Expanded(
                child: buildCell(
                  DateTime(first.year, first.month, 1 - offset + index * 7 + i),
                ),
              ),
            ],
          ],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            week(
              0,
              (day) => Align(
                alignment: narrow ? Alignment.center : Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: narrow ? 0 : 10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      weekday.format(day).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: .8,
                        color: Colors.white60,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < rows; i++) ...[
              if (i != 0) SizedBox(height: gap),
              week(i, (day) {
                final outside = day.month != month.month;
                final current = DateUtils.isSameDay(now, day);
                final selected =
                    DateUtils.isSameDay(selectedDate, day) ||
                    selectedDates.any((d) => DateUtils.isSameDay(d, day));
                final weekend = day.weekday >= DateTime.saturday;
                final radius = BorderRadius.circular(narrow ? 10 : 14);
                final content = outside ? null : dayContent?.call(day);
                final trailing = outside ? null : dayTrailing?.call(day);
                final number = Container(
                  constraints: const BoxConstraints(
                    minWidth: 27,
                    minHeight: 27,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: current
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xFFFF7A27),
                              AppColors.primaryContainer,
                            ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(30),
                    border: selected
                        ? Border.all(
                            color: current ? Colors.white : AppColors.primary,
                            width: 1.5,
                          )
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: current
                            ? Colors.black
                            : selected
                            ? AppColors.primary
                            : outside
                            ? Colors.white38
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                );
                return SizedBox(
                  height: height,
                  child: Material(
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: radius,
                      side: BorderSide(
                        color: current
                            ? AppColors.primaryContainer.withValues(alpha: .58)
                            : AppColors.borderGlass,
                      ),
                    ),
                    color: current
                        ? const Color(0xFF322017)
                        : outside
                        ? Colors.transparent
                        : weekend
                        ? AppColors.surfaceContainer
                        : AppColors.surfaceContainerLow,
                    child: Semantics(
                      key: ValueKey(('month.day', day)),
                      button: true,
                      selected: selected,
                      label: MaterialLocalizations.of(
                        context,
                      ).formatFullDate(day),
                      child: InkWell(
                        onTap: () => onDaySelected(day),
                        child: Padding(
                          padding: EdgeInsets.all(narrow ? 2 : 6),
                          child: dayContent == null
                              ? Center(
                                  child: SizedBox.square(
                                    dimension: 32,
                                    child: number,
                                  ),
                                )
                              : Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: trailing != null
                                          ? MainAxisAlignment.spaceBetween
                                          : narrow
                                          ? MainAxisAlignment.center
                                          : MainAxisAlignment.start,
                                      children: [
                                        Flexible(
                                          child: SizedBox.square(
                                            dimension: 28,
                                            child: number,
                                          ),
                                        ),
                                        if (trailing != null) ...[
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: trailing,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (content != null)
                                      Expanded(child: content),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}
