import 'dart:io';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:life_os/core/database/database_backups.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:path_provider/path_provider.dart';

class DatabaseBackupSettings extends StatefulWidget {
  const DatabaseBackupSettings({
    super.key,
    required this.storage,
    this.exportArchive,
  });
  final Future<File> Function(Directory)? exportArchive;
  final DatabaseStorage storage;
  @override
  State<DatabaseBackupSettings> createState() => _DatabaseBackupSettingsState();
}

class _DatabaseBackupSettingsState extends State<DatabaseBackupSettings> {
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.settings_backup_restore_rounded),
    title: Text(context.l10n.dbBackupOpen),
    subtitle: Text(
      widget.storage.pendingRestore == null
          ? context.l10n.dbBackupProtected
          : context.l10n.dbBackupPending,
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () async {
      await showDatabaseBackups(
        context,
        widget.storage,
        exportArchive: widget.exportArchive,
      );
      if (mounted) setState(() {});
    },
  );
}

Future<bool> showDatabaseBackups(
  BuildContext context,
  DatabaseStorage storage, {
  bool recovery = false,
  Future<File> Function(Directory)? exportArchive,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _History(
        storage: storage,
        recovery: recovery,
        exportArchive: exportArchive,
      ),
    ) ??
    false;

class _History extends StatefulWidget {
  const _History({
    required this.storage,
    required this.recovery,
    this.exportArchive,
  });
  final Future<File> Function(Directory)? exportArchive;
  final DatabaseStorage storage;
  final bool recovery;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  DatabaseStorage get storage => widget.storage;
  DatabaseBackups get archive => storage.backups;
  List<DatabaseBackup> _entries = const [];
  bool _busy = false;
  String? _error;
  bool _created = false;
  bool _exported = false;
  bool _processing = false;
  static const _type = XTypeGroup(
    label: 'ZIP',
    extensions: ['zip'],
    mimeTypes: ['application/zip'],
    uniformTypeIdentifiers: ['public.zip-archive'],
  );

  Future<void> _export() async {
    final temp = await (await getTemporaryDirectory()).createTemp(
      'pulse-export-',
    );
    try {
      final file = await widget.exportArchive!(temp);
      final name =
          'Pulse-${DateFormat("yyyyMMdd-HHmmss").format(DateTime.now())}.zip';
      if (Platform.isAndroid) {
        _exported =
            await const MethodChannel(
              'pulse/graph_folder_picker',
            ).invokeMethod<String>('saveExport', {
              'archive': file.path,
              'name': name,
              'mime': 'application/zip',
            }) !=
            null;
      } else if (Platform.isIOS) {
        _exported =
            await const MethodChannel(
              'pulse/archives',
            ).invokeMethod<bool>('export', file.path) ??
            false;
      } else {
        final output = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: const [_type],
        );
        if (output == null) return;
        final destination = await File(output.path).create(exclusive: true);
        try {
          await file.openRead().pipe(destination.openWrite());
        } catch (_) {
          await destination.delete();
          rethrow;
        }
        _exported = true;
      }
    } finally {
      await temp.delete(recursive: true);
    }
  }

  Future<void> _import() async {
    final l = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l.archiveImport),
        content: Text(l.archivePrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.archiveImport),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final path = Platform.isAndroid
        ? await const MethodChannel(
            'pulse/graph_folder_picker',
          ).invokeMethod<String>('openArchive')
        : (await openFile(acceptedTypeGroups: const [_type]))?.path;
    if (path == null) return;
    final file = File(path);
    try {
      await PulseArchive.schedule(
        file,
        storage,
        await SharedPreferences.getInstance(),
      );
    } finally {
      if (Platform.isAndroid && await file.exists()) await file.delete();
    }
  }

  Future<void> _archiveOperation(Future<void> Function() action) async {
    _processing = true;
    await _run(action);
    _processing = false;
    if (mounted && widget.recovery && _error == null && storage.importPending) {
      Navigator.pop(context, true);
    }
  }

  @override
  void initState() {
    super.initState();
    _run(() async {});
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _created = false;
      _exported = false;
    });
    try {
      await action();
      _entries = await archive.list();
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseRoot() async {
    final platform = Theme.of(context).platform;
    final l = context.l10n;
    String? value;
    if ([TargetPlatform.windows, TargetPlatform.linux].contains(platform)) {
      value = await getDirectoryPath(
        initialDirectory: archive.root,
        confirmButtonText: l.choose,
      );
    } else {
      final support = await getApplicationSupportDirectory();
      final external = platform == TargetPlatform.android
          ? await getExternalStorageDirectories()
          : null;
      if (!mounted) return;
      final options = {
        storage.defaultDirectory.path: l.defaultStorageFolder,
        support.path: l.applicationSupportFolder,
        if (external != null)
          for (final folder in external)
            folder.path: l.externalApplicationStorage,
      };
      value = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(l.dbBackupFolder),
          children: [
            for (final entry in options.entries)
              ListTile(
                title: Text(entry.value),
                subtitle: Text(entry.key),
                onTap: () => Navigator.pop(ctx, entry.key),
              ),
          ],
        ),
      );
    }
    if (value != null) await archive.useRoot(value);
  }

  String _describe(DatabaseBackup entry) {
    final l = context.l10n;
    final kind = switch (entry.kind) {
      BackupKind.manual => l.dbBackupManual,
      BackupKind.migration => l.dbBackupMigration,
      BackupKind.recovery => l.dbBackupRecovery,
    };
    final size = entry.size < 1048576
        ? '${(entry.size / 1024).ceil()} KiB'
        : '${(entry.size / 1048576).toStringAsFixed(1)} MiB';
    return '$kind · ${l.dbBackupSchema} ${entry.version} · $size';
  }

  String _date(DatabaseBackup entry) => DateFormat.yMMMd(
    Localizations.localeOf(context).languageCode,
  ).add_Hms().format(entry.created);

  Future<void> _confirm(DatabaseBackup entry, {required bool remove}) async {
    final l = context.l10n;
    final label = remove
        ? l.delete
        : widget.recovery
        ? l.dbBackupRetry
        : l.dbBackupRestore;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        scrollable: true,
        content: Text(
          '${_date(entry)}\n${_describe(entry)}\n\n${remove
              ? l.dbBackupDelete
              : widget.recovery
              ? l.dbBackupRecoverNow
              : l.dbBackupPrompt}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      if (remove) {
        await archive.delete(entry.path);
      } else {
        await storage.scheduleRestore(entry.path);
      }
    });
    if (mounted &&
        !remove &&
        widget.recovery &&
        storage.pendingRestore == entry.path &&
        _error == null) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pending = storage.pendingRestore;
    final moving = storage.pendingPath != null;
    final portable = widget.exportArchive != null || widget.recovery;
    final importing = portable && storage.importPending;
    final color = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  l.backups,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                trailing: IconButton(
                  tooltip: l.close,
                  icon: const Icon(Icons.close),
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                ),
              ),
              if (_busy)
                const LinearProgressIndicator()
              else
                const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  children: [
                    if (portable) ...[
                      Text(
                        l.archiveTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l.archiveHelp,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      if (importing) ...[
                        Text(l.archivePending),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  () async => PulseArchive.cancel(
                                    await SharedPreferences.getInstance(),
                                    storage.defaultDirectory,
                                  ),
                                ),
                          child: Text(l.archiveCancel),
                        ),
                      ] else
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (widget.exportArchive != null)
                              FilledButton.icon(
                                icon: const Icon(Icons.archive_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => _archiveOperation(_export),
                                label: Text(l.archiveExport),
                              ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.unarchive_outlined),
                              onPressed: _busy || moving || pending != null
                                  ? null
                                  : () => _archiveOperation(_import),
                              label: Text(l.archiveImport),
                            ),
                          ],
                        ),
                      if (_processing && _busy) Text(l.archiveBusy),
                      if (_exported) Text(l.archiveSaved),
                      const Divider(height: 26),
                    ],
                    Text(
                      l.dbBackupManage,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(l.dbBackupHelp),
                    const SizedBox(height: 6),
                    Text(
                      l.dbBackupScope,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    if (!widget.recovery)
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: Text(l.dbBackupCreate),
                        onPressed: _busy
                            ? null
                            : () => _run(() async {
                                await archive.create(BackupKind.manual);
                                _created = true;
                              }),
                      ),
                    if (_created)
                      Text(l.dbBackupUpdated, textAlign: TextAlign.center),
                    if (_error != null)
                      SelectableText(
                        '${l.dbBackupFailed}\n$_error',
                        style: TextStyle(color: color.error),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.dbBackupFolder),
                      subtitle: Text(archive.directory),
                      trailing: const Icon(Icons.folder_open_outlined),
                      onTap: _busy || pending != null
                          ? null
                          : () => _run(_chooseRoot),
                    ),
                    if (moving) ...[
                      Text(l.dbBackupMove),
                      if (widget.recovery)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _run(() => storage.schedule(null)),
                          child: Text(l.cancelDatabaseMove),
                        ),
                    ],
                    if (pending != null) ...[
                      Text(
                        l.dbBackupPending,
                        style: TextStyle(color: color.primary),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(() => storage.scheduleRestore(null)),
                        child: Text(l.dbBackupCancel),
                      ),
                    ],
                    const Divider(),
                    Text(
                      l.dbBackupHistory,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (!_busy && _entries.isEmpty) Text(l.dbBackupEmpty),
                    for (final entry in _entries)
                      Card(
                        key: ValueKey(entry.path),
                        color: pending == entry.path
                            ? color.secondaryContainer
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 8, 2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _date(entry),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                _describe(entry),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TextButton.icon(
                                    icon: const Icon(
                                      Icons.restore_rounded,
                                      size: 18,
                                    ),
                                    label: Text(l.dbBackupRestore),
                                    onPressed:
                                        _busy ||
                                            moving ||
                                            pending != null ||
                                            importing
                                        ? null
                                        : () => _confirm(entry, remove: false),
                                  ),
                                  if (!widget.recovery)
                                    IconButton(
                                      tooltip: l.delete,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                      ),
                                      onPressed: _busy || pending == entry.path
                                          ? null
                                          : () => _confirm(entry, remove: true),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
