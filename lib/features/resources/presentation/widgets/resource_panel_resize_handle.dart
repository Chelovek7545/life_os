import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:life_os/l10n/l10n.dart';

class ResourcePanelResizeHandle extends StatefulWidget {
  const ResourcePanelResizeHandle({
    super.key,
    required this.width,
    required this.minimum,
    required this.maximum,
    required this.onResize,
    required this.onReset,
  });
  final double width, minimum, maximum;
  final ValueChanged<double> onResize;
  final VoidCallback onReset;

  @override
  State<ResourcePanelResizeHandle> createState() =>
      _ResourcePanelResizeHandleState();
}

class _ResourcePanelResizeHandleState extends State<ResourcePanelResizeHandle> {
  double _startWidth = 0, _startX = 0;
  bool _hovered = false, _focused = false, _dragging = false;

  void _resize(double width) =>
      widget.onResize(width.clamp(widget.minimum, widget.maximum));

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.resourceResizePanel,
    value: '${widget.width.round()}',
    increasedValue:
        '${(widget.width + 24).clamp(widget.minimum, widget.maximum).round()}',
    decreasedValue:
        '${(widget.width - 24).clamp(widget.minimum, widget.maximum).round()}',
    onIncrease: widget.width < widget.maximum
        ? () => _resize(widget.width + 24)
        : null,
    onDecrease: widget.width > widget.minimum
        ? () => _resize(widget.width - 24)
        : null,
    child: Focus(
      onFocusChange: (value) => setState(() => _focused = value),
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _resize(widget.width + 24);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _resize(widget.width - 24);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const ValueKey('resource-panel-resize'),
          behavior: HitTestBehavior.opaque,
          onDoubleTap: widget.onReset,
          onHorizontalDragStart: (details) {
            _startWidth = widget.width;
            _startX = details.globalPosition.dx;
            setState(() => _dragging = true);
          },
          onHorizontalDragUpdate: (details) =>
              _resize(_startWidth + _startX - details.globalPosition.dx),
          onHorizontalDragEnd: (_) => setState(() => _dragging = false),
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          child: Tooltip(
            message: context.l10n.resourceResizePanel,
            child: Center(
              child: Container(
                key: const ValueKey('resource-panel-resize-grip'),
                width: 4,
                height: 48,
                decoration: BoxDecoration(
                  color: _hovered || _focused || _dragging
                      ? context.colors.primary
                      : context.colors.borderGlass,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
