import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_button_styles.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/l10n/l10n.dart';

Widget dateAndTimePickButton(
  BuildContext context, {
  required String label,
  DateTime? date,
  required ValueChanged<DateTime?> onDateChange,
  required bool Function(DateTime) validate,
}) {
  final l10n = context.l10n;
  void chooseDate() async {
    final dt = await chooseDateOnly(context, date);
    if (dt != null) {
      if (validate(dt)) {
        onDateChange(dt);
      } else {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   const SnackBar(content: Text('End time must be after start time')),
        // );
      }
    }
  }

  //Эта функция вызывается только если date не ноль
  void chooseTime() async {
    final dt = await chooseTimeForDate(context, date!);
    if (dt != null) {
      if (validate(dt)) {
        onDateChange(dt);
      } else {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   const SnackBar(content: Text('End time must be after start time')),
        // );
      }
    }
  }

  return Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    crossAxisAlignment: CrossAxisAlignment.center,
    //alignment: AlignmentDirectional.topEnd,
    children: [
      Container(
        constraints: BoxConstraints(minWidth: 120, maxWidth: 160),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 192),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              overlayColor: AppColors.inputGlass,
              padding: EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            
            onPressed: chooseDate,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: AppColors.secondary,
                        ),
                        AnimatedSize(
                          // плавно меняет ширину от 0 до размера иконки
                          duration: Duration(milliseconds: 200),
                          reverseDuration: Duration(milliseconds: 200),
                          curve: Curves.easeInOut,
                          alignment: Alignment.centerLeft,
                          child: date != null
                              ? Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: IconButton(
                                    style: AppButtonStyles.activeButtonStyle
                                        .copyWith(
                                          padding: WidgetStateProperty.all(
                                            EdgeInsets.all(16),
                                          ),
                                        ),
                                    onPressed: () => onDateChange(null),
                                    icon: Icon(
                                      Icons.close,
                                      size: 14,
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              : SizedBox(width: 0),
                        ),
                      ],
                    ),
                    SizedBox(height: AppMargins.lg),

                    Text(
                      label,
                      style: AppTypography.codeLabel.copyWith(
                        fontSize: 14,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppMargins.xs),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        date == null
                            ? l10n.taskNoDate
                            : MaterialLocalizations.of(context)
                                  .formatCompactDate(date),
                        style: AppTypography.codeLabel.copyWith(
                          color: date == null ? Colors.white54 : Colors.white,
                        ),
                      ),
                      SizedBox(height: AppMargins.xs),
                      TextButton(
                        style: TextButton.styleFrom(
                          textStyle: AppTypography.codeLabel.copyWith(
                            fontSize: 26,
                            color: Colors.white,
                          ),
                        ),
                        onPressed: date != null ? chooseTime : null,
                        //style: AppButtonStyles.baseButtonStyle,
                        child: Text(
                          date == null || date.isDateOnly
                              ? l10n.time
                              : TimeOfDay.fromDateTime(date).format(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
