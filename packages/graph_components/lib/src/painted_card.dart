import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_ui/graph_ui.dart';
import 'component_spec.dart';
import 'graph_node_card.dart';
import 'palette.dart';

/// Static presentation of a custom field. Its live widget keeps owning actions.
abstract interface class GraphCardPaintValue {
  String get graphPaintText;
  IconData? get graphPaintIcon;
  double? get graphPaintProgress;
  Color? get graphPaintColor;
  Future<void> Function()? get graphPaintTap;
}

typedef _Value = ({
  bool chip,
  String text,
  IconData? icon,
  double? progress,
  Color? color,
});

List<_Value>? _values(Widget? widget) {
  if (widget == null) return [];
  if (widget is GraphCardPaintValue) {
    final value = widget as GraphCardPaintValue;
    return [
      (
        text: value.graphPaintText,
        chip: false,
        icon: value.graphPaintIcon,
        progress: value.graphPaintProgress,
        color: value.graphPaintColor,
      ),
    ];
  }
  if (widget is GraphNodeMetaChip) {
    return [
      (
        text: widget.label,
        chip: true,
        icon: widget.icon,
        progress: null,
        color: widget.accent,
      ),
    ];
  }
  if (widget is Text && widget.data != null) {
    return [
      (
        text: widget.data!,
        chip: false,
        icon: null,
        progress: null,
        color: widget.style?.color,
      ),
    ];
  }
  if (widget is Expanded) return _values(widget.child);
  if (widget is Row) {
    final result = <_Value>[];
    for (final child in widget.children) {
      final values = _values(child);
      if (values == null) return null;
      result.addAll(values);
    }
    return result;
  }
  return null; // Unregistered custom content keeps its original widget.
}

CustomPainter? paintGraphCard(
  BuildContext context,
  GraphNodeData node,
  GraphNodeInteraction state,
  GraphNodeComponentSpec spec,
) {
  final details = _values(
    state.showDetails ? spec.details?.call(context, node, state) : null,
  );
  final badge = _values(
    state.showDetails ? spec.badge?.call(context, node) : null,
  );
  final leading = spec.leading?.call(context, node, state);
  final leadingValues = _values(leading);
  if (details == null || badge == null || leadingValues == null) return null;
  return GraphCardPainter._(
    node,
    state,
    spec,
    GraphComponentPalette.of(context),
    DefaultTextStyle.of(context).style,
    Theme.of(context).checkboxTheme,
    badge.isNotEmpty && details.isEmpty,
    spec.labelFor(context),
    [
      ...details,
      ...badge,
      if (state.showDetails && spec.details == null && node.subtitle.isNotEmpty)
        (
          text: node.subtitle,
          icon: null,
          progress: null,
          color: null,
          chip: false,
        ),
    ],
    leadingValues.isEmpty ? null : leadingValues.first,
    Directionality.of(context),
    MediaQuery.textScalerOf(context),
    Localizations.maybeLocaleOf(context),
    MediaQuery.boldTextOf(context),
    GraphUiLabel.addChild.text(context),
    (state.collapsed ? GraphUiLabel.expand : GraphUiLabel.collapse).text(
      context,
    ),
    leading is GraphCardPaintValue
        ? (leading as GraphCardPaintValue).graphPaintTap
        : null,
    context,
  );
}

class GraphCardPainter extends CustomPainter with ChangeNotifier {
  GraphCardPainter._(
    this.node,
    this.state,
    this.spec,
    this.palette,
    this._style,
    this._checkbox,
    this._badgeOnly,
    this.label,
    this._footer,
    this._leading,
    this.direction,
    this.scaler,
    this.locale,
    this.bold,
    this.addLabel,
    this.collapseLabel,
    this.leadingTap,
    this.context,
  );
  final GraphNodeData node;
  final GraphNodeInteraction state;
  final GraphNodeComponentSpec spec;
  final GraphComponentPalette palette;
  final TextStyle _style;
  final CheckboxThemeData _checkbox;
  final bool _badgeOnly;
  final String label;
  final List<_Value> _footer;
  final _Value? _leading;
  final TextDirection direction;
  final TextScaler scaler;
  final Locale? locale;
  final bool bold;
  final String addLabel, collapseLabel;
  final Future<void> Function()? leadingTap;
  final BuildContext context;

