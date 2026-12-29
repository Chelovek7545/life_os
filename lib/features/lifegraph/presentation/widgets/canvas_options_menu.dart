import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/l10n/l10n.dart';

import 'graph_theme.dart';

class CanvasOptionsMenu extends StatelessWidget {
  const CanvasOptionsMenu({
    super.key,
    required this.id,
    required this.title,
    required this.icon,
    required this.controller,
    required this.onOpen,
    required this.onReset,
    required this.contentBuilder,
    this.iconWidget,
    this.active = false,
  });

  final String id, title;
  final IconData icon;
  final Widget? iconWidget;
  final MenuController controller;
  final VoidCallback onOpen, onReset;
  final WidgetBuilder contentBuilder;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: RawMenuAnchor(
      controller: controller,
      consumeOutsideTaps: false,
      useRootOverlay: true,
      builder: (_, menu, _) => graph.ControlButton(
        key: ValueKey('$id-button'),
        theme: AppGraphThemes.dark,
        icon: icon,
        iconWidget: iconWidget,
        tooltip: title,
        size: 38,
        active: active || menu.isOpen,
        onTap: () {
          if (menu.isOpen) {
            menu.close();
          } else {
            onOpen();
            menu.open();
          }
        },
      ),
      overlayBuilder: _overlay,
    ),
  );

  Widget _overlay(BuildContext context, RawMenuOverlayInfo info) {
    final media = MediaQuery.of(context);
    final width = math.min(
      360.0,
      math.max(0.0, info.overlaySize.width - media.padding.horizontal - 24),
    );
    final top = info.anchorRect.bottom + 8;
    final available = math.max(
      0.0,
      info.overlaySize.height -
          media.padding.bottom -
          media.viewInsets.bottom -
          top -
          12,
    );
    return Stack(
      children: [
        Positioned(
          right: media.padding.right + 12,
          top: top,
          width: width,
          child: TapRegion(
            groupId: info.tapRegionGroupId,
            behavior: HitTestBehavior.opaque,
            onTapOutside: (_) => controller.close(),
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape):
                    controller.close,
              },
              child: FocusScope(
                autofocus: true,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: -6, end: 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  builder: (_, offset, child) => Transform.translate(
                    offset: Offset(0, offset),
                    child: child,
                  ),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(24)),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.min(680, available),
                      ),
                      child: GlassPanel(
                        key: ValueKey('$id-panel'),
                        color: AppColors.surface.withValues(alpha: .90),
                        child: Material(
                          color: Colors.transparent,
                          clipBehavior: Clip.antiAlias,
                          borderRadius: BorderRadius.circular(24),
                          child: _content(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Row(
          children: [
            IconTheme.merge(
              data: const IconThemeData(size: 19, color: AppColors.primary),
              child: iconWidget ?? Icon(icon),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            IconButton(
              key: ValueKey('$id-close'),
              tooltip: context.l10n.close,
              onPressed: controller.close,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceBright,
                foregroundColor: AppColors.onSurfaceVariant,
                minimumSize: const Size.square(32),
                shape: const CircleBorder(),
              ),
              icon: const Icon(Icons.close_rounded, size: 17),
            ),
          ],
        ),
      ),
      Divider(height: 1, color: AppColors.borderGlass),
      Flexible(
        child: SingleChildScrollView(
          key: ValueKey('$id-scroll'),
          primary: false,
          padding: const EdgeInsets.all(12),
          child: contentBuilder(context),
        ),
      ),
      Divider(height: 1, color: AppColors.borderGlass),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: ValueKey('$id-reset'),
            onPressed: onReset,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(context.l10n.reset),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurfaceVariant,
              textStyle: AppTypography.bodySm,
            ),
          ),
        ),
      ),
    ],
  );
}
