import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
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
        confirmButtonText: 'Выбрать',
      );
    }

    final support = await getApplicationSupportDirectory();
    final external = platform == TargetPlatform.android
        ? await getExternalStorageDirectories() ?? []
        : const [];
    final folders = {
      storage.defaultDirectory.path: 'Папка по умолчанию',
      if (!p.equals(support.path, storage.defaultDirectory.path))
        support.path: 'Папка поддержки приложения',
      for (final directory in external)
        directory.path: 'Внешнее хранилище приложения',
    };
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Папка базы данных'),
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
      ),
    );
  }

  Future<DatabaseFolderAction?> _chooseConflictAction(
    DatabaseFolderConflict conflict,
  ) => showDialog<DatabaseFolderAction>(
    context: context,
    builder: (dialogContext) {
      void choose(DatabaseFolderAction action) =>
          Navigator.pop(dialogContext, action);
      return AlertDialog(
        title: const Text('Имя tasks.sqlite уже занято'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(conflict.directory),
              const SizedBox(height: 12),
              Text(
                conflict.canReplace
                    ? 'Перезаписать — заменить tasks.sqlite текущей базой.'
                    : 'Сейчас tasks.sqlite нельзя заменить.',
              ),
              const SizedBox(height: 8),
              Text(
                'Сделать копию — сохранить текущую базу как ${conflict.copyFileName} рядом.',
              ),
              if (conflict.canImport) ...[
                const SizedBox(height: 8),
                const Text(
                  'Импортировать — открыть данные из существующего tasks.sqlite без объединения баз.',
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Выбранное действие выполнится при следующем запуске.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: conflict.canReplace
                ? () => choose(DatabaseFolderAction.replace)
                : null,
            child: const Text('Перезаписать'),
          ),
          TextButton(
            onPressed: conflict.canImport
                ? () => choose(DatabaseFolderAction.useExisting)
                : null,
            child: const Text('Импортировать'),
          ),
          FilledButton(
            onPressed: () => choose(DatabaseFolderAction.copy),
            child: const Text('Сделать копию'),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.storage_outlined),
          title: const Text('Файл SQLite'),
          subtitle: SelectableText(storage.activePath),
        ),
        ListTile(
          leading: const Icon(Icons.folder_open_outlined),
          title: const Text('Выбрать папку'),
          subtitle: const Text(
            'Текущая база будет скопирована при следующем запуске.',
          ),
          onTap: _busy ? null : () => _change(),
        ),
        if (!p.equals(
          storage.activePath,
          p.join(storage.defaultDirectory.path, databaseFileName),
        ))
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Использовать папку по умолчанию'),
            onTap: _busy
                ? null
                : () => _change(directory: storage.defaultDirectory.path),
          ),
        if (storage.pendingPath case final path?)
          ListTile(
            title: const Text('Расположение после перезапуска'),
            subtitle: Text(path),
            trailing: IconButton(
              tooltip: 'Отменить перенос',
              icon: const Icon(Icons.close),
              onPressed: _busy ? null : () => _change(cancel: true),
            ),
          ),
        if (error != null)
          ListTile(
            leading: const Icon(Icons.error_outline),
            title: const Text('Не удалось изменить папку SQLite'),
            subtitle: Text(error),
          ),
      ],
    );
  }
}
