import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/database/database.dart' show databaseFileName;
import 'package:life_os/core/database/database_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class DatabaseStorageSettings extends StatefulWidget {
  const DatabaseStorageSettings({super.key, required this.storage});

  final DatabaseStorage storage;

  @override
  State<DatabaseStorageSettings> createState() =>
      _DatabaseStorageSettingsState();
}

class _DatabaseStorageSettingsState extends State<DatabaseStorageSettings> {
  bool _busy = false;
  String? _error;

  Future<String?> _chooseDirectory() async {
    final storage = widget.storage;
    final platform = Theme.of(context).platform;
    if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
      return getDirectoryPath(
        initialDirectory:
            storage.pendingDirectory ?? p.dirname(storage.activePath),
        confirmButtonText: context.l10n.choose,
      );
    }

    final support = await getApplicationSupportDirectory();
    final external = platform == TargetPlatform.android
        ? await getExternalStorageDirectories() ?? []
        : const [];
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        final folders = {
          storage.defaultDirectory.path: l10n.defaultStorageFolder,
          if (!p.equals(support.path, storage.defaultDirectory.path))
            support.path: l10n.applicationSupportFolder,
          for (final directory in external)
            directory.path: l10n.externalApplicationStorage,
        };
        return SimpleDialog(
          title: Text(l10n.databaseFolder),
          children: [
            for (final folder in folders.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, folder.key),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(folder.value),
                  subtitle: Text(folder.key),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<DatabaseFolderAction?> _chooseConflictAction(
    DatabaseFolderConflict conflict,
  ) => showDialog<DatabaseFolderAction>(
    context: context,
    builder: (dialogContext) {
      final l10n = dialogContext.l10n;
      void choose(DatabaseFolderAction action) =>
          Navigator.pop(dialogContext, action);
      return AlertDialog(
        title: Text(l10n.databaseNameInUse),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(conflict.directory),
              const SizedBox(height: 12),
              Text(
                conflict.canReplace
                    ? l10n.overwriteDatabaseHelp
                    : l10n.databaseOverwriteUnavailable,
              ),
              const SizedBox(height: 8),
              Text(l10n.copyDatabaseHelp(conflict.copyFileName)),
              if (conflict.canImport) ...[
                const SizedBox(height: 8),
                Text(l10n.importDatabaseHelp),
              ],
              const SizedBox(height: 12),
              Text(l10n.databaseActionAfterRestart),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: conflict.canReplace
                ? () => choose(DatabaseFolderAction.replace)
                : null,
            child: Text(l10n.overwriteDatabase),
          ),
          TextButton(
            onPressed: conflict.canImport
                ? () => choose(DatabaseFolderAction.useExisting)
                : null,
            child: Text(l10n.importDatabase),
          ),
          FilledButton(
            onPressed: () => choose(DatabaseFolderAction.copy),
            child: Text(l10n.copyDatabase),
          ),
        ],
      );
    },
  );

  Future<void> _change({bool cancel = false, String? directory}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final storage = widget.storage;
      if (cancel) {
        await storage.schedule(null);
        return;
      }
      final selected = directory ?? await _chooseDirectory();
      if (!mounted || selected == null) return;
      final conflict = await storage.folderConflict(selected);
      if (!mounted) return;
      final action = conflict == null
          ? null
          : await _chooseConflictAction(conflict);
      if (!mounted || (conflict != null && action == null)) return;
      await storage.schedule(selected, conflict: conflict, action: action);
    } catch (error) {
      if (mounted) _error = error.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storage = widget.storage;
    final error = _error ?? storage.moveError;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.storage_outlined),
          title: Text(l10n.sqliteFile),
          subtitle: SelectableText(storage.activePath),
        ),
        ListTile(
          leading: const Icon(Icons.folder_open_outlined),
          title: Text(l10n.chooseFolder),
          subtitle: Text(l10n.databaseCopyAfterRestart),
          onTap: _busy ? null : () => _change(),
        ),
        if (!p.equals(
          storage.activePath,
          p.join(storage.defaultDirectory.path, databaseFileName),
        ))
          ListTile(
            leading: const Icon(Icons.restore),
            title: Text(l10n.useDefaultDatabaseFolder),
            onTap: _busy
                ? null
                : () => _change(directory: storage.defaultDirectory.path),
          ),
        if (storage.pendingPath case final path?)
          ListTile(
            title: Text(l10n.databaseLocationAfterRestart),
            subtitle: Text(path),
            trailing: IconButton(
              tooltip: l10n.cancelDatabaseMove,
              icon: const Icon(Icons.close),
              onPressed: _busy ? null : () => _change(cancel: true),
            ),
          ),
        if (error != null)
          ListTile(
            leading: const Icon(Icons.error_outline),
            title: Text(l10n.databaseFolderChangeFailed),
            subtitle: Text(error),
          ),
      ],
    );
  }
}
