import 'dart:io' show FileSystemException;

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:life_os/app.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/features/settings/settings_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final DependencyContainer container;
  try {
    container = await _initializeApp();
  } catch (error) {
    runApp(_StartupFailure(error: error));
    return;
  }
  runApp(MyApp(diContainer: container));
}

bool get _canChooseDatabase =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux);

Future<DependencyContainer> _initializeApp({String? databasePath}) async {
  await SettingsService.init();
  final databaseStorage = kIsWeb
      ? null
      : await DatabaseStorage.prepare(existingPath: databasePath);
  final container = DependencyContainer(databaseStorage: databaseStorage);
  try {
    await container.init();
    if (_canChooseDatabase) await databaseStorage?.rememberOpenedPath();
  } catch (error, stack) {
    try {
      await container.dispose();
    } catch (cleanupError) {
      debugPrint('Startup cleanup failed: $cleanupError');
    }
    final cause = error is DriftRemoteException ? error.remoteCause : error;
    if (cause is DatabaseFileUnavailable) {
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

  Future<DependencyContainer?> _chooseDatabase() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'SQLite', extensions: ['sqlite', 'sqlite3', 'db']),
      ],
      confirmButtonText: 'Открыть',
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
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  const Text('Не удалось запустить Pulse'),
                  SelectableText(
                    error is DatabaseFileUnavailable
                        ? '${error.message}\n${error.path}'
                        : error.toString(),
                  ),
                  if (_canChooseDatabase &&
                      (error is DatabaseFileUnavailable ||
                          widget.error is DatabaseFileUnavailable))
                    FilledButton(
                      onPressed: retrying
                          ? null
                          : () => setState(() {
                              _retry = _chooseDatabase();
                            }),
                      child: const Text('Выбрать файл базы данных'),
                    ),
                  FilledButton(
                    onPressed: retrying
                        ? null
                        : () => setState(() {
                            _retry = _initializeApp();
                          }),
                    child: Text(retrying ? 'Запускаем…' : 'Повторить'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
