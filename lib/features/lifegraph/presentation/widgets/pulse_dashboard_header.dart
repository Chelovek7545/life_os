import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/core/ui/pulse_greeting.dart';
import 'package:life_os/core/ui/pulse_intro.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/features/settings/settings_service.dart';

import 'package:life_os/core/ui/pulse_style.dart';

class PulseDashboardHeader extends StatelessWidget {
  const PulseDashboardHeader({
    super.key,
    required this.date,
    required this.onDate,
    required this.tools,
    this.actions,
  });

  final DateTime date;
  final ValueChanged<DateTime> onDate;
  final Widget tools;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final calendar = DecoratedBox(
      key: const ValueKey('pulse.header.date'),
      decoration: PulseStyle.surfaceFor(context.colors, radius: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: TextButton.icon(
              icon: const Icon(Icons.calendar_today_outlined, size: 16),
              label: Text(
                context.dateFormat('yMMMEd').format(date),
                style: PulseStyle.controlText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2200, 12, 31),
                );
                if (context.mounted && picked != null) onDate(picked);
              },
            ),
          ),
          for (final (step, icon, tooltip) in [
            (-1, Icons.chevron_left, l10n.previousDay),
            (1, Icons.chevron_right, l10n.nextDay),
          ])
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: tooltip,
              icon: Icon(icon, size: 20),
              color: context.colors.primary,
              onPressed: () {
                final day = DateTime(date.year, date.month, date.day + step);
                if (day.year >= 1900 && day.year <= 2200) onDate(day);
              },
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final greeting = ValueListenableBuilder<String>(
            valueListenable: SettingsService.displayName,
            builder: (context, name, _) {
              final text = PulseGreetingText(
                textKey: const ValueKey('pulse.header.greeting'),
                name: name,
                style: PulseStyle.headingFor(
                  context.colors,
                ).copyWith(fontSize: 24),
              );
              return context.dependOnInheritedWidgetOfExactType<PulseIntro>() ==
                      null
                  ? text
                  : PulseIntro.greeting(text);
            },
          );
          final controls = KeyedSubtree(
            key: const ValueKey('pulse.header.controls'),
            child: tools,
          );
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final trailing = Row(
            mainAxisSize: MainAxisSize.min,
            children: [controls, ?actions],
          );
          if (constraints.maxWidth >= 1000 * scale) {
            return Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .31,
                    ),
                    child: greeting,
                  ),
                ),
                calendar,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: trailing,
                ),
              ],
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 16,
                children: [greeting, calendar, trailing],
              ),
            ),
          );
        },
      ),
    );
  }
}
