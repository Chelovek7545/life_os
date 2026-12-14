import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/l10n.dart';

const _fieldPadding = EdgeInsets.all(16);
const _sourceStyle = TextStyle(
  fontFamily: 'JetBrainsMono',
  fontSize: 16,
  fontWeight: FontWeight.w400,
  letterSpacing: 0,
  wordSpacing: 0,
  height: 1.9,
  color: AppColors.onSurface,
);
final _sourceStrut = StrutStyle.fromTextStyle(
  _sourceStyle,
  forceStrutHeight: true,
);

class MarkdownSourceController extends TextEditingController {
  MarkdownSourceController({super.text});

  final _undo = <TextEditingValue>[];
  final _redo = <TextEditingValue>[];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  @override
  set value(TextEditingValue next) {
    final previous = super.value;
    if (previous.text != next.text) {
      _undo.add(previous.copyWith(composing: TextRange.empty));
      if (_undo.length > 100) _undo.removeAt(0);
      _redo.clear();
    }
    super.value = next;
  }

  void undo() {
    if (!canUndo) return;
    _redo.add(value.copyWith(composing: TextRange.empty));
    super.value = _undo.removeLast();
  }

  void redo() {
    if (!canRedo) return;
    _undo.add(value.copyWith(composing: TextRange.empty));
    super.value = _redo.removeLast();
  }

  static final _markers = RegExp(
    r'^ {0,3}(?:#{1,6}(?=[ \t]|$)|>|[-+*](?:[ \t]+\[[ xX]\])?(?=[ \t]|$)|\d+[.)](?=[ \t]|$))',
    multiLine: true,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in _markers.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(end, match.start)));
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(color: AppColors.primary),
        ),
      );
      end = match.end;
    }
    return TextSpan(
      style: style,
      children: [
        ...spans,
        TextSpan(text: text.substring(end)),
      ],
    );
  }
}

class MarkdownSourceField extends StatefulWidget {
  const MarkdownSourceField({
    super.key,
    required this.controller,
    required this.scrollController,
    required this.focus,
    required this.enabled,
    required this.onChanged,
  });

  final MarkdownSourceController controller;
  final ScrollController scrollController;
  final FocusNode focus;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<MarkdownSourceField> createState() => _MarkdownSourceFieldState();
}

class _MarkdownSourceFieldState extends State<MarkdownSourceField> {
  ScrollController get _scroll => widget.scrollController;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final gutterWidth = (scaler.scale(12) * 2.6 + 13).clamp(48.0, 112.0);
    return ClipRect(
      child: CustomPaint(
        painter: _LineGutter(
          controller: widget.controller,
          focus: widget.focus,
          scroll: _scroll,
          scaler: scaler,
          gutterWidth: gutterWidth,
          textDirection: Directionality.of(context),
          locale: Localizations.maybeLocaleOf(context),
        ),
        child: Padding(
          padding: EdgeInsets.only(left: gutterWidth),
          child: TextField(
            key: const ValueKey('resource-note-body'),
            controller: widget.controller,
            focusNode: widget.focus,
            scrollController: _scroll,
            enabled: widget.enabled,
            onChanged: widget.onChanged,
            expands: true,
            maxLines: null,
            minLines: null,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: _sourceStyle,
            strutStyle: _sourceStrut,
            cursorColor: AppColors.primaryContainer,
            cursorWidth: 2,
            decoration: InputDecoration(
              labelText: null,
              hintText: context.l10n.markdownSourceHint,
              hintStyle: const TextStyle(color: AppColors.onSurfaceVariant),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: _fieldPadding,
            ),
          ),
        ),
      ),
    );
  }
}

class _LineGutter extends CustomPainter {
  _LineGutter({
    required this.controller,
    required this.focus,
    required this.scroll,
    required this.scaler,
    required this.gutterWidth,
    required this.textDirection,
    required this.locale,
  }) : super(repaint: Listenable.merge([controller, focus, scroll]));

  final MarkdownSourceController controller;
  final FocusNode focus;
  final ScrollController scroll;
  final TextScaler scaler;
  final double gutterWidth;
  final TextDirection textDirection;
  final Locale? locale;
  String? _laidOutText;
  double? _laidOutWidth;
  List<({int offset, double y})> _lines = [];
  double _lineHeight = 0;
  double _textHeight = 0;

  void _layout(double width) {
    final text = controller.text;
    if (text == _laidOutText && width == _laidOutWidth) return;
    _laidOutText = text;
    _laidOutWidth = width;
    // RenderEditable reserves the caret width and a one-pixel gap.
    final textWidth = math.max(
      0.0,
      width - gutterWidth - _fieldPadding.horizontal - 3,
    );
    final textLayout = TextPainter(
      text: TextSpan(text: text, style: _sourceStyle),
      textDirection: textDirection,
      textScaler: scaler,
      strutStyle: _sourceStrut,
      locale: locale,
    )..layout(maxWidth: textWidth);
    _lineHeight = textLayout.preferredLineHeight;
    _textHeight = math.max(_lineHeight, textLayout.height);
    _lines = [
      (offset: 0, y: 0),
      for (final newline in '\n'.allMatches(text))
        (
          offset: newline.end,
          y: textLayout
              .getOffsetForCaret(TextPosition(offset: newline.end), Rect.zero)
              .dy,
        ),
    ];
    textLayout.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size.width);
    final top = _fieldPadding.top - (scroll.hasClients ? scroll.offset : 0);
    final active = focus.hasFocus
        ? _lines.lastIndexWhere(
            (line) => line.offset <= controller.selection.extentOffset,
          )
        : -1;
    if (active >= 0) {
      final end = active + 1 < _lines.length
          ? _lines[active + 1].y
          : _textHeight;
      canvas.drawRect(
        Rect.fromLTRB(0, top + _lines[active].y, size.width, top + end),
        Paint()..color = AppColors.primary.withValues(alpha: .07),
      );
    }
    canvas.drawLine(
      Offset(gutterWidth, 0),
      Offset(gutterWidth, size.height),
      Paint()..color = AppColors.borderGlass,
    );
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    for (var index = 0; index < _lines.length; index++) {
      final y = top + _lines[index].y;
      if (y + _lineHeight < 0) continue;
      if (y > size.height) break;
      label.text = TextSpan(
        text: '${index + 1}',
        style: _sourceStyle.copyWith(
          fontSize: 12,
          height: 1,
          color: index == active
              ? AppColors.primary
              : AppColors.onSurfaceVariant.withValues(alpha: .65),
        ),
      );
      label.layout();
      label.paint(
        canvas,
        Offset(
          gutterWidth - 9 - label.width,
          y + (_lineHeight - label.height) / 2,
        ),
      );
    }
    label.dispose();
  }

  @override
  bool shouldRepaint(_LineGutter oldDelegate) => true;
}
