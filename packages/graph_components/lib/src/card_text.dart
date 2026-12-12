import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Text API for card content, backed by a single render object. Titles select
/// their line budget during layout without an intermediate LayoutBuilder.
class CardText extends Text {
  const CardText(
    super.data, {
    super.key,
    super.style,
    super.textAlign,
    super.maxLines,
    this.fitLines = false,
  });

  final bool fitLines;

  @override
  Widget build(BuildContext context) {
    final inherited = DefaultTextStyle.of(context).style;
    final effective = inherited.merge(style);
    return _CardTextBox(
      text: data!,
      style: MediaQuery.boldTextOf(context)
          ? effective.copyWith(fontWeight: FontWeight.bold)
          : effective,
      direction: Directionality.of(context),
      scaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      alignment: textAlign ?? TextAlign.start,
      lines: maxLines ?? 1,
      fitLines: fitLines,
    );
  }
}

/// Decorative glyphs use the same cached text renderer as card titles.
class CardIcon extends Icon {
  const CardIcon(super.icon, {super.key, super.size, super.color});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final extent = size ?? theme.size ?? 24;
    final glyph = icon!;
    final direction = Directionality.of(context);
    final text = _CardTextBox(
      text: String.fromCharCode(glyph.codePoint),
      style: TextStyle(
        fontFamily: glyph.fontFamily,
        package: glyph.fontPackage,
        fontFamilyFallback: glyph.fontFamilyFallback,
        fontSize: extent,
        height: 1,
        color: color ?? theme.color,
      ),
      direction: direction,
      scaler: TextScaler.noScaling,
      locale: Localizations.maybeLocaleOf(context),
      alignment: TextAlign.center,
      lines: 1,
      fitLines: false,
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: extent,
        child: glyph.matchTextDirection && direction == TextDirection.rtl
            ? Transform.flip(flipX: true, child: text)
            : text,
      ),
    );
  }
}

class _CardTextBox extends LeafRenderObjectWidget {
  const _CardTextBox({
    required this.text,
    required this.style,
    required this.direction,
    required this.scaler,
    required this.locale,
    required this.alignment,
    required this.lines,
    required this.fitLines,
  });
  final String text;
  final TextStyle style;
  final TextDirection direction;
  final TextScaler scaler;
  final Locale? locale;
  final TextAlign alignment;
  final int lines;
  final bool fitLines;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCardText(this);

  @override
  void updateRenderObject(BuildContext context, _RenderCardText renderObject) {
    renderObject.configuration = this;
  }
}

class _RenderCardText extends RenderBox {
  _RenderCardText(this._configuration);
  _CardTextBox _configuration;
  final _text = TextPainter();
  BoxConstraints? _laidOut;

  set configuration(_CardTextBox value) {
    final old = _configuration;
    _configuration = value;
    if (old.text == value.text &&
        old.style == value.style &&
        old.direction == value.direction &&
        old.scaler == value.scaler &&
        old.locale == value.locale &&
        old.alignment == value.alignment &&
        old.lines == value.lines &&
        old.fitLines == value.fitLines) {
      return;
    }
    _laidOut = null;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  Size _layoutText(BoxConstraints constraints) {
    if (_laidOut != constraints) {
      final config = _configuration;
      final lineHeight =
          config.scaler.scale(config.style.fontSize ?? 14) *
          (config.style.height ?? 1.2);
      final lines = config.fitLines && constraints.hasBoundedHeight
          ? math
                .max(1, (constraints.maxHeight / lineHeight).floor())
                .clamp(1, config.lines)
          : config.lines;
      _text
        ..text = TextSpan(text: config.text, style: config.style)
        ..textDirection = config.direction
        ..textScaler = config.scaler
        ..locale = config.locale
        ..textAlign = config.alignment
        ..maxLines = lines
        ..ellipsis = '…'
        ..layout(
          minWidth: constraints.minWidth,
          maxWidth: constraints.maxWidth,
        );
      _laidOut = constraints;
    }
    return constraints.constrain(_text.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layoutText(constraints);

  @override
  void performLayout() {
    size = _layoutText(constraints);
  }

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) {
    _layoutText(constraints);
    return _text.computeDistanceToActualBaseline(baseline);
  }

  @override
  double computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    _layoutText(constraints);
    return _text.computeDistanceToActualBaseline(baseline);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    // A dry layout query can have used different constraints.
    _layoutText(constraints);
    final canvas = context.canvas;
    canvas.save();
    canvas.clipRect(offset & size);
    _text.paint(canvas, offset);
    canvas.restore();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _configuration.text
      ..textDirection = _configuration.direction;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }
}
