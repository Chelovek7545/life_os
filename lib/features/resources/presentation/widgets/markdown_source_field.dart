import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'dart:ui' as ui show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:life_os/l10n/l10n.dart';
import 'markdown_live_document.dart';
import 'markdown_link_target.dart';
import 'package:notes_api/notes_api.dart';
import 'markdown_saved_reference.dart';

const _fieldPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 8);
TextStyle _sourceStyle(AppPalette colors) => TextStyle(
  fontFamily: 'JetBrainsMono',
  fontSize: 16,
  fontWeight: FontWeight.w400,
  letterSpacing: 0,
  wordSpacing: 0,
  height: 1.9,
  color: colors.onSurface,
);
final _sourceStrut = StrutStyle.fromTextStyle(
  _sourceStyle(AppPalette.dark),
  forceStrutHeight: true,
);

class MarkdownSourceController extends TextEditingController {
  MarkdownSourceController({super.text});

  bool livePreview = false;
  bool liveFocused = false;
  final _liveDocument = MarkdownLiveDocument();

  final _undo = <TextEditingValue>[];
  final _redo = <TextEditingValue>[];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void rebasePresentation(
    TextEditingValue Function(TextEditingValue) transform,
  ) {
    for (var index = 0; index < _undo.length; index++) {
      _undo[index] = transform(_undo[index]);
    }
    for (var index = 0; index < _redo.length; index++) {
      _redo[index] = transform(_redo[index]);
    }
    final next = transform(value);
    if (next != value) super.value = next;
  }

  @override
  set value(TextEditingValue next) {
    final previous = super.value;
    if (livePreview && next.text == previous.text && next.selection.isValid) {
      final start = markdownBodyStart(next.text);
      if (next.selection.start < start) {
        next = next.copyWith(
          selection: TextSelection(
            baseOffset: next.selection.baseOffset.clamp(
              start,
              next.text.length,
            ),
            extentOffset: next.selection.extentOffset.clamp(
              start,
              next.text.length,
            ),
          ),
        );
      }
    }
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
    if (livePreview) {
      return _liveDocument.build(
        text,
        selection,
        style,
        focused: liveFocused,
        palette: context.colors,
      );
    }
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
          style: TextStyle(color: context.colors.primary),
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
    this.livePreview = false,
    this.headerInset = 0,
    this.onSaveLink,
    this.onOpenLink,
  });

  final MarkdownSourceController controller;
  final ScrollController scrollController;
  final FocusNode focus;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final bool livePreview;
  final double headerInset;
  final ValueChanged<MarkdownLinkTarget>? onSaveLink;
  final ValueChanged<String>? onOpenLink;

  @override
  State<MarkdownSourceField> createState() => _MarkdownSourceFieldState();
}

class _MarkdownSourceFieldState extends State<MarkdownSourceField> {
  ScrollController get _scroll => widget.scrollController;
  final _liveInputScroll = ScrollController();
  final _surface = GlobalKey();
  Offset? _pointerDown;
  int? _checkbox;
  MarkdownLinkTarget? _pointerLink;

  void _down(PointerDownEvent event) {
    _pointerDown = event.position;
    _checkbox = null;
    _pointerLink = null;
    if (!widget.livePreview || !widget.enabled) return;
    RenderEditable? editable;
    void visit(RenderObject object) {
      if (object is RenderEditable) {
        editable = object;
      } else {
        object.visitChildren(visit);
      }
    }

    final render = _surface.currentContext?.findRenderObject();
    if (render == null) return;
    visit(render);
    final offset = editable?.getPositionForPoint(event.position).offset;
    if (offset == null) return;
    _pointerLink = markdownLinkAt(
      widget.controller.value.copyWith(
        selection: TextSelection.collapsed(offset: offset),
      ),
    );
    final text = widget.controller.text;
    if (offset < markdownBodyStart(text) || markdownInsideCode(text, offset)) {
      return;
    }
    for (final match in RegExp(
      r'^\s*[-+*] \[([ xX])\]',
      multiLine: true,
    ).allMatches(text)) {
      final box = match.end - 3;
      if (offset >= box && offset <= box + 2) {
        _checkbox = box + 1;
        break;
      }
    }
  }

