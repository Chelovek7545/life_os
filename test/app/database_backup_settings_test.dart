import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database_backups.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/features/settings/database_backup_settings.dart';
import 'package:life_os/l10n/app_localizations.dart';

class _Entry extends Fake implements DatabaseBackup {
  @override
  String get path => 'snapshot.sqlite';
  @override
  int get size => 100000;
  @override
  BackupKind get kind => BackupKind.manual;
  @override
  int get version => 19;
  @override
  DateTime get created => DateTime(2026, 1, 1);
}

class _History extends Fake implements DatabaseBackups {
  final entries = <DatabaseBackup>[];
  @override
  String get directory => '/Pulse/Backups/SQLite';
  @override
  Future<List<DatabaseBackup>> list() async => entries;
  @override
  Future<DatabaseBackup> create(BackupKind kind, {int? expectedVersion}) async {
    expect(kind, BackupKind.manual);
    entries.add(_Entry());
    return entries.single;
  }

  @override
  Future<void> delete(String path) async =>
      entries.removeWhere((e) => e.path == path);
}

class _Storage extends Fake implements DatabaseStorage {
  @override
  bool get importPending => false;
  @override
  final _History backups = _History();
  @override
  String? pendingRestore;
  @override
  String? get pendingPath => null;
  @override
  Future<void> scheduleRestore(String? path) async {
    pendingRestore = path;
  }
}

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'manual snapshot, restore confirmation, cancellation and deletion on narrow screens',
    (tester) async {
      tester.view.physicalSize = const Size(340, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = _Storage();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: DatabaseBackupSettings(storage: storage)),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Открыть резервные копии'));
      await tap(tester, find.text('Создать копию'));
      expect(find.text('Копия создана и проверена'), findsOneWidget);
      expect(find.textContaining('Схема 19'), findsOneWidget);
      await tap(tester, find.text('Восстановить'));
      expect(storage.pendingRestore, isNull);
      await tap(tester, find.widgetWithText(FilledButton, 'Восстановить'));
      expect(storage.pendingRestore, 'snapshot.sqlite');
      await tap(tester, find.text('Отменить восстановление'));
      expect(storage.pendingRestore, isNull);
      await tap(tester, find.byIcon(Icons.delete_outline_rounded));
      expect(storage.backups.entries, hasLength(1));
      await tap(tester, find.widgetWithText(FilledButton, 'Удалить'));
      expect(storage.backups.entries, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'startup recovery never opens the database or offers to delete snapshots',
    (tester) async {
      final storage = _Storage();
      storage.backups.entries.add(_Entry());
      var restart = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  restart = await showDatabaseBackups(
                    context,
                    storage,
                    recovery: true,
                  );
                },
                child: const Text('Recover'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Recover'));
      expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
      expect(find.text('Back up now'), findsNothing);
      await tap(tester, find.text('Restore'));
      await tap(tester, find.widgetWithText(FilledButton, 'Restore and start'));
      expect(storage.pendingRestore, 'snapshot.sqlite');
      expect(restart, isTrue);
      expect(find.byType(Dialog), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
