import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_ui/graph_ui.dart' show GraphPresentedForm;
import 'package:graph_api/graph_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';

class CanvasEntityEditorPanel extends StatelessWidget {
  const CanvasEntityEditorPanel({
    super.key,
    required this.form,
    required this.onClose,
    this.boundsKey,
    this.onDraftChanged,
    this.creating = false,
  });

  final GraphPresentedForm? form;
  final VoidCallback onClose;
  final Key? boundsKey;
  final ValueChanged<GraphNodeDraft>? onDraftChanged;
  final bool creating;

  @override
  Widget build(BuildContext context) =>
      UpdateBlocker(blocked: form != null, child: _buildPanel(context));

  Widget _buildPanel(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 660;
      final short = constraints.maxHeight < 450;
      final smallHeight = constraints.maxHeight < 260;
      final width = wide
          ? 460.0
          : (constraints.maxWidth - 72).clamp(0.0, 460.0);
      final editor = form;
      return ClipRect(
        child: Padding(
          padding: EdgeInsets.only(
            top: smallHeight ? AppSpacing.sm : (wide ? 64 : 104),
            bottom: smallHeight || (wide && !short) ? AppSpacing.lg : 64,
            right: wide ? 64 : AppSpacing.sm,
          ),
          child: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              key: boundsKey,
              width: width,
              height: double.infinity,
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween(
                    begin: const Offset(1.2, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final child in previous)
                      IgnorePointer(child: ExcludeFocus(child: child)),
                    ?current,
                  ],
                ),
                child: editor == null
                    ? null
                    : Listener(
                        key: ObjectKey(editor),
                        behavior: HitTestBehavior.opaque,
                        child: CallbackShortcuts(
                          bindings: {
                            const SingleActivator(LogicalKeyboardKey.escape):
                                onClose,
                          },
                          child: GraphNodeEditLayout(
                            onClose: onClose,
                            onDraftChanged: onDraftChanged,
                            builder: (_, content) => _CanvasEntityEditor(
                              content: content,
                              compact: !wide,
                              creating: creating,
                            ),
                            child: Builder(
                              builder: (context) => editor(context, onClose),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _CanvasEntityEditor extends StatelessWidget {
  const _CanvasEntityEditor({
    required this.content,
    required this.compact,
    required this.creating,
  });

  final GraphNodeEditContent content;
  final bool compact;
  final bool creating;

  @override
  Widget build(BuildContext context) {
    final padding = compact ? AppSpacing.lg : AppSpacing.xl;
    final theme = Theme.of(context);
    OutlineInputBorder border(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: BorderSide(color: color, width: width),
        );
    return Material(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.colors.borderGlass),
      ),
      child: Theme(
        data: theme.copyWith(
          inputDecorationTheme: InputDecorationThemeData(
            filled: true,
            fillColor: context.colors.inputGlass,
            contentPadding: const EdgeInsets.all(AppSpacing.lg),
            labelStyle: context.typography.bodySm,
            hintStyle: context.typography.bodySm,
            enabledBorder: border(context.colors.inputBorderGlass),
            border: border(context.colors.inputBorderGlass),
            focusedBorder: border(context.colors.primaryContainer, width: 1.5),
          ),
          textTheme: theme.textTheme.copyWith(
            bodyLarge: context.typography.bodyMd.copyWith(
              color: context.colors.onSurface,
            ),
            bodyMedium: context.typography.bodyMd.copyWith(
              color: context.colors.onSurface,
            ),
          ),
          colorScheme: theme.colorScheme.copyWith(
            primary: context.colors.primary,
            onSurface: context.colors.onSurface,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showIcon =
                constraints.maxWidth >= 390 &&
                MediaQuery.textScalerOf(context).scale(24) <= 30;
            final buttonText = context.typography.bodySm.copyWith(
              fontWeight: FontWeight.w600,
            );
            final header = Padding(
              padding: EdgeInsets.all(padding),
              child: Row(
                children: [
                  if (showIcon) ...[
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.colors.primaryContainer.withValues(
                          alpha: .12,
                        ),
                        border: Border.all(
                          color: context.colors.primaryContainer.withValues(
                            alpha: .22,
                          ),
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Icon(
                        content.icon,
                        color: context.colors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        content.title,
                        style: context.typography.headlineLgMobile.copyWith(
                          fontSize: constraints.maxWidth < 320 ? 20 : 24,
                          color: context.colors.onSurface,
                          fontFamilyFallback: const ['Inter'],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton(
                    tooltip: context.l10n.closeEditor,
                    onPressed: content.onClose,
                    style: IconButton.styleFrom(
                      backgroundColor: context.colors.surfaceBright,
                      foregroundColor: context.colors.onSurfaceVariant,
                      minimumSize: const Size.square(44),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            );
            final fields = Padding(
              padding: EdgeInsets.all(padding),
              child: content.fields,
            );
            final footer = DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.surfaceContainerLow,
                border: Border(
                  top: BorderSide(color: context.colors.borderGlass),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.md,
                  children: [
                    if (content.error case final error?)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: context.typography.bodySm.copyWith(
                            color: context.colors.tertiary,
                          ),
                        ),
                      ),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: AppSpacing.sm,
                      overflowSpacing: AppSpacing.sm,
                      children: [
                        TextButton(
                          onPressed: content.onClose,
                          style: TextButton.styleFrom(
                            foregroundColor: context.colors.onSurface,
                            backgroundColor: context.colors.surfaceBright,
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,
                            ),
                            textStyle: buttonText,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(context.l10n.cancel),
                        ),
                        FilledButton(
                          onPressed: content.onSave,
                          style: FilledButton.styleFrom(
                            backgroundColor: context.colors.accentFill,
                            foregroundColor: context.colors.isDark
                                ? context.colors.surfaceDim
                                : context.colors.onAccentFill,
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,
                            ),
                            textStyle: buttonText,
                            shape: const StadiumBorder(),
                          ),
                          child: content.saving
                              ? SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    semanticsLabel: context.l10n.saving,
                                  ),
                                )
                              : Text(
                                  creating
                                      ? context.l10n.create
                                      : context.l10n.save,
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
            final divider = Divider(
              height: 1,
              color: context.colors.borderGlass,
            );
            if (constraints.maxHeight < 320 ||
                (constraints.maxHeight < 460 &&
                    MediaQuery.textScalerOf(context).scale(16) > 24)) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, divider, fields, footer],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                divider,
                Expanded(child: SingleChildScrollView(child: fields)),
                footer,
              ],
            );
          },
        ),
      ),
    );
  }
}
