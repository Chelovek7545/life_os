import 'dart:io' show FileSystemException;

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:life_os/app.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/core/database/database_backups.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/settings/database_backup_settings.dart';
import 'package:life_os/features/sync/data/sync_network_settings.dart';
import 'package:life_os/features/sync/data/secure_sync_secrets.dart';
import 'package:life_os/features/settings/windows_graph_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/l10n.dart';

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  final DependencyContainer container;
  try {
    container = await _initializeApp();
  } catch (error) {
    runApp(_StartupFailure(error: error));
    return;
  }
  runApp(
    MyApp(diContainer: container, showWelcome: arguments.contains('--welcome')),
  );
}

bool get _canChooseDatabase =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux);

Future<DependencyContainer> _initializeApp({String? databasePath}) async {
  Future<void> pauseSync() async {
    const network = AppSyncNetworkSettings();
    final current = await network.read();
    await network.write((address: current.address, listening: false));
  }

  final preferences = await SharedPreferences.getInstance();
  if (!kIsWeb &&
      databasePath == null &&
      PulseArchive.needsStartup(preferences)) {
    try {
      await PulseArchive.applyPending(
        preferences,
        await DatabaseStorage.forRecovery(),
        pauseSync,
      );
    } catch (error, stack) {
      Error.throwWithStackTrace(ArchiveImportFailure(error), stack);
    }
  }
  final legacyGraphPreferences = await legacyWindowsGraphPreferences(
    preferences,
  );
  await SettingsService.init();
  final databaseStorage = kIsWeb
      ? null
      : await DatabaseStorage.prepare(
          existingPath: databasePath,
          pauseSync: pauseSync,
        );
  if (const bool.fromEnvironment('ENABLE_SYNC', defaultValue: true)) {
    await databaseStorage?.repairLegacyImport(
      readDeviceId: SecureSyncSecrets().readDeviceId,
      pauseSync: pauseSync,
    );
  }
  final container = DependencyContainer(
    databaseStorage: databaseStorage,
    legacyGraphPreferences: legacyGraphPreferences,
  );
  try {
    await container.init();
    if (_canChooseDatabase) await databaseStorage?.rememberOpenedPath();
  } catch (error, stack) {
    try {
      await container.dispose();
    } catch (cleanupError) {
      debugPrint('Startup cleanup failed: $cleanupError');
    }
    final cause = DatabaseStorage.causeOf(error);
    if (cause is DatabaseFileUnavailable || cause is MigrationFailure) {
      Error.throwWithStackTrace(cause, stack);
    }
    if (databaseStorage != null &&
        (cause is SqliteException ||
            (error is DriftRemoteException && cause is FileSystemException))) {
      final message = cause is SqliteException
          ? cause.message
          : (cause as FileSystemException).message;
      Error.throwWithStackTrace(
        DatabaseFileUnavailable(
          'Не удалось открыть базу данных Pulse. $message',
          databaseStorage.activePath,
          reason: DatabaseFileFailure.openFailed,
          details: message,
        ),
        stack,
      );
    }
    rethrow;
  }
  return container;
}

class _StartupFailure extends StatefulWidget {
  const _StartupFailure({required this.error});

  final Object error;

  @override
  State<_StartupFailure> createState() => _StartupFailureState();
}

class _StartupFailureState extends State<_StartupFailure> {
  Future<DependencyContainer?>? _retry;

  Future<void> _recover(BuildContext context) async {
    try {
      final storage = await DatabaseStorage.forRecovery();
      if (!context.mounted) return;
      final selected = await showDatabaseBackups(
        context,
        storage,
        recovery: true,
      );
      if (mounted && selected) setState(() => _retry = _initializeApp());
    } catch (error) {
      if (mounted) setState(() => _retry = Future.error(error));
    }
  }

  Future<DependencyContainer?> _chooseDatabase(String confirmLabel) async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'SQLite', extensions: ['sqlite', 'sqlite3', 'db']),
      ],
      confirmButtonText: confirmLabel,
    );
    if (file == null || !mounted) return null;
    return _initializeApp(databasePath: file.path);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DependencyContainer?>(
    future: _retry,
    builder: (context, snapshot) {
      if (snapshot.data case final container?) {
        return MyApp(diContainer: container);
      }
      final retrying = snapshot.connectionState == ConnectionState.waiting;
      final error = snapshot.error ?? widget.error;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: SettingsService.locale.value,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.dark(),
        home: Builder(
          builder: (context) {
            final l10n = context.l10n;
            final String errorText;
            if (error is ArchiveImportFailure) {
              errorText = '${l10n.archiveFailed}\n$error';
            } else if (error is MigrationFailure) {
              errorText = [
                error.backupReady
                    ? l10n.dbMigrationFailed
                    : l10n.dbMigrationBlocked,
                error.toString(),
              ].join('\n');
            } else if (error is DatabaseFileUnavailable) {
              final message = switch (error.reason) {
                DatabaseFileFailure.inaccessible => l10n.databaseInaccessible,
                DatabaseFileFailure.invalidPath => l10n.databaseInvalidPath,
                DatabaseFileFailure.newerVersion => l10n.databaseNewerVersion,
                DatabaseFileFailure.invalidFile => l10n.databaseInvalidFile,
                DatabaseFileFailure.openFailed =>
                  l10n.startupDatabaseUnavailable,
              };
              errorText = [message, ?error.details, ?error.path].join('\n');
            } else {
              errorText = error.toString();
            }
            return Scaffold(
              body: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      Text(l10n.startupFailed),
                      SelectableText(errorText),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: retrying ? null : () => _recover(context),
                          icon: const Icon(Icons.restore),
                          label: Text(l10n.backups),
                        ),
                      if (_canChooseDatabase &&
                          (error is DatabaseFileUnavailable ||
                              widget.error is DatabaseFileUnavailable))
                        FilledButton(
                          onPressed: retrying
                              ? null
                              : () => setState(() {
                                  _retry = _chooseDatabase(l10n.openFile);
                                }),
                          child: Text(l10n.selectDatabaseFile),
                        ),
                      FilledButton(
                        onPressed: retrying
                            ? null
                            : () => setState(() {
                                _retry = _initializeApp();
                              }),
                        child: Text(retrying ? l10n.startingApp : l10n.retry),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
