import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'package:life_os/core/ui/pulse_style.dart';

class PulseDashboardHeader extends StatelessWidget {
  const PulseDashboardHeader({
    super.key,
    required this.date,
    required this.onDate,
    required this.tools,
  });

  final DateTime date;
  final ValueChanged<DateTime> onDate;
  final Widget tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final calendar = DecoratedBox(
      decoration: PulseStyle.surface(radius: 12),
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
              color: PulseStyle.accent,
              onPressed: () {
                final day = DateTime(date.year, date.month, date.day + step);
                if (day.year >= 1900 && day.year <= 2200) onDate(day);
              },
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 18, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final greeting = Text(
            l10n.pulseGreeting,
            style: PulseStyle.heading.copyWith(fontSize: 24),
          );
          final actions = Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [tools, calendar],
          );
          if (constraints.maxWidth >= 730) {
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(child: greeting),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: actions,
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [greeting, const SizedBox(height: 6), actions],
          );
        },
      ),
    );
  }
}
