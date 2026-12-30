import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, SemanticsRole, clampDouble;

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/features/settings/settings_service.dart';

const _menuAnimation = Duration(milliseconds: 160);
const _menuItemHeight = 40.0;

class _CanvasMenuBackdrop extends StatelessWidget {
  const _CanvasMenuBackdrop({required this.child});

  static final _blur = ImageFilter.blur(sigmaX: 8, sigmaY: 8);
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: SettingsService.hasBlur,
    builder: (context, blur, child) => BackdropFilter(
      filter: _blur,
      enabled: blur,
      child: Material(
        color: blur
            ? context.colors.surface.withValues(alpha: .60)
            : context.colors.surfaceContainer.withValues(alpha: .90),
        child: child,
      ),
    ),
    child: child,
  );
}

class CanvasContextOption<T> {
  const CanvasContextOption(
    this.value,
    this.label,
    this.icon, {
    this.accented = false,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final bool accented;
  final bool destructive;
}

Future<T?> showCanvasContextMenu<T>(
  BuildContext context,
  Rect anchor, {
  required String title,
  required List<CanvasContextOption<T>> actions,
  Widget? details,
}) {
  if (actions.isEmpty && details == null) return Future.value();
  final navigator = Navigator.of(context);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final localAnchor = Rect.fromPoints(
    overlay.globalToLocal(anchor.topLeft),
    overlay.globalToLocal(anchor.bottomRight),
  );
  final themes = InheritedTheme.capture(from: context, to: navigator.context);

  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: true,
    barrierColor: Colors.transparent,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => themes.wrap(
      CustomSingleChildLayout(
        delegate: _CanvasMenuLayout(
          anchor: localAnchor,
          padding:
              MediaQuery.paddingOf(context) +
              const EdgeInsets.all(AppSpacing.sm),
          direction: Directionality.of(context),
        ),
        child: Semantics(
          role: SemanticsRole.menu,
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: Material(
            color: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.black54,
            elevation: 8,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              side: BorderSide(color: context.colors.borderGlass),
            ),
            // Scroll-edge masks isolate their contents from the canvas.
            child: _CanvasMenuBackdrop(
              child: SingleChildScrollView(
                primary: false,
                child: _CanvasMenuBody(
                  title: title,
                  actions: actions,
                  details: details,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CanvasMenuLayout extends SingleChildLayoutDelegate {
  const _CanvasMenuLayout({
    required this.anchor,
    required this.padding,
    required this.direction,
  });

  final Rect anchor;
  final EdgeInsets padding;
  final TextDirection direction;

  double get _below => anchor.bottom + AppSpacing.xs;
  double get _above => anchor.top - AppSpacing.xs;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = math.min(
      272.0,
      math.max(0.0, constraints.maxWidth - padding.horizontal),
    );
    final safeHeight = constraints.maxHeight - padding.vertical;
    final height = anchor.isEmpty
        ? safeHeight
        : math.min(
            safeHeight,
            math.max(
              _above - padding.top,
              constraints.maxHeight - padding.bottom - _below,
            ),
          );
    return BoxConstraints(
      minWidth: math.min(216.0, width),
      maxWidth: width,
      maxHeight: math.max(0.0, height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = padding.left;
    final right = size.width - padding.right;
    final bottom = size.height - padding.bottom;
    final maxLeft = math.max(left, right - childSize.width);
    final maxTop = math.max(padding.top, bottom - childSize.height);
    if (!anchor.isEmpty) {
      final x = direction == TextDirection.rtl
          ? anchor.left
          : anchor.right - childSize.width;
      final y = _below <= maxTop ? _below : _above - childSize.height;
      return Offset(
        clampDouble(x, left, maxLeft),
        clampDouble(y, padding.top, maxTop),
      );
    }
    final point = anchor.topLeft;
    final before = point.dx - left;
    final after = right - point.dx;
    final growLeft =
        before > after || (before == after && direction == TextDirection.rtl);
    return Offset(
      clampDouble(
        growLeft ? point.dx - childSize.width : point.dx,
        left,
        maxLeft,
      ),
      clampDouble(point.dy, padding.top, maxTop),
    );
  }

  @override
  bool shouldRelayout(_CanvasMenuLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      padding != oldDelegate.padding ||
      direction != oldDelegate.direction;
}

class _CanvasMenuBody<T> extends StatelessWidget {
  const _CanvasMenuBody({
    required this.title,
    required this.actions,
    this.details,
  });

  final String title;
  final List<CanvasContextOption<T>> actions;
  final Widget? details;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return IntrinsicWidth(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodySm.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Divider(
              height: 1,
              indent: AppSpacing.md,
              endIndent: AppSpacing.md,
              color: context.colors.borderGlass,
            ),
            const SizedBox(height: AppSpacing.xs),
            if (details != null) ...[
              details!,
              Divider(
                height: 1,
                indent: AppSpacing.md,
                endIndent: AppSpacing.md,
                color: context.colors.borderGlass,
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            for (final action in actions)
              PopupMenuItem<T>(
                value: action.value,
                height: _menuItemHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Icon(
                      action.icon,
                      size: 18,
                      color: action.destructive
                          ? error
                          : action.accented
                          ? context.colors.primary
                          : context.colors.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Text(
                        action.label,
                        style: context.typography.bodySm.copyWith(
                          color: action.destructive
                              ? error
                              : context.colors.onSurface,
                          fontWeight: action.accented ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum CanvasNodeAction { edit, link, buildBranch, copy, delete, more }

typedef CanvasNodeMenuSelection = ({CanvasNodeAction action, Rect button});

Future<CanvasNodeMenuSelection?> showCanvasNodeActions(
  BuildContext context,
  Rect bounds, {
  required bool canEdit,
  required bool canLink,
  bool canBuildBranch = false,
}) {
  final overlay =
      Navigator.of(
            context,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  final anchor = Rect.fromPoints(
    overlay.globalToLocal(bounds.topLeft),
    overlay.globalToLocal(bounds.bottomRight),
  );
  final safe = MediaQueryData.fromView(View.of(context)).padding;
  final error = Theme.of(context).colorScheme.error;
  return showGeneralDialog<CanvasNodeMenuSelection>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.closeCardMenu,
    barrierColor: Colors.transparent,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _menuAnimation,
    // Fading the route puts its contents in a separate buffer. Keep the
    // backdrop on the canvas layer and fade only the menu controls.
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (context, animation, _) => SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rect = anchor.shift(Offset(-safe.left, -safe.top));
          const margin = AppSpacing.sm;
          const height = 56 + _NodeMenuShape.tailHeight;
          final width = math.min(
            canBuildBranch ? 316.0 : 264.0,
            math.max(1.0, constraints.maxWidth - 2 * margin),
          );
          final left = clampDouble(
            rect.center.dx - width / 2,
            margin,
            math.max(margin, constraints.maxWidth - width - margin),
          );
          final above = rect.top >= height + 2 * margin;
          final top = clampDouble(
            above ? rect.top - height - margin : rect.bottom + margin,
            margin,
            math.max(margin, constraints.maxHeight - height - margin),
          );
          final tailInset = math.min(width / 2, AppRadius.xl + margin);
          final tailX = clampDouble(
            rect.center.dx - left,
            tailInset,
            width - tailInset,
          );
          final shape = _NodeMenuShape(above: above, tailX: tailX);

          Widget action(
            CanvasNodeAction value,
            IconData icon,
            String label, {
            Color? color,
            bool enabled = true,
          }) => Expanded(
            child: Builder(
              builder: (buttonContext) => IconButton(
                onPressed: enabled
                    ? () {
                        final button =
                            buttonContext.findRenderObject()! as RenderBox;
                        Navigator.of(context).pop<CanvasNodeMenuSelection>((
                          action: value,
                          button:
                              button.localToGlobal(Offset.zero) & button.size,
                        ));
                      }
                    : null,
                tooltip: label,
                icon: Icon(icon, size: 20),
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? context.colors.onSurfaceVariant.withValues(alpha: .38)
                        : color ?? context.colors.onSurfaceVariant,
                  ),
                  backgroundColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.pressed)) {
                      return (color ?? context.colors.onSurfaceVariant)
                          .withValues(alpha: .20);
                    }
                    if (states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.focused)) {
                      return (color ?? context.colors.onSurfaceVariant)
                          .withValues(alpha: .12);
                    }
                    return Colors.transparent;
                  }),
                  side: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.focused)
                        ? BorderSide(color: context.colors.primaryContainer)
                        : BorderSide.none,
                  ),
                  shape: const WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadius.md),
                      ),
                    ),
                  ),
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          );

          return Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: width,
                height: height,
                child: CustomPaint(
                  key: const ValueKey('canvas-node-actions'),
                  painter: _NodeMenuOutline(
                    context.colors,
                    shape,
                    shadow: true,
                  ),
                  foregroundPainter: _NodeMenuOutline(context.colors, shape),
                  child: ClipPath(
                    clipper: shape,
                    clipBehavior: Clip.antiAlias,
                    child: _CanvasMenuBackdrop(
                      child: FadeTransition(
                        opacity: animation,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.xs,
                            AppSpacing.xs +
                                (above ? 0 : _NodeMenuShape.tailHeight),
                            AppSpacing.xs,
                            AppSpacing.xs +
                                (above ? _NodeMenuShape.tailHeight : 0),
                          ),
                          child: Row(
                            spacing: AppSpacing.xs,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              action(
                                CanvasNodeAction.edit,
                                Icons.edit_outlined,
                                context.l10n.editCard,
                                color: context.colors.primary,
                                enabled: canEdit,
                              ),
                              action(
                                CanvasNodeAction.link,
                                Icons.link_outlined,
                                context.l10n.linkCard,
                                enabled: canLink,
                              ),
                              if (canBuildBranch)
                                action(
                                  CanvasNodeAction.buildBranch,
                                  Icons.account_tree_outlined,
                                  context.l10n.buildCanvasBranch,
                                ),
                              action(
                                CanvasNodeAction.copy,
                                Icons.content_copy_outlined,
                                context.l10n.duplicateSticker,
                              ),
                              Center(
                                child: SizedBox(
                                  width: 1,
                                  height: 24,
                                  child: ColoredBox(
                                    color: context.colors.borderGlass,
                                  ),
                                ),
                              ),
                              action(
                                CanvasNodeAction.delete,
                                Icons.delete_outline,
                                context.l10n.removeFromCanvas,
                                color: error,
                              ),
                              action(
                                CanvasNodeAction.more,
                                Icons.more_horiz,
                                context.l10n.moreActions,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _NodeMenuShape extends CustomClipper<Path> {
  const _NodeMenuShape({required this.above, required this.tailX});

  static const tailHeight = 7.0;
  final bool above;
  final double tailX;

  @override
  Path getClip(Size size) {
    final body = Rect.fromLTRB(
      .5,
      above ? .5 : tailHeight + .5,
      size.width - .5,
      size.height - (above ? tailHeight : 0) - .5,
    );
    final baseY = above ? body.bottom - 1 : body.top + 1;
    final halfTail = math.min(7.0, body.width / 2);
    return Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(AppRadius.xl)),
      ),
      Path()
        ..moveTo(tailX - halfTail, baseY)
        ..lineTo(tailX, above ? size.height - .5 : .5)
        ..lineTo(tailX + halfTail, baseY)
        ..close(),
    );
  }

  @override
  bool shouldReclip(_NodeMenuShape oldClipper) =>
      above != oldClipper.above || tailX != oldClipper.tailX;
}

class _NodeMenuOutline extends CustomPainter {
  final AppPalette colors;

  const _NodeMenuOutline(this.colors, this.shape, {this.shadow = false});

  final _NodeMenuShape shape;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = shape.getClip(size);
    if (shadow) {
      canvas.drawShadow(outline, Colors.black54, 8, false);
      return;
    }
    canvas.drawPath(
      outline,
      Paint()
        ..color = colors.borderGlass
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_NodeMenuOutline oldDelegate) =>
      oldDelegate.colors != colors ||
      shadow != oldDelegate.shadow ||
      shape.shouldReclip(oldDelegate.shape);
}
