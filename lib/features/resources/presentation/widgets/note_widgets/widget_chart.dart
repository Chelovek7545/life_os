import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'note_widget.dart';

String _number(num value) {
  if (value == 0) return '0';
  if (value.abs() < .0000000001) return value.toStringAsExponential(2);
  return value.toStringAsFixed(10).replaceFirst(RegExp(r'\.?0+$'), '');
}

String _name(BuildContext context, Object key) => switch (key) {
  true => context.l10n.syncYes,
  false => context.l10n.syncNo,
  '' => context.l10n.noteWidgetBlank,
  num() => _number(key),
  _ => key.toString(),
};

class WidgetChart extends StatelessWidget {
  const WidgetChart({super.key, required this.chart, required this.accent});
  final NoteChart chart;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.colors.borderGlass),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Text(
          chart.label,
          style: context.typography.bodyMd.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (chart.points.isEmpty)
          Text(context.l10n.noteWidgetNoData, style: context.typography.bodySm)
        else
          switch (chart.kind) {
            NoteChartKind.line => _Line(points: chart.points, accent: accent),
            NoteChartKind.bar => _Bars(points: chart.points, accent: accent),
            NoteChartKind.pie ||
            NoteChartKind.donut => _Shares(chart: chart, accent: accent),
          },
      ],
    ),
  );
}

class _Bars extends StatefulWidget {
  const _Bars({required this.points, required this.accent});
  final List<NotePoint> points;
  final Color accent;

  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> {
  int shown = 8;

  @override
  Widget build(BuildContext context) {
    final values = widget.points.map((p) => p.value.toDouble());
    final low = math.min(0.0, values.reduce(math.min));
    final high = math.max(0.0, values.reduce(math.max));
    final span = high == low ? 1.0 : high - low;
    final zero = -low / span;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final p in widget.points.take(shown))
          Column(
            spacing: 5,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _name(context, p.key),
                      style: context.typography.bodySm,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _number(p.value),
                      textAlign: TextAlign.end,
                      style: context.typography.bodyMd,
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (_, constraints) {
                  final w = constraints.maxWidth;
                  return SizedBox(
                    height: 10,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: context.colors.borderGlass,
                            ),
                          ),
                        ),
                        Positioned(
                          left: (zero + math.min(0.0, p.value / span)) * w,
                          width: p.value.abs() / span * w,
                          top: 1,
                          bottom: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: p.value < 0
                                  ? context.colors.tertiary
                                  : widget.accent,
                            ),
                          ),
                        ),
                        if (low < 0 && high > 0)
                          Positioned(
                            left: zero * w,
                            width: 1,
                            top: 0,
                            bottom: 0,
                            child: ColoredBox(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        if (shown < widget.points.length)
          TextButton(
            onPressed: () => setState(() => shown += 8),
            child: Text(context.l10n.noteWidgetMore),
          ),
      ],
    );
  }
}

