import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/l10n/l10n.dart';
import 'markdown_formatting.dart';

class MarkdownFormattingToolbar extends StatelessWidget {
  const MarkdownFormattingToolbar({
    super.key,
    required this.enabled,
    required this.canUndo,
    required this.canRedo,
    required this.editing,
    required this.preview,
    required this.onAction,
    required this.onHeading,
    required this.onEdit,
    required this.onPreview,
    this.trailing,
    this.showModeControls = true,
  });

  final bool enabled;
  final bool canUndo;
  final bool canRedo;
  final bool editing;
  final bool preview;
  final ValueChanged<MarkdownFormat> onAction;
  final ValueChanged<int> onHeading;
  final VoidCallback? onEdit;
  final VoidCallback onPreview;
  final Widget? trailing;
  final bool showModeControls;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('note-formatting-toolbar'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                PopupMenuTheme(
                  data: AppMenuStyles.popupFor(context.colors),
                  child: PopupMenuButton<int>(
                    key: const ValueKey('note-format-text'),
                    enabled: enabled,
                    tooltip: context.l10n.noteTextStyle,
                    onSelected: onHeading,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 0,
                        child: Text(context.l10n.noteParagraph),
                      ),
                      for (var level = 1; level <= 6; level++)
                        PopupMenuItem(
                          value: level,
                          child: Text(context.l10n.noteHeading(level)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.surfaceBright,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l10n.noteParagraph,
                            style: context.typography.bodySm.copyWith(
                              color: enabled
                                  ? context.colors.onSurface
                                  : context.colors.onSurfaceVariant.withValues(
                                      alpha: .4,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 16,
                            color: context.colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _divider(),
                PopupMenuTheme(
                  data: AppMenuStyles.popupFor(context.colors),
                  child: PopupMenuButton<MarkdownFormat>(
                    key: const ValueKey('note-format-widget'),
                    enabled: enabled,
                    tooltip: context.l10n.noteInsertWidget,
                    icon: Icon(
                      Icons.widgets_outlined,
                      size: 19,
                      color: context.colors.onSurface,
                    ),
                    onSelected: onAction,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: MarkdownFormat.counterWidget,
                        child: Text(context.l10n.noteWidgetCounter),
                      ),
                      PopupMenuItem(
                        value: MarkdownFormat.waterWidget,
                        child: Text(context.l10n.noteWidgetCard),
                      ),
                      PopupMenuItem(
                        value: MarkdownFormat.expensesWidget,
                        child: Text(context.l10n.noteWidgetExpenses),
                      ),
                      PopupMenuItem(
                        value: MarkdownFormat.linkedWidgets,
                        child: Text(context.l10n.noteWidgetLinked),
                      ),
                      PopupMenuItem(
                        value: MarkdownFormat.importWidget,
                        child: Text(context.l10n.noteWidgetImport),
                      ),
                    ],
                  ),
                ),
                _format(
                  context,
                  MarkdownFormat.bold,
                  Icons.format_bold,
                  context.l10n.noteBold,
                ),
                _format(
                  context,
                  MarkdownFormat.italic,
                  Icons.format_italic,
                  context.l10n.noteItalic,
                ),
                _format(
                  context,
                  MarkdownFormat.underline,
                  Icons.format_underlined,
                  context.l10n.noteUnderline,
                ),
                _format(
                  context,
                  MarkdownFormat.strike,
                  Icons.strikethrough_s,
                  context.l10n.noteStrike,
                ),
                _divider(),
                _format(
                  context,
                  MarkdownFormat.inlineCode,
                  Icons.code,
                  context.l10n.noteInlineCode,
                ),
                _format(
                  context,
                  MarkdownFormat.codeBlock,
                  Icons.data_object,
                  context.l10n.noteCodeBlock,
                ),
                _divider(),
                _format(
                  context,
                  MarkdownFormat.bulletList,
                  Icons.format_list_bulleted,
                  context.l10n.noteBulletList,
                ),
                _format(
                  context,
                  MarkdownFormat.numberedList,
                  Icons.format_list_numbered,
                  context.l10n.noteNumberedList,
                ),
                _format(
                  context,
                  MarkdownFormat.taskList,
                  Icons.checklist,
                  context.l10n.noteTaskList,
                ),
                _divider(),
                _format(
                  context,
                  MarkdownFormat.quote,
                  Icons.format_quote,
                  context.l10n.noteQuote,
                ),
                _divider(),
                _format(
                  context,
                  MarkdownFormat.link,
                  Icons.link,
                  context.l10n.noteInsertLink,
                ),
                _format(
                  context,
                  MarkdownFormat.table,
                  Icons.table_chart_outlined,
                  context.l10n.noteInsertTable,
                ),
                _divider(),
                _action(
                  key: const ValueKey('note-format-undo'),
                  tooltip: context.l10n.noteUndo,
                  icon: Icons.undo,
                  onPressed: canUndo
                      ? () => onAction(MarkdownFormat.undo)
                      : null,
                ),
                _action(
                  key: const ValueKey('note-format-redo'),
                  tooltip: context.l10n.noteRedo,
                  icon: Icons.redo,
                  onPressed: canRedo
                      ? () => onAction(MarkdownFormat.redo)
                      : null,
                ),
                if (showModeControls) _divider(),
                if (showModeControls)
                  _action(
                    key: const ValueKey('note-toolbar-edit'),
                    tooltip: context.l10n.noteEditMode,
                    icon: Icons.edit_outlined,
                    selected: editing,
                    onPressed: onEdit,
                  ),
                if (showModeControls)
                  _action(
                    key: const ValueKey('note-toolbar-preview'),
                    tooltip: context.l10n.preview,
                    icon: Icons.visibility_outlined,
                    selected: preview,
                    onPressed: onPreview,
                  ),
              ],
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );

  Widget _divider() => Builder(
    builder: (context) => Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: context.colors.borderGlass,
    ),
  );
  Widget _format(
    BuildContext context,
    MarkdownFormat format,
    IconData icon,
    String tooltip,
  ) => _action(
    key: ValueKey('note-format-${format.name}'),
    tooltip: tooltip,
    icon: icon,
    onPressed: enabled ? () => onAction(format) : null,
  );
  Widget _action({
    required Key key,
    required String tooltip,
    required IconData icon,
    VoidCallback? onPressed,
    bool selected = false,
  }) => Builder(
    builder: (context) => IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: const EdgeInsets.all(6),
      style: IconButton.styleFrom(
        foregroundColor: context.colors.onSurface,
        disabledForegroundColor: context.colors.onSurface.withValues(alpha: .3),
        backgroundColor: selected
            ? context.colors.neutralInk.withValues(alpha: .07)
            : Colors.transparent,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 19),
    ),
  );
}