  void _up(PointerUpEvent event) {
    final link = _pointerLink;
    _pointerLink = null;
    final keyboard = HardwareKeyboard.instance;
    if (link != null &&
        _pointerDown != null &&
        (event.position - _pointerDown!).distance <= 4 &&
        (keyboard.isControlPressed || keyboard.isMetaPressed)) {
      widget.onOpenLink?.call(link.address);
      _checkbox = null;
      return;
    }
    final index = _checkbox;
    final down = _pointerDown;
    _checkbox = null;
    if (index == null || down == null || (event.position - down).distance > 4) {
      return;
    }
    final controller = widget.controller;
    if (index >= controller.text.length) return;
    controller.value = controller.value.copyWith(
      text: controller.text.replaceRange(
        index,
        index + 1,
        controller.text[index] == ' ' ? 'x' : ' ',
      ),
      composing: TextRange.empty,
    );
  }

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_focusChanged);
    _configure();
  }

  void _configure() {
    widget.controller.livePreview = widget.livePreview;
    widget.controller.liveFocused = widget.focus.hasFocus;
  }

  void _focusChanged() {
    _configure();
    // EditableText already listens to focus, and needs the presentation flags
    // before its next build. No source mutation or undo entry is required.
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant MarkdownSourceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focus != widget.focus) {
      oldWidget.focus.removeListener(_focusChanged);
      widget.focus.addListener(_focusChanged);
    }
    _configure();
  }

  @override
  void dispose() {
    widget.focus.removeListener(_focusChanged);
    _liveInputScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final gutterWidth = widget.livePreview
        ? 0.0
        : (scaler.scale(12) * 2.6 + 13).clamp(48.0, 112.0);
    final field = ClipRect(
      child: CustomPaint(
        painter: widget.livePreview
            ? null
            : _LineGutter(
                colors: context.colors,
                controller: widget.controller,
                focus: widget.focus,
                scroll: _scroll,
                scaler: scaler,
                gutterWidth: gutterWidth,
                textDirection: Directionality.of(context),
                locale: Localizations.maybeLocaleOf(context),
              ),
        child: Listener(
          key: _surface,
          onPointerDown: _down,
          onPointerUp: _up,
          onPointerCancel: (_) {
            _checkbox = null;
          },
          child: Padding(
            padding: EdgeInsets.only(left: gutterWidth),
            child: TextField(
              key: const ValueKey('resource-note-body'),
              controller: widget.controller,
              focusNode: widget.focus,
              scrollController: widget.livePreview ? _liveInputScroll : _scroll,
              scrollPhysics: widget.livePreview
                  ? const NeverScrollableScrollPhysics()
                  : null,
              enabled: widget.enabled,
              onChanged: widget.onChanged,
              contextMenuBuilder: (context, editable) {
                final target =
                    widget.onSaveLink == null && widget.onOpenLink == null
                    ? null
                    : markdownLinkAt(widget.controller.value);
                return AdaptiveTextSelectionToolbar.buttonItems(
                  anchors: editable.contextMenuAnchors,
                  buttonItems: [
                    ...editable.contextMenuButtonItems,
                    if (target != null && widget.onOpenLink != null)
                      ContextMenuButtonItem(
                        label: context.l10n.linkOpen,
                        onPressed: () {
                          editable.hideToolbar();
                          widget.onOpenLink!(target.address);
                        },
                      ),
                    if (target != null &&
                        widget.onSaveLink != null &&
                        (LinkMetadata.validUrl(target.address) ||
                            savedLinkId(target.address) != null))
                      ContextMenuButtonItem(
                        label: savedLinkId(target.address) == null
                            ? context.l10n.noteSaveLinkToLibrary
                            : context.l10n.linkEdit,
                        onPressed: () {
                          editable.hideToolbar();
                          widget.onSaveLink!(target);
                        },
                      ),
                  ],
                );
              },
              inputFormatters: widget.livePreview
                  ? [const MarkdownListInputFormatter()]
                  : null,
              expands: !widget.livePreview,
              maxLines: null,
              minLines: null,
              selectionWidthStyle: ui.BoxWidthStyle.tight,
              keyboardType: TextInputType.multiline,
              textAlignVertical: TextAlignVertical.top,
              style: widget.livePreview
                  ? _sourceStyle(
                      context.colors,
                    ).copyWith(fontFamily: 'Inter', height: 1.8)
                  : _sourceStyle(context.colors),
              strutStyle: widget.livePreview
                  ? StrutStyle.disabled
                  : _sourceStrut,
              cursorColor: context.colors.primaryContainer,
              cursorWidth: 2,
              scrollPadding: widget.livePreview
                  ? EdgeInsets.fromLTRB(20, widget.headerInset + 8, 20, 8)
                  : const EdgeInsets.all(20),
              decoration: InputDecoration(
                labelText: null,
                hintText: context.l10n.markdownSourceHint,
                hintStyle: TextStyle(color: context.colors.onSurfaceVariant),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: widget.livePreview
                    ? EdgeInsets.fromLTRB(24, widget.headerInset + 8, 24, 8)
                    : _fieldPadding,
              ),
            ),
          ),
        ),
      ),
    );
    if (!widget.livePreview) return field;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        key: const ValueKey('note-live-scroll'),
        controller: _scroll,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(overscroll: false, scrollbars: false),
            child: field,
          ),
        ),
      ),
    );
  }
}

class _LineGutter extends CustomPainter {
  final AppPalette colors;

  _LineGutter({
    required this.colors,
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
      text: TextSpan(text: text, style: _sourceStyle(colors)),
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
        Paint()..color = colors.primary.withValues(alpha: .07),
      );
    }
    canvas.drawLine(
      Offset(gutterWidth, 0),
      Offset(gutterWidth, size.height),
      Paint()..color = colors.borderGlass,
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
        style: _sourceStyle(colors).copyWith(
          fontSize: 12,
          height: 1,
          color: index == active
              ? colors.primary
              : colors.onSurfaceVariant.withValues(alpha: .65),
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
