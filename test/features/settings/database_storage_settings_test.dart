import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/features/settings/database_storage_settings.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/today_composition_test.dart' show pumpStorage;

void main() {
  testWidgets(
    'database conflict dialog follows the locale and schedules a copy',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = (await tester.runAsync(() async {
        final root = await Directory.systemTemp.createTemp(
          'pulse-db-settings-',
        );
        addTearDown(() async {
          if (!p.isWithin(
            await Directory.systemTemp.resolveSymbolicLinks(),
            await root.resolveSymbolicLinks(),
          )) {
            throw StateError('Invalid test path');
          }
          await root.delete(recursive: true);
        });
        final folders = [
          await Directory(p.join(root.path, 'default')).create(),
          await Directory(p.join(root.path, 'active')).create(),
        ];
        for (final folder in folders) {
          final db = AppDatabase(
            NativeDatabase(File(p.join(folder.path, databaseFileName))),
          );
          try {
            await db.select(db.tasks).get();
          } finally {
            await db.close();
          }
        }
        return DatabaseStorage.prepare(
          defaultDirectory: folders.first,
          existingPath: p.join(folders.last.path, databaseFileName),
        );
      }))!;
      final locale = ValueNotifier(const Locale('ru'));
      addTearDown(locale.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: locale,
          child: Scaffold(body: DatabaseStorageSettings(storage: storage)),
          builder: (_, language, child) => MaterialApp(
            locale: language,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: child,
          ),
        ),
      );
      await tester.runAsync(
        () => tester.tap(find.text('Использовать папку по умолчанию')),
      );
      await pumpStorage(tester);
      expect(find.text('Имя tasks.sqlite уже занято'), findsOneWidget);

      locale.value = const Locale('en');
      await tester.pumpAndSettle();
      expect(find.text('tasks.sqlite already exists'), findsOneWidget);
      expect(find.textContaining('tasks-2.sqlite'), findsOneWidget);
      expect(find.text('Overwrite'), findsOneWidget);
      expect(find.text('Import'), findsOneWidget);
      final activePath = storage.activePath;

      await tester.runAsync(() => tester.tap(find.text('Make a copy')));
      await pumpStorage(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Location after restart'), findsOneWidget);
      expect(p.basename(storage.pendingPath!), 'tasks-2.sqlite');
      expect(storage.activePath, activePath);
      await tester.runAsync(
        () => tester.tap(find.byTooltip('Cancel database move')),
      );
      await pumpStorage(tester);
      expect(storage.pendingPath, isNull);
    },
  );
}
