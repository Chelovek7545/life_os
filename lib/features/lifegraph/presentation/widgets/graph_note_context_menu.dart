import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'canvas_context_menu.dart';

enum GraphNoteMenuAction {
  edit,
  markdown,
  saveCopy,
  remove,
  reload,
  addToFilterGroup,
  removeFromFilterGroup,
}

Future<GraphNoteMenuAction?> showGraphNoteContextMenu(
  BuildContext context,
  Offset position, {
  required bool canEdit,
  required bool canConvert,
  required bool canDelete,
  bool canReload = false,
  bool canSaveCopy = false,
  bool canAddToFilterGroup = false,
  bool canRemoveFromFilterGroup = false,
}) => showCanvasContextMenu<GraphNoteMenuAction>(
  context,
  position & Size.zero,
  title: context.l10n.graphNote,
  actions: [
    if (canEdit)
      CanvasContextOption(
        GraphNoteMenuAction.edit,
        context.l10n.edit,
        Icons.edit_outlined,
        accented: true,
      ),
    if (canConvert)
      CanvasContextOption(
        GraphNoteMenuAction.markdown,
        context.l10n.convertToMd,
        Icons.note_add_outlined,
      ),
    if (canSaveCopy)
      CanvasContextOption(
        GraphNoteMenuAction.saveCopy,
        context.l10n.saveMdCopyToFolder,
        Icons.drive_file_move_outlined,
      ),
    if (canReload)
      CanvasContextOption(
        GraphNoteMenuAction.reload,
        context.l10n.loadExternalVersion,
        Icons.restore,
      ),
    if (canAddToFilterGroup)
      CanvasContextOption(
        GraphNoteMenuAction.addToFilterGroup,
        context.l10n.addToCanvasFilterGroup,
        Icons.playlist_add_rounded,
      ),
    if (canRemoveFromFilterGroup)
      CanvasContextOption(
        GraphNoteMenuAction.removeFromFilterGroup,
        context.l10n.removeFromCanvasFilterGroup,
        Icons.playlist_remove_rounded,
      ),
    if (canDelete)
      CanvasContextOption(
        GraphNoteMenuAction.remove,
        context.l10n.removeFromBoard,
        Icons.delete_outline,
        destructive: true,
      ),
  ],
);
