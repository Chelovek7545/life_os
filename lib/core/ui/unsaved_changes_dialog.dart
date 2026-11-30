import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/l10n/l10n.dart';

enum UnsavedChangesDecision { save, discard, keepEditing }

Future<UnsavedChangesDecision?> showUnsavedChangesDialog(
  BuildContext context, {
  bool saveEnabled = true,
}) => showDialog<UnsavedChangesDecision>(
  context: context,
  barrierDismissible: false,
  builder: (context) => Actions(
    actions: {
      DismissIntent: CallbackAction<DismissIntent>(
        onInvoke: (_) {
          Navigator.pop(context, UnsavedChangesDecision.keepEditing);
          return null;
        },
      ),
    },
    child: Focus(
      autofocus: true,
      child: AlertDialog(
        key: const ValueKey('unsaved-changes-dialog'),
        title: Text(context.l10n.saveNoteChangesQuestion),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, UnsavedChangesDecision.keepEditing),
            child: Text(context.l10n.keepEditing),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(context, UnsavedChangesDecision.discard),
            child: Text(context.l10n.discardChanges),
          ),
          FilledButton(
            onPressed: saveEnabled
                ? () => Navigator.pop(context, UnsavedChangesDecision.save)
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              foregroundColor: AppColors.surfaceDim,
            ),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    ),
  ),
);
