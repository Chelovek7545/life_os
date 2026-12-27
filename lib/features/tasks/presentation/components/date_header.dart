import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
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
                icon: const Icon(
                  Icons.chevron_left,
                  color: Colors.white70,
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
                  child: Column(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder:
                            (Widget child, Animation<double> animation) {
                              // Одновременно анимируем прозрачность и высоту
                              return FadeTransition(
                                opacity: animation,
                                child: SizeTransition(
                                  sizeFactor: animation,
                                  fixedCrossAxisSizeFactor: 1,
                                  child: child,
                                ),
                              );
                            },
                        child:
                            anchorDate.startOfDay == DateTime.now().startOfDay
                            ? Text(
                                l10n.today.toUpperCase(),
                                key: ValueKey(
                                  'today_text',
                                ), // Key обязателен для работы AnimatedSwitcher
                                style: AppTypography.codeLabel,
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('empty_space'),
                              ),
                      ),
                      const SizedBox(height: AppMargins.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title ??
                              MaterialLocalizations.of(
                                context,
                              ).formatCompactDate(anchorDate),
                          style: AppTypography.headlineMd.copyWith(
                            fontFamily: 'Inter',
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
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
                icon: const Icon(
                  Icons.chevron_right,
                  color: Colors.white70,
                  size: 32,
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
