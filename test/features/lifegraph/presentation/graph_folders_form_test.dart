import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_folders_form.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:lifegraph_plugin/graph_storage_settings.dart';

void main() {
  testWidgets('local storage chooses one folder and hides per-category paths', (
    tester,
  ) async {
    GraphStorageTarget? saved;
    var folderSaves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GraphFoldersForm(
              initial: const VaultFolders(),
              listFolders: () async => [],
              save: (_) async {
                folderSaves++;
              },
              saveTarget: (value) async {
                saved = value;
              },
              pickDirectory: () async => r'C:\Pulse',
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('graph-storage-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('В папке Pulse на компьютере').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('graph-folder-0')), findsNothing);
    await tester.tap(find.byTooltip('Выбрать папку Pulse'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сохранить папки'));
    await tester.tap(find.text('Сохранить папки'));
    await tester.pumpAndSettle();
    expect(saved!.mode, GraphStorageMode.local);
    expect(saved!.localPath, r'C:\Pulse');
    expect(folderSaves, 0);
  });
  testWidgets('device storage replaces the old manually selected folder', (
    tester,
  ) async {
    GraphStorageTarget? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GraphFoldersForm(
            initial: const VaultFolders(),
            initialTarget: const GraphStorageTarget(
              mode: GraphStorageMode.local,
              localPath: '/storage/emulated/0/Pulse',
            ),
            listFolders: () async => [],
            save: (_) async {},
            saveTarget: (target) async => saved = target,
            localAppDirectory: () async => '/data/user/0/app/app_flutter/Pulse',
          ),
        ),
      ),
    );

    expect(find.text('В хранилище Pulse на устройстве'), findsOneWidget);
    expect(find.byKey(const ValueKey('graph-local-root')), findsNothing);
    await tester.tap(find.text('Сохранить папки'));
    await tester.pumpAndSettle();

    expect(saved?.mode, GraphStorageMode.local);
    expect(saved?.localPath, '/data/user/0/app/app_flutter/Pulse');
  });
  test('storage mode and single root survive settings reload', () async {
    final previous = SettingsService.graphStorageTarget.value;
    SharedPreferences.setMockInitialValues({});
    try {
      const target = GraphStorageTarget(
        mode: GraphStorageMode.local,
        localPath: r'C:\Pulse',
      );
      await SettingsService.setGraphStorageTarget(target);
      SettingsService.graphStorageTarget.value = const GraphStorageTarget();
      await SettingsService.init();
      expect(
        SettingsService.graphStorageTarget.value.toJson(),
        target.toJson(),
      );
    } finally {
      SettingsService.graphStorageTarget.value = previous;
    }
  });
  testWidgets(
    'a shared folder is required and cancellation keeps the current choice',
    (tester) async {
      const folder = GraphStorageTarget(
        mode: GraphStorageMode.sharedFolder,
        localPath: '/.pulse-android-folder/identifier',
        folderName: 'Мой vault',
      );
      GraphStorageTarget? saved;
      var pickerCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GraphFoldersForm(
              initial: const VaultFolders(),
              listFolders: () async => [],
              save: (_) async {},
              saveTarget: (target) async => saved = target,
              pickSharedFolder: () async => ++pickerCalls == 1 ? folder : null,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('graph-storage-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('В выбранной папке').last);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Сохранить папки');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(find.text('Выбрать папку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Мой vault'));
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved, same(folder));
      expect(
        GraphStorageTarget.fromJson(folder.toJson()).toJson(),
        folder.toJson(),
      );
    },
  );
  testWidgets(
    'folder browser selects a directory and form saves each category',
    (tester) async {
      VaultFolders? saved;
      final locale = ValueNotifier(const Locale('ru'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: locale,
          child: Scaffold(
            body: SingleChildScrollView(
              child: GraphFoldersForm(
                initial: const VaultFolders(),
                listFolders: () async => ['', 'Life/Boards'],
                save: (value) async {
                  saved = value;
                },
              ),
            ),
          ),
          builder: (_, language, child) => MaterialApp(
            locale: language,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: child,
          ),
        ),
      );
      await tester.tap(find.byTooltip('Выбрать папку').first);
      await tester.pumpAndSettle();
      expect(find.text('Папка внутри vault'), findsOneWidget);
      locale.value = const Locale('en');
      await tester.pumpAndSettle();
      expect(find.text('Folder inside the vault'), findsOneWidget);
      expect(find.text('Vault root'), findsOneWidget);
      await tester.tap(find.text('Life/Boards'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('graph-folder-1')),
        'Notes',
      );
      await tester.ensureVisible(find.text('Save folders'));
      await tester.tap(find.text('Save folders'));
      await tester.pumpAndSettle();
      expect(find.text('Folders saved'), findsOneWidget);
      expect(saved!.boards, 'Life/Boards');
      expect(saved!.notes, 'Notes');
      expect(saved!.backups, 'Pulse/Backups');
    },
  );
  testWidgets('folder failures are shown without claiming success', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GraphFoldersForm(
              initial: const VaultFolders(),
              listFolders: () async => [],
              save: (_) async => throw StateError('folder collision'),
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Сохранить папки'));
    await tester.tap(find.text('Сохранить папки'));
    await tester.pumpAndSettle();
    expect(find.textContaining('folder collision'), findsOneWidget);
    expect(find.text('Папки сохранены'), findsNothing);
  });
  test('storage folders survive settings reload', () async {
    final previous = SettingsService.graphFolders.value;
    SharedPreferences.setMockInitialValues({});
    try {
      const folders = VaultFolders(
        boards: 'Life',
        notes: 'Notes',
        exports: '',
        backups: 'Backup',
      );
      await SettingsService.setGraphFolders(folders);
      SettingsService.graphFolders.value = const VaultFolders();
      await SettingsService.init();
      expect(SettingsService.graphFolders.value.toJson(), folders.toJson());
    } finally {
      SettingsService.graphFolders.value = previous;
    }
  });
  test(
    'existing Obsidian folder preferences migrate without resetting paths',
    () async {
      final previous = SettingsService.graphFolders.value;
      const old = VaultFolders(
        boards: 'My Boards',
        notes: 'My Notes',
        exports: 'Out',
        backups: 'Copies',
      );
      SharedPreferences.setMockInitialValues({
        'obsidian_folders_v1': jsonEncode(old.toJson()),
      });
      try {
        await SettingsService.init();
        expect(SettingsService.graphFolders.value.toJson(), old.toJson());
        await SettingsService.setGraphFolders(
          const VaultFolders(boards: 'New Boards'),
        );
        await SettingsService.init();
        expect(SettingsService.graphFolders.value.boards, 'New Boards');
        expect(
          (await SharedPreferences.getInstance()).getString(
            'obsidian_folders_v1',
          ),
          jsonEncode(old.toJson()),
        );
      } finally {
        SettingsService.graphFolders.value = previous;
      }
    },
  );
}
