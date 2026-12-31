import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/l10n.dart';

enum _Period {
  night(5),
  morning(12),
  day(18),
  evening(23);

  const _Period(this.endHour);
  final int endHour;

  static _Period at(DateTime now) => values.firstWhere(
    (period) => now.hour < period.endHour,
    orElse: () => night,
  );

  DateTime nextChange(DateTime now) {
    // At 23:00 the next boundary is 05:00 on the following local date.
    final day = now.hour < endHour ? now.day : now.day + 1;
    return DateTime(now.year, now.month, day, endHour);
  }

  String greeting(AppLocalizations strings, String name) => switch (this) {
    night =>
      name.isEmpty ? strings.pulseNight : strings.pulseNightWithName(name),
    morning =>
      name.isEmpty ? strings.pulseMorning : strings.pulseMorningWithName(name),
    day =>
      name.isEmpty
          ? strings.pulseGreeting
          : strings.pulseGreetingWithName(name),
    evening =>
      name.isEmpty ? strings.pulseEvening : strings.pulseEveningWithName(name),
  };
}

/// Keeps the dashboard and personalization previews on the same local time.
class PulseGreetingText extends StatefulWidget {
  const PulseGreetingText({
    super.key,
    required this.name,
    this.style,
    this.maxLines = 1,
    this.textKey,
  });

  final String name;
  final TextStyle? style;
  final int maxLines;
  final Key? textKey;

  @override
  State<PulseGreetingText> createState() => _PulseGreetingTextState();
}

class _PulseGreetingTextState extends State<PulseGreetingText> {
  late final AppLifecycleListener _lifecycle;
  late _Period _period;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _schedule();
  }

  void _schedule() {
    final now = clock.now().toLocal();
    _period = _Period.at(now);
    _timer?.cancel();
    _timer = Timer(_period.nextChange(now).difference(now), _refresh);
  }

  void _refresh() => setState(_schedule);

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    key: widget.textKey,
    _period.greeting(context.l10n, widget.name.trim()),
    style: widget.style,
    maxLines: widget.maxLines,
    overflow: TextOverflow.ellipsis,
  );
}