  /// Updated by the shared scene ticker. Null draws the stored value directly.
  double? checkProgress;
  bool _pending = false;
  Future<void> _toggle() async {
    if (_pending || leadingTap == null) return;
    _pending = true;
    try {
      await leadingTap!();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(GraphUiLabel.actionError.text(context))),
        );
      }
    } finally {
      _pending = false;
    }
  }

  final _texts = <Object, TextPainter>{};

  Color get accent => graphColor(node.color, fallback: state.accent);

  TextPainter _layout(
    String text,
    double width,
    double font,
    Color color, {
    int lines = 1,
    bool strong = false,
    bool chip = false,
    double? spacing,
    TextAlign align = TextAlign.start,
    IconData? icon,
  }) {
    final key = (
      text,
      width,
      font,
      color,
      lines,
      strong,
      align,
      icon,
      spacing,
      chip,
    );
    return _texts.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: (icon == null ? _style : const TextStyle()).copyWith(
            fontSize: font,
            letterSpacing: spacing,
            color: color,
            height: icon != null
                ? 1
                : chip || font == 9
                ? 1.2
                : 1.15,
            fontWeight: strong || bold
                ? FontWeight.w700
                : chip
                ? FontWeight.w600
                : FontWeight.w400,
            fontFamily: icon?.fontFamily,
            package: icon?.fontPackage,
            fontFamilyFallback: icon?.fontFamilyFallback,
          ),
        ),
        textDirection: direction,
        textAlign: align,
        textScaler: icon == null ? scaler : TextScaler.noScaling,
        locale: locale,
        maxLines: lines,
        ellipsis: '…',
      )..layout(minWidth: width.isFinite ? width : 0, maxWidth: width),
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Rect box,
    double font,
    Color color, {
    int lines = 1,
    bool strong = false,
    double? spacing,
    TextAlign align = TextAlign.start,
    IconData? icon,
  }) {
    if (box.width <= 0 || box.height <= 0 || text.isEmpty) return;
    final painter = _layout(
      text,
      box.width,
      font,
      color,
      lines: lines,
      strong: strong,
      spacing: spacing,
      align: align,
      icon: icon,
    );
    canvas.save();
    canvas.clipRect(box);
    painter.paint(
      canvas,
      Offset(
        box.left,
        box.top + math.max(0, (box.height - painter.height) / 2),
      ),
    );
    canvas.restore();
  }

  void _icon(Canvas canvas, IconData icon, Rect box, Color color) => _text(
    canvas,
    String.fromCharCode(icon.codePoint),
    box,
    box.height,
    color,
    icon: icon,
    align: TextAlign.center,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(spec.round ? size.width / 2 : 13),
    );
    canvas.drawRRect(shape, Paint()..color = palette.surfaceContainer);
    canvas.drawRRect(
      shape.deflate(.6),
      Paint()
        ..color = accent.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    if (!spec.round) {
      Border(left: BorderSide(color: accent, width: 4)).paint(
        canvas,
        bounds.deflate(1.2),
        borderRadius: BorderRadius.circular(12),
      );
    }
    _content(canvas, bounds.deflate(1.2), interactive: false);
    _passiveControls(canvas, size);
  }

  void _content(Canvas canvas, Rect inner, {required bool interactive}) {
    final area = Rect.fromLTRB(
      inner.left + (spec.round ? 12 : 9),
      inner.top + (spec.round ? 10 : 8),
      inner.right - (spec.round ? 12 : 9),
      inner.bottom - (spec.round ? 10 : 8),
    );
    if (area.isEmpty) return;
    if (interactive && spec.round) {
      _roundContent(canvas, area);
      return;
    }
    final labelHeight = scaler.scale(9) * 1.2;
    final footerHeight = math.max(18.0, scaler.scale(10) * 1.2 + 6);
    final showFooter =
        _footer.isNotEmpty &&
        area.height >= footerHeight + scaler.scale(13) * 2.4 + 4 &&
        area.width >= 42;
    var title = area;
    if (!spec.round &&
        state.showLabels &&
        area.height >=
            labelHeight +
                scaler.scale(13) * 2.4 +
                4 +
                (showFooter ? footerHeight + 4 : 0)) {
      _text(
        canvas,
        label,
        Rect.fromLTWH(area.left, area.top, area.width, labelHeight),
        9,
        accent,
        strong: true,
        spacing: interactive ? .8 : null,
      );
      title = Rect.fromLTRB(
        area.left,
        area.top + labelHeight + 4,
        area.right,
        area.bottom,
      );
    }
    if (showFooter) {
      title = Rect.fromLTRB(
        title.left,
        title.top,
        title.right,
        area.bottom - footerHeight - 4,
      );
    }
    if (spec.round) {
      if (area.height >= 74 && area.width >= 42) {
        final icon = Rect.fromCenter(
          center: Offset(area.center.dx, title.top + 21),
          width: 42,
          height: 42,
        );
        canvas.drawOval(icon, Paint()..color = accent.withValues(alpha: .18));
        _icon(
          canvas,
          spec.icon,
          Rect.fromCenter(center: icon.center, width: 22, height: 22),
          accent,
        );
        title = Rect.fromLTRB(
          title.left,
          icon.bottom + 5,
          title.right,
          title.bottom,
        );
      }
    } else if (area.width >= 52) {
      final glyph = Rect.fromCenter(
        center: Offset(
          title.left + (interactive && _leading == null ? 9 : 12),
          title.center.dy,
        ),
        width: 18,
        height: 18,
      );
      if (interactive && leadingTap != null) {
        _paintCheck(canvas, glyph);
      } else {
        _icon(
          canvas,
          _leading?.icon ?? spec.icon,
          glyph,
          _leading?.color ?? accent,
        );
      }
      title = Rect.fromLTRB(
        title.left + (_leading == null ? 24 : 30),
        title.top,
        title.right,
        title.bottom,
      );
    }
    if (state.showLabels) {
      final lines =
          (title.height / (scaler.scale(13) * (interactive ? 1.15 : 1.2)))
              .floor()
              .clamp(1, 4);
      _text(
        canvas,
        node.title,
        title,
        13,
        palette.onSurface,
        lines: lines,
        strong: true,
        align: spec.round ? TextAlign.center : TextAlign.start,
      );
    }
    if (showFooter) {
      final gap = interactive ? 4.0 : 0.0;
      final width = (area.width + gap) / _footer.length;
      for (var i = 0; i < _footer.length; i++) {
        final value = _footer[i];
        var box = Rect.fromLTWH(
          area.left + i * width,
          area.bottom - footerHeight,
          math.max(0, width - 4),
          footerHeight,
        );
        final color = value.color ?? palette.onSurfaceVariant;
        if (interactive && value.chip) {
          if (_badgeOnly) {
            box = Rect.fromLTRB(
              box.left + (box.width + 20) / 5,
              box.top,
              box.right,
              box.bottom,
            );
          }
          _chip(canvas, value, box, color);
          continue;
        }
        if (value.progress case final progress?) {
          final label = _layout(
            value.text,
            double.infinity,
            10,
            palette.onSurfaceVariant,
          );
          final bar = Rect.fromLTWH(
            box.left,
            box.center.dy - 2.5,
            interactive
                ? math.max(
                    0,
                    box.width - 6 - math.min(label.width, box.width / 2),
                  )
                : box.width * .45,
            5,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(bar, const Radius.circular(3)),
            Paint()..color = palette.surfaceContainerHigh,
          );
          final fill = Rect.fromLTWH(
            direction == TextDirection.rtl
                ? bar.right - bar.width * progress
                : bar.left,
            bar.top,
            bar.width * progress,
            5,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(fill, const Radius.circular(3)),
            Paint()..color = color,
          );
          box = Rect.fromLTRB(
            bar.right + (interactive ? 6 : 4),
            box.top,
            box.right,
            box.bottom,
          );
          if (interactive) {
            _fit(canvas, label, box);
            continue;
          }
        } else if (value.icon case final icon?) {
          _icon(
            canvas,
            icon,
            Rect.fromLTWH(box.left, box.center.dy - 5.5, 11, 11),
            color,
          );
          box = Rect.fromLTRB(box.left + 15, box.top, box.right, box.bottom);
        }
        _text(canvas, value.text, box, 10, color);
      }
    }
  }

  void _fit(Canvas canvas, TextPainter text, Rect box, {bool center = false}) {
    if (box.isEmpty || text.size.isEmpty) return;
    final scale = math.min(
      1.0,
      math.min(box.width / text.width, box.height / text.height),
    );
    canvas.save();
    canvas.translate(
      center ? box.center.dx - scale * text.width / 2 : box.left,
      box.center.dy - scale * text.height / 2,
    );
    canvas.scale(scale);
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _chip(Canvas canvas, _Value value, Rect box, Color color) {
    if (box.width <= 12) return;
    final text = _layout(value.text, double.infinity, 10, color, chip: true);
    final pad = value.color == null ? 5.0 : 6.0;
    final iconWidth = value.icon == null ? 0.0 : 15.0;
    final contentWidth = text.width + iconWidth;
    final factor = math.min(
      1.0,
      math.min(
        (box.width - pad * 2) / contentWidth,
        (box.height - 2 * (pad - 3)) / text.height,
      ),
    );
    final chip = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        box.left,
        box.center.dy - text.height * factor / 2 - (pad - 3),
        contentWidth * factor + pad * 2,
        text.height * factor + (pad - 3) * 2,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      chip,
      Paint()
        ..color =
            value.color?.withValues(alpha: .18) ?? palette.surfaceContainerHigh,
    );
    if (value.color != null) {
      canvas.drawRRect(
        chip.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color.withValues(alpha: .45),
      );
    }
    canvas.save();
    canvas.translate(box.left + pad, box.center.dy);
    canvas.scale(factor);
    if (value.icon case final icon?) {
      _icon(canvas, icon, const Rect.fromLTWH(0, -5.5, 11, 11), color);
    }
    text.paint(canvas, Offset(iconWidth, -text.height / 2));
    canvas.restore();
  }

  void _roundContent(Canvas canvas, Rect area) {
    final showIcon = area.height >= 74 && area.width >= 42;
    final details = area.height >= 86 ? _footer.firstOrNull : null;
    final fixedHeight = (showIcon ? 47.0 : 0.0) + (details == null ? 0 : 19);
    final available = area.height - fixedHeight;
    final title = state.showLabels
        ? _layout(
            node.title,
            area.width,
            13,
            palette.onSurface,
            align: TextAlign.center,
            strong: true,
            lines: (available / (scaler.scale(13) * 1.15)).floor().clamp(1, 4),
          )
        : null;
    final height = math.min(available, title?.height ?? 0.0);
    var top = area.center.dy - (fixedHeight + height) / 2;
    if (showIcon) {
      _button(
        canvas,
        Rect.fromLTWH(area.center.dx - 21, top, 42, 42),
        accent.withValues(alpha: .18),
        spec.icon,
        22,
        accent,
        border: accent.withValues(alpha: .6),
      );
      top += 47;
    }
    if (title != null) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(area.left, top, area.width, height));
      title.paint(canvas, Offset(area.left, top));
      canvas.restore();
      top += height;
    }
    if (details != null) {
      _fit(
        canvas,
        _layout(
          details.text,
          double.infinity,
          11,
          details.color ?? palette.onSurfaceVariant,
        ),
        Rect.fromLTWH(area.left, top + 3, area.width, 16),
        center: true,
      );
    }
  }

  void _paintCheck(Canvas canvas, Rect box) {
    final checked = node.attributes['taskStatus'] == 'done';
    final progress = (checkProgress ?? (checked ? 1.0 : 0.0)).clamp(0.0, 1.0);
    final shape =
        _checkbox.shape ??
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(2));
    if (progress > 0) {
      final fill =
          _checkbox.fillColor?.resolve({WidgetState.selected}) ?? accent;
      canvas.drawPath(
        shape.getOuterPath(box),
        Paint()..color = fill.withValues(alpha: fill.a * progress),
      );
      final start = Offset(box.left + 3, box.top + 9);
      final middle = Offset(box.left + 7, box.top + 13);
      final end = Offset(box.left + 15, box.top + 5);
      final path = Path()..moveTo(start.dx, start.dy);
      final amount = ((progress - .25) / .75).clamp(0.0, 1.0);
      if (amount <= 1 / 3) {
        final tip = Offset.lerp(start, middle, amount * 3)!;
        path.lineTo(tip.dx, tip.dy);
      } else {
        final tip = Offset.lerp(middle, end, (amount - 1 / 3) * 1.5)!;
        path
          ..lineTo(middle.dx, middle.dy)
          ..lineTo(tip.dx, tip.dy);
      }
      if (amount > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = palette.surfaceDim,
        );
      }
    }
    if (progress < 1) {
      final side = _checkbox.side ?? BorderSide(color: accent, width: 1.5);
      shape
          .copyWith(
            side: side.copyWith(
              color: side.color.withValues(
                alpha: side.color.a * (1 - progress),
              ),
            ),
          )
          .paint(canvas, box);
    }
  }

  void _passiveControls(Canvas canvas, Size size) {
    if (state.addChild != null || state.startConnection != null) {
      final center = Offset(size.width - 7, size.height / 2);
      canvas.drawCircle(center, 16, Paint()..color = accent);
      _icon(
        canvas,
        Icons.add,
        Rect.fromCenter(center: center, width: 17, height: 17),
        palette.surfaceDim,
      );
    }
    if (state.hasChildren || state.collapsed) {
      final center = Offset(size.width / 2, size.height - 1);
      canvas.drawCircle(
        center,
        11,
        Paint()..color = palette.surfaceContainerHigh,
      );
      _icon(
        canvas,
        state.collapsed ? Icons.chevron_right : Icons.expand_more,
        Rect.fromCenter(center: center, width: 14, height: 14),
        accent,
      );
    }
  }

  Rect? get plusBounds =>
      state.addChild == null && state.startConnection == null
      ? null
      : Rect.fromCenter(
          center: Offset(
            state.size.width - (state.startConnection == null ? 1 : 7),
            state.size.height / 2,
          ),
          width: 32,
          height: 32,
        );
  Rect get _foldBounds =>
      Rect.fromLTWH(state.size.width / 2 - 11, state.size.height - 10, 22, 22);
  Rect? get removeBounds => state.remove == null
      ? null
      : Rect.fromLTWH(state.size.width - 13, -9, 22, 22);
  static const _disconnect = Rect.fromLTWH(0, 0, 24, 24);

  void _button(
    Canvas canvas,
    Rect box,
    Color color,
    IconData icon,
    double iconSize,
    Color foreground, {
    Color? border,
    double width = 1,
    BoxShadow? shadow,
  }) {
    if (shadow != null) {
      canvas.drawOval(box.shift(shadow.offset), shadow.toPaint());
    }
    canvas.drawOval(box, Paint()..color = color);
    if (border != null) {
      canvas.drawOval(
        box.deflate(width / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = border,
      );
    }
    _icon(
      canvas,
      icon,
      Rect.fromCenter(center: box.center, width: iconSize, height: iconSize),
      foreground,
    );
  }

  void paintInteractive(
    Canvas canvas,
    Size size, {
    required double hover,
    required double hoverScale,
    required double selection,
    required double plusHover,
    required double plusScale,
    required double collapse,
    required bool hovered,
  }) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.translate(bounds.center.dx, bounds.center.dy);
    canvas.scale(hoverScale);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    paintGraphNodeSurface(
      canvas,
      size,
      surface: palette.surfaceContainer,
      highlighted: palette.surfaceBright,
      accent: accent,
      round: spec.round,
      detailed: true,
      hover: hover,
      selection: selection,
    );
    _content(
      canvas,
      bounds.deflate(state.selected ? 1.6 : 1.2),
      interactive: true,
    );
    canvas.restore();
    if (state.selected && state.disconnect != null) {
      _button(
        canvas,
        _disconnect,
        palette.surfaceBright,
        Icons.link_off,
        15,
        accent,
      );
    }
    if (hovered && removeBounds != null) {
      _button(
        canvas,
        removeBounds!,
        palette.surfaceBright,
        Icons.close,
        12,
        palette.onSurfaceVariant,
        border: palette.borderGlass,
      );
    }
    if (plusBounds case final box?) {
      canvas.save();
      canvas.translate(box.center.dx, box.center.dy);
      canvas.scale(plusScale);
      _button(
        canvas,
        box.shift(-box.center),
        Color.lerp(accent, Colors.white, .18 * plusHover)!,
        Icons.add,
        17,
        palette.foregroundOnAccent(
          Color.lerp(accent, Colors.white, .18 * plusHover)!,
        ),
        border: palette.surfaceDim,
        width: 3,
        shadow: const BoxShadow(
          color: Color(0x66000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      );
      canvas.restore();
    }
    if (state.hasChildren || state.collapsed) {
      _button(
        canvas,
        _foldBounds,
        Color.lerp(palette.surfaceContainerHigh, state.accent, collapse)!,
        state.collapsed ? Icons.chevron_right : Icons.expand_more,
        14,
        state.collapsed
            ? palette.foregroundOnAccent(state.accent)
            : palette.onSurface,
        border: palette.surfaceContainer,
        width: 2.5,
        shadow: const BoxShadow(
          color: Colors.black12,
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      );
    }
    if (state.collapsed && state.hiddenCount > 0) {
      final text = '+${state.hiddenCount}';
      final box = Rect.fromLTWH(
        size.width / 2 + 16,
        size.height - 9,
        16 + text.length * scaler.scale(7),
        scaler.scale(12) + 6,
      );
      final badge = RRect.fromRectAndRadius(box, const Radius.circular(9));
      canvas.drawRRect(badge, Paint()..color = palette.surface);
      canvas.drawRRect(
        badge.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = state.accent.withValues(alpha: .55),
      );
      _text(
        canvas,
        text,
        box,
        10,
        state.accent,
        strong: true,
        align: TextAlign.center,
      );
    }
  }

  @override
  bool shouldRepaint(GraphCardPainter old) => true;

  List<CustomPainterSemantics> get interactiveRegions =>
      _regions(state.size, interactive: true);

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => _regions(size, interactive: false);

  List<CustomPainterSemantics> _regions(
    Size size, {
    required bool interactive,
  }) => [
    CustomPainterSemantics(
      rect: Offset.zero & size,
      properties: SemanticsProperties(
        label: node.title,
        selected: interactive ? state.selected : null,
        textDirection: direction,
        onTap: state.select,
        onLongPress: state.edit,
      ),
    ),
    for (final value in _footer)
      CustomPainterSemantics(
        rect: Rect.fromLTWH(
          10,
          math.max(0, size.height - 30),
          math.max(0, size.width - 20),
          math.min(30, size.height),
        ),
        properties: SemanticsProperties(
          label: value.text,
          value: value.progress == null
              ? null
              : '${(value.progress! * 100).round()}%',
          textDirection: direction,
        ),
      ),
    if (interactive && state.selected && state.disconnect != null)
      CustomPainterSemantics(
        rect: _disconnect,
        properties: SemanticsProperties(
          label: GraphUiLabel.disconnect.text(context),
          button: true,
          textDirection: direction,
          onTap: state.disconnect,
        ),
      ),
    if (interactive && removeBounds != null)
      CustomPainterSemantics(
        rect: removeBounds!,
        properties: SemanticsProperties(
          label: GraphUiLabel.delete.text(context),
          button: true,
          textDirection: direction,
          onTap: state.remove,
        ),
      ),
    if (state.addChild != null ||
        (interactive && state.startConnection != null))
      CustomPainterSemantics(
        rect: interactive
            ? plusBounds!
            : Rect.fromLTWH(size.width - 23, size.height / 2 - 16, 23, 32),
        properties: SemanticsProperties(
          label: interactive && state.startConnection != null
              ? (state.addChild == null
                        ? GraphUiLabel.dragLink
                        : GraphUiLabel.addOrLink)
                    .text(context)
              : addLabel,
          button: true,
          textDirection: direction,
          onTap: state.addChild,
        ),
      ),
    if (state.hasChildren || state.collapsed)
      CustomPainterSemantics(
        rect: interactive
            ? _foldBounds
            : Rect.fromLTWH(size.width / 2 - 11, size.height - 12, 22, 12),
        properties: SemanticsProperties(
          label: collapseLabel,
          button: true,
          textDirection: direction,
          onTap: state.toggleCollapse,
        ),
      ),
    if (leadingTap != null)
      CustomPainterSemantics(
        rect: Rect.fromLTWH(10, size.height / 2 - 14, 28, 28),
        properties: SemanticsProperties(
          label: node.title,
          checked: node.attributes['taskStatus'] == 'done',
          textDirection: direction,
          onTap: _toggle,
        ),
      ),
  ];

  @override
  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    super.dispose();
  }
}
