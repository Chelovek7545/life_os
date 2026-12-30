import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';

Widget datePickButton(
  BuildContext context, {
  required String label,
  DateTime? date,
  required ValueChanged<DateTime?> onDateChange,
}) {
  return Row(
    //alignment: AlignmentDirectional.topEnd,
    children: [
      Expanded(
        child: OutlinedButton(
          style: context.buttons.baseButtonStyle,

          onPressed: () async {
            final selected = await showDatePicker(
              context: context,
              initialDate: date ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2140),
            );
            if (selected != null) {
              onDateChange(selected);
            }
          },
          child: Row(
            //mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  date == null
                      ? label
                      : MaterialLocalizations.of(
                          context,
                        ).formatCompactDate(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.codeLabel.copyWith(
                    color: context.colors.neutralInk,
                  ),
                ),
              ),
              const Icon(Icons.calendar_today, size: 16),
            ],
          ),
        ),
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
                  style: context.buttons.activeButtonStyle,
                  onPressed: () => onDateChange(null),
                  icon: Icon(
                    Icons.close,
                    size: 14,
                    color: context.colors.mutedInk(0xB3),
                  ),
                ),
              )
            : SizedBox(width: 0),
      ),
    ],
  );
}
