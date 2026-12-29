import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:life_os/app.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/sync/presentation/sync_quick_action.dart';
import 'package:life_os/features/sync/presentation/sync_settings_panel.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:habits_api/habits_api.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/habits/data/habit_model_extension.dart';
import 'package:life_os/features/habits/data/habits_dao.dart';
import 'package:life_os/features/sync/data/drift_sync_store.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_plugin/sync_logic.dart';
import 'package:sync_plugin/sync_native.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:path/path.dart' as p;
import '../support/test_app.dart' show disposeTestApp;
import 'today_composition_test.dart' show pumpStorage;

class _Secrets implements SyncSecretStore {
  String? value;
  int reads = 0;
  @override
  Future<String?> read() async {
    reads++;
    return value;
  }

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}

class _DelayedSecrets extends _Secrets {
  final reading = Completer<void>();
  final result = Completer<String?>();

  @override
  Future<String?> read() {
    reading.complete();
    return result.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('sync stays in the navigation on every screen and orientation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final app = (await tester.runAsync(() async {
      final app = DependencyContainer(
        database: AppDatabase(NativeDatabase.memory()),
        enableTelegram: false,
        enableObsidian: false,
        enableSync: true,
        syncSecrets: _Secrets(),
        syncOptions: LanSyncOptions(addressProvider: () async => const []),
      );
      await app.init();
      return app;
    }))!;
    await tester.pumpWidget(MyApp(diContainer: app));
    app.navigation.open('pulse');
    await pumpStorage(tester);
    final sync = find.byType(SyncQuickAction);
    final settings = find.byType(SettingsButton);
    expect(sync, findsOneWidget);
    expect(
      tester.getRect(sync).bottom,
      lessThanOrEqualTo(tester.getRect(settings).top),
    );
    expect(tester.getCenter(sync).dx, tester.getCenter(settings).dx);
    expect(tester.getCenter(sync).dx, lessThan(80));
    app.navigation.open('tasks');
    await tester.pumpAndSettle();
    expect(sync, findsOneWidget);
    expect(tester.getCenter(sync).dx, tester.getCenter(settings).dx);
    app.navigation.open('pulse');
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    expect(sync, findsOneWidget);
    expect(tester.getRect(sync).top, greaterThan(700));
    app.navigation.open('projects');
    await pumpStorage(tester);
    expect(sync, findsOneWidget);
    final l10n = tester.element(sync).l10n;
    await tester.tap(sync);
    await pumpStorage(tester);
    tester.view.physicalSize = const Size(1200, 800);
    await pumpStorage(tester);
    final panelSettings = find.byTooltip(l10n.settings).last;
    expect(find.text(l10n.syncReopenPanel), findsNothing);
    await tester.tap(panelSettings);
    await pumpStorage(tester);
    expect(find.byType(SyncSettingsPanel), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await disposeTestApp(tester, app);
  });

  Iterable<String> syncActions(DependencyContainer app) => app.ui
      .actionsFor(PluginActionLocation.navigationRail)
      .map((action) => action.id)
      .where((id) => id.startsWith('sync.'));

  test('the app starts while Windows sync storage is still loading', () async {
    SharedPreferences.setMockInitialValues({});
    final secrets = _DelayedSecrets();
    final app = DependencyContainer(
      database: AppDatabase(NativeDatabase.memory()),
      enableTelegram: false,
      enableObsidian: false,
      enableSync: true,
      syncSecrets: secrets,
      syncOptions: LanSyncOptions(addressProvider: () async => const []),
    );
    addTearDown(() async {
      if (!secrets.result.isCompleted) secrets.result.complete('{}');
      await app.dispose();
    });

    final starting = app.init();
    await secrets.reading.future;
    await starting.timeout(const Duration(seconds: 2));
    expect(app.ui.screens, isNotEmpty);
    expect(app.syncPlugin!.state.busy, isTrue);
    final task = Task.blank();
    await app.tasksRepository.addTask(task);
    expect(await app.tasksRepository.getById(task.id), isNotNull);

    final ready = app.syncPlugin!.states.firstWhere((state) => !state.busy);
    secrets.result.complete('{}');
    final offline = await ready.timeout(const Duration(seconds: 2));
    expect(offline.error, contains('защищённое хранилище'));
    expect(offline.listening, isFalse);
  });

  test('an existing enrollment picks up habits from an older app', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    await DriftSyncStore(
      db,
    ).initialize('existing-dataset', deviceId: 'original');
    final oldDao = HabitsDao(db);
    final habit = Habit.create(
      title: 'Из старой версии',
      type: const AnytimeHabit(),
    );
    await oldDao.createHabit(habit.toDrift());
    await oldDao.setEntryStatus(
      habit.id,
      '2026-11-22',
      HabitEntryStatus.completed,
    );

    final app = DependencyContainer(
      database: db,
      enableSync: false,
      enableTelegram: false,
      enableObsidian: false,
    );
    addTearDown(app.dispose);
    await app.init();
    expect((await app.taskSyncStore.identity()).deviceId, 'original');
    expect(
      (await app.taskSyncStore.readFeed()).entries.map(
        (item) => item.revision.entityType,
      ),
      ['habit', 'habitEntry'],
    );
  });

  test(
    'a new independent canvas is discovered from the incoming journal',
    () async {
      SharedPreferences.setMockInitialValues({});
      final folder = await Directory.systemTemp.createTemp(
        'pulse_canvas_sync_',
      );
      addTearDown(() async {
        final resolved = await folder.resolveSymbolicLinks();
        if (!p.isWithin(
          await Directory.systemTemp.resolveSymbolicLinks(),
          resolved,
        )) {
          throw StateError('Invalid test directory');
        }
        await Directory(resolved).delete(recursive: true);
      });
      Future<DependencyContainer> device(String name) async {
        final app = DependencyContainer(
          database: AppDatabase(NativeDatabase.memory()),
          defaultGraphRoot: () async => p.join(folder.path, name),
          experimentalSyncDatasetId: 'canvas-dataset',
          enableTelegram: false,
          enableObsidian: false,
          enableSync: true,
          syncSecrets: _Secrets(),
        );
        addTearDown(app.dispose);
        await app.init();
        return app;
      }

      final first = await device('first');
      final second = await device('second');
      final canvas = await first.pulseScreenViewModel.createCanvas(
        title: 'Общая доска',
      );
      final editor = await first.pulseScreenViewModel.openCanvas(canvas);
      await editor.createNoteWithText(
        title: 'Заметка',
        text: 'Для второго устройства',
      );
      await first.syncPlugin!.reconcileSelectedFiles!({
        SyncSection.graph,
      }, afterReceive: false);
      final batch = await first.taskSyncStore.readFeed();
      expect(batch.entries.single.revision.entityType, 'canvasBoard');
      expect(second.pulseScreenViewModel.canvases, isEmpty);
      await second.taskSyncStore.receive(batch);
      await second.syncPlugin!.reconcileSelectedFiles!({
        SyncSection.graph,
      }, afterReceive: true);
      final copied = second.pulseScreenViewModel.canvases.single;
      expect(copied.id, canvas.id);
      expect(copied.title, canvas.title);
      expect(copied.cardCount, 1);
      final reopened = await second.pulseScreenViewModel.openCanvas(copied);
      expect(reopened.notes.single.text, contains('Для второго устройства'));
      await second.syncPlugin!.reconcileSelectedFiles!({
        SyncSection.graph,
      }, afterReceive: true);
      expect((await second.taskSyncStore.readFeed()).entries, hasLength(1));
    },
  );

  test('disabled sync has no UI, listener or credential access', () async {
    SharedPreferences.setMockInitialValues({});
    final secrets = _Secrets();
    final app = DependencyContainer(
      database: AppDatabase(NativeDatabase.memory()),
      enableSync: false,
      enableTelegram: false,
      enableObsidian: false,
      syncSecrets: secrets,
    );
    addTearDown(app.dispose);
    await app.init();
    expect(app.syncPlugin, isNull);
    expect(secrets.reads, 0);
    expect(syncActions(app), isEmpty);
    expect(app.ui.settings.any((s) => s.id == 'sync.local.settings'), isFalse);
    expect(await app.taskSyncStore.existingIdentity(), isNull);
  });
  test(
    'default application enables sync and omits Telegram, with explicit networking and enrollment',
    () async {
      SharedPreferences.setMockInitialValues({});
      final secrets = _Secrets();
      final cert = await generateSyncTlsIdentity('fixture');
      final app = DependencyContainer(
        database: AppDatabase(NativeDatabase.memory()),
        enableObsidian: false,
        syncSecrets: secrets,
        syncOptions: LanSyncOptions(
          port: 0,
          bindAddress: '127.0.0.1',
          identityFactory: (id) async =>
              SyncTlsMaterial(id, cert.certificatePem, cert.privateKeyPem),
        ),
      );
      addTearDown(app.dispose);
      await app.init();
      expect(app.localBotService, isNull);
      expect(app.plugins.states.containsKey('telegram'), isFalse);
      expect(app.ui.settings.any((s) => s.id == 'telegram.settings'), isFalse);
      expect(app.plugins.states.containsKey('sync.local'), isTrue);
      expect(app.ui.settings.any((s) => s.id == 'sync.local.settings'), isTrue);
      expect(syncActions(app), ['sync.local.navigation']);
      expect(
        app.ui.panelsFor('app.overlays').map((panel) => panel.id),
        contains('sync.local.completion'),
      );
      expect(app.syncPlugin!.state.listening, isFalse);
      expect(await app.taskSyncStore.existingIdentity(), isNull);
      await app.syncPlugin!.createSpace();
      final task = Task.blank();
      await app.tasksRepository.addTask(task);
      expect((await app.taskSyncStore.readFeed()).entries, hasLength(1));
      await app.dispose();
      expect(syncActions(app), isEmpty);
      expect(
        app.ui.settings.any((s) => s.id == 'sync.local.settings'),
        isFalse,
      );
    },
  );
}
