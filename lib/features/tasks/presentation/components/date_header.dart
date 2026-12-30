import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/l10n.dart';

class DateHeader extends StatelessWidget {
  final DateTime anchorDate;
  final ValueChanged<DateTime> onDateChange;

  const DateHeader({
    super.key,
    required this.anchorDate,
    required this.onDateChange,
    this.title,
    this.previousLabel,
    this.nextLabel,
    this.onPrevious,
    this.onNext,
  });

  final String? title, previousLabel, nextLabel;
  final VoidCallback? onPrevious, onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isToday = anchorDate.startOfDay == DateTime.now().startOfDay;
    final dateLabel =
        title ??
        MaterialLocalizations.of(context).formatCompactDate(anchorDate);
    final dateStyle = context.typography.headlineMd.copyWith(
      fontFamily: 'Inter',
      fontSize: 18,
    );
    final todayLabel = l10n.today.toUpperCase();
    Size measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.localeOf(context),
        maxLines: 1,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final labelSize = measure(todayLabel, context.typography.codeLabel);
    final dateSize = measure(dateLabel, dateStyle);
    final contentHeight = labelSize.height + AppMargins.xs + dateSize.height;
    Widget dateText() => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        dateLabel,
        key: const ValueKey('date-header.date'),
        style: dateStyle,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GlassPanel(
              borderRadius: AppRadius.full,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                tooltip: previousLabel ?? l10n.previousDay,
                icon: Icon(
                  Icons.chevron_left,
                  color: context.colors.mutedInk(0xB3),
                  size: 22,
                ),
                onPressed:
                    onPrevious ??
                    () => onDateChange(DateUtils.addDaysToDate(anchorDate, -1)),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: anchorDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2140),
                  );
                  if (date != null && context.mounted) onDateChange(date);
                },
                child: GlassPanel(
                  borderRadius: AppRadius.full,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: 4,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: labelSize.width),
                    child: SizedBox(
                      width: dateSize.width,
                      height: contentHeight,
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.topCenter,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: SizeTransition(
                                      sizeFactor: animation,
                                      fixedCrossAxisSizeFactor: 1,
                                      child: child,
                                    ),
                                  ),
                              child: isToday
                                  ? FittedBox(
                                      key: const ValueKey('today_text'),
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        todayLabel,
                                        style: context.typography.codeLabel,
                                      ),
                                    )
                                  : const SizedBox.shrink(
                                      key: ValueKey('empty_space'),
                                    ),
                            ),
                          ),
                          AnimatedAlign(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeInOut,
                            alignment: isToday
                                ? Alignment.bottomCenter
                                : Alignment.center,
                            child: dateText(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            GlassPanel(
              borderRadius: AppRadius.full,

              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                tooltip: nextLabel ?? l10n.nextDay,
                icon: Icon(
                  Icons.chevron_right,
                  color: context.colors.mutedInk(0xB3),
                  size: 22,
                ),
                onPressed:
                    onNext ??
                    () => onDateChange(DateUtils.addDaysToDate(anchorDate, 1)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