class _Shares extends StatelessWidget {
  const _Shares({required this.chart, required this.accent});
  final NoteChart chart;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final points = chart.points.where((p) => p.value != 0).toList();
    if (points.isEmpty || points.any((p) => p.value < 0)) {
      return Text(context.l10n.noteWidgetInvalidShares);
    }
    final total = points.fold<num>(0, (sum, p) => sum + p.value);
    final slices = points.length <= 8
        ? points
        : <NotePoint>[
            ...points.take(7),
            (
              key: context.l10n.noteWidgetOtherGroups,
              value: points.skip(7).fold<num>(0, (s, p) => s + p.value),
            ),
          ];
    final palette = [
      accent,
      const Color(0xffe6a14a),
      const Color(0xff7299e5),
      const Color(0xffe47598),
      const Color(0xff59bfb2),
      const Color(0xffaf86df),
      const Color(0xffb6c957),
      const Color(0xff94a0b0),
    ];
    final ring = chart.kind == NoteChartKind.donut;
    return Column(
      spacing: 8,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 156),
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(
                painter: _Slices(
                  [for (final p in slices) p.value / total],
                  palette,
                  ring,
                ),
                child: ring
                    ? Center(
                        child: FractionallySizedBox(
                          widthFactor: .53,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _number(total),
                              style: context.typography.bodyMd,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
        for (final (i, p) in slices.indexed)
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette[i],
                ),
                child: const SizedBox.square(dimension: 10),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _name(context, p.key),
                  style: context.typography.bodySm,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_number(p.value)} · ${_number((p.value / total * 1000).round() / 10)}%',
                  style: context.typography.bodySm,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Slices extends CustomPainter {
  _Slices(this.fractions, this.palette, this.ring);
  final List<double> fractions;
  final List<Color> palette;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    final width = ring ? size.width * .185 : 0.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = ring ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = width;
    var angle = -math.pi / 2;
    for (final (i, f) in fractions.indexed) {
      final sweep = f * math.pi * 2;
      canvas.drawArc(rect, angle, sweep, !ring, paint..color = palette[i]);
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_Slices oldDelegate) =>
      oldDelegate.fractions != fractions ||
      oldDelegate.palette != palette ||
      oldDelegate.ring != ring;
}

class _Line extends StatefulWidget {
  const _Line({required this.points, required this.accent});
  final List<NotePoint> points;
  final Color accent;

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> {
  Object? selected;

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final index = points.indexWhere((p) => p.key == selected);
    final current = index < 0 ? points.length - 1 : index;
    final values = points.map((p) => p.value.toDouble()).toList();
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    void select(int i) => setState(() => selected = points[i].key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: current > 0 ? () => select(current - 1) : null,
              tooltip: context.l10n.noteWidgetPreviousPoint,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_name(context, points[current].key)} · ${_number(points[current].value)}',
                textAlign: TextAlign.center,
                style: context.typography.bodyMd.copyWith(color: widget.accent),
              ),
            ),
            IconButton(
              onPressed: current < points.length - 1
                  ? () => select(current + 1)
                  : null,
              tooltip: context.l10n.noteWidgetNextPoint,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (low != high) Text(_number(high), style: context.typography.bodySm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: LayoutBuilder(
            builder: (_, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => select(
                (details.localPosition.dx /
                        math.max(1.0, constraints.maxWidth) *
                        (points.length - 1))
                    .round()
                    .clamp(0, points.length - 1),
              ),
              child: CustomPaint(
                size: Size(constraints.maxWidth, 120),
                painter: _Trend(
                  context.colors,
                  values,
                  low,
                  high,
                  current,
                  widget.accent,
                ),
              ),
            ),
          ),
        ),
        if (low != high) Text(_number(low), style: context.typography.bodySm),
        if (points.length > 1)
          Row(
            children: [
              Expanded(
                child: Text(
                  _name(context, points.first.key),
                  style: context.typography.bodySm,
                ),
              ),
              Expanded(
                child: Text(
                  _name(context, points.last.key),
                  style: context.typography.bodySm,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Trend extends CustomPainter {
  final AppPalette colors;

  _Trend(
    this.colors,
    this.values,
    this.low,
    this.high,
    this.current,
    this.accent,
  );
  final List<double> values;
  final double low, high;
  final int current;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = colors.borderGlass
      ..strokeWidth = 1;
    double y(double v) =>
        low == high ? size.height / 2 : (high - v) / (high - low) * size.height;
    for (final dy in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), grid);
    }
    if (low < 0 && high > 0) {
      canvas.drawLine(
        Offset(0, y(0)),
        Offset(size.width, y(0)),
        grid..color = colors.onSurfaceVariant,
      );
    }
    final positions = [
      for (final (i, v) in values.indexed)
        Offset(
          values.length == 1
              ? size.width / 2
              : size.width * i / (values.length - 1),
          y(v),
        ),
    ];
    final paint = Paint()
      ..color = accent
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.5;
    final path = Path()..addPolygon(positions, false);
    canvas.drawPath(path, paint..style = PaintingStyle.stroke);
    paint.style = PaintingStyle.fill;
    if (positions.length <= 24) {
      for (final point in positions) {
        canvas.drawCircle(point, 3, paint);
      }
    }
    canvas.drawCircle(positions[current], 6, paint);
    canvas.drawCircle(
      positions[current],
      3,
      paint..color = colors.surfaceContainer,
    );
  }

  @override
  bool shouldRepaint(_Trend oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.values != values ||
      oldDelegate.current != current ||
      oldDelegate.accent != accent;
}
