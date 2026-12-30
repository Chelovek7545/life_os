import 'dart:async';
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/features/sync/presentation/sync_completion_notice.dart';
import 'package:life_os/features/sync/presentation/sync_conflicts_panel.dart';
import 'package:life_os/features/sync/presentation/sync_note_merge_editor.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/core/ui/scroll/compression_overscroll.dart';
import 'package:life_os/features/sync/presentation/sync_quick_action.dart';
import 'package:life_os/features/sync/presentation/sync_pairing_qr.dart';
import 'package:life_os/features/sync/presentation/sync_radar.dart';
import 'package:life_os/features/sync/presentation/sync_settings_panel.dart';
import 'package:life_os/features/sync/presentation/sync_progress.dart';
import 'package:life_os/features/sync/presentation/sync_ui_style.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:sync_plugin/sync_logic.dart';
import 'package:tasks_api/tasks_api.dart';

class _Control implements LocalSyncControl {
  @override
  Future<Map<String, String>> entityNames({bool liveOnly = false}) async => {};
  List<LocalSyncPending> waiting = [];
  @override
  Future<List<LocalSyncPending>> pending() async => waiting;
  @override
  Future<void> repair(
    SyncRevision revision,
    String payload,
    Set<String> expected,
  ) async {
    calls.add('repair:${revision.id}');
    repairedPayload = payload;
    resolvedBasis = expected;
  }

  @override
  int generation = 1;
  @override
  LocalSyncState state = LocalSyncState();
  final events = StreamController<LocalSyncState>.broadcast();
  final calls = <String>[];
  final visibility = <bool>[];
  List<String> localAddresses = ['192.168.1.2'];
  Future<void> Function(String)? exchange;
  Map<String, List<SyncRevision>> variants = {};
  Set<String>? resolvedBasis;
  String? repairedPayload;
  String? resolvedPayload;
  @override
  Stream<LocalSyncState> get states => events.stream;
  void emit(LocalSyncState value) {
    state = value;
    events.add(value);
  }

  @override
  Future<List<String>> addresses() async => localAddresses;
  @override
  Future<void> createSpace() async {
    calls.add('create');
    emit(LocalSyncState(enrolled: true));
  }

  @override
  Future<void> listen(String host) async {
    calls.add('listen:$host');
  }

  @override
  Future<void> closeListener() async {
    calls.add('close');
  }

  @override
  Future<void> invite(String host) async {
    calls.add('invite:$host');
  }

  @override
  Future<void> join(String invitation, String host) async {
    calls.add('join');
  }

  @override
  Future<void> setDiscoveryVisible(bool visible) async {
    visibility.add(visible);
  }

  @override
  Future<void> joinNearby(String peerId, String host) async {
    calls.add('nearby:$peerId:$host');
  }

  @override
  Future<void> confirmNearby(bool accepted) async {
    calls.add('confirm-nearby:$accepted');
  }

  @override
  Future<void> approve(String id) async {
    calls.add('approve:$id');
  }

  @override
  Future<void> reject(String id) async {
    calls.add('reject:$id');
  }

  @override
  Future<void> verifyPair(String id) async {
    calls.add('verify:$id');
  }

  @override
  Future<void> synchronize(String id) async {
    calls.add('sync:$id');
    await exchange?.call(id);
  }

  Future<void> Function()? cancelExchange;

  @override
  Future<void> cancelSynchronization() async {
    calls.add('cancel');
    await cancelExchange?.call();
  }

  @override
  Future<void> revoke(String id) async {
    calls.add('revoke:$id');
  }

  @override
  Future<Map<String, List<SyncRevision>>> conflicts() async => variants;
  @override
  Future<void> resolve(
    SyncRevision chosen,
    Set<String> expected, {
    String? mergedPayload,
  }) async {
    calls.add('resolve:${chosen.id}');
    resolvedBasis = expected;
    resolvedPayload = mergedPayload;
    variants.remove(chosen.entityId);
    emit(
      LocalSyncState(
        enrolled: true,
        deviceId: state.deviceId,
        peers: state.peers,
        conflictCount: variants.length,
      ),
    );
  }
}

class _ConfigurableControl extends _Control
    implements SyncSectionControl, ConflictModeControl {
  void _update({Set<SyncSection>? sections, bool? separate}) => emit(
    LocalSyncState(
      enrolled: state.enrolled,
      localAddress: state.localAddress,
      peers: state.peers,
      sections: sections ?? state.sections,
      separateConflicts: separate ?? state.separateConflicts,
    ),
  );

  @override
  Future<void> setSyncSections(Set<SyncSection> sections) async {
    calls.add('sections');
    _update(sections: sections);
  }

  @override
  Future<void> setSeparateConflicts(bool value) async {
    calls.add('conflict-mode');
    _update(separate: value);
  }
}

void main() {
  late _Control control;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    control = _Control();
  });
  tearDown(() => control.events.close());

  void reduceMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Widget localizedPanel(ValueNotifier<Locale> locale, Widget child) =>
      ValueListenableBuilder(
        valueListenable: locale,
        child: child,
        builder: (_, language, child) => MaterialApp(
          locale: language,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: child),
        ),
      );

  Widget themedPanel(ValueNotifier<AppPalette> palette, Widget child) =>
      ValueListenableBuilder<AppPalette>(
        valueListenable: palette,
        child: child,
        builder: (_, colors, child) => MaterialApp(
          theme: colors.isDark
              ? AppTheme.dark(palette: colors)
              : AppTheme.light(palette: colors),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: child),
        ),
      );

  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
  }

  for (final width in [1000.0, 360.0]) {
    testWidgets('open sync panel follows light surfaces and accent at $width', (
      tester,
    ) async {
      reduceMotion(tester);
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      control.state = LocalSyncState(
        enrolled: true,
        listening: true,
        peers: const [
          LocalSyncPeer(
            id: 'phone',
            name: 'Phone',
            endpoint: 'https://192.168.1.3:48766/',
            fingerprint: 'fingerprint',
          ),
        ],
      );
      final palette = ValueNotifier(AppPalette.dark);
      addTearDown(palette.dispose);
      await tester.pumpWidget(
        themedPanel(palette, SyncQuickAction(control: control)),
      );
      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();
      final phone = find.text('Phone');
      Material deviceCard() => tester.widget<Material>(
        find.ancestor(of: phone, matching: find.byType(Material)).first,
      );
      expect(deviceCard().color, SyncUi.selected);
      expect(tester.widget<Text>(phone).style!.color, Colors.white);
      final element = tester.element(find.byType(Switch));
      for (final seed in [
        AppPaletteGenerator.defaultAccent,
        const Color(0xFF3B82F6),
        Colors.yellow,
      ]) {
        palette.value = AppPaletteGenerator.light(seed);
        await tester.pumpAndSettle();
        expect(tester.element(find.byType(Switch)), same(element));
        final card = deviceCard().color!;
        final ink = tester.widget<Text>(phone).style!.color!;
        expect(card.computeLuminance(), greaterThan(.75));
        expect(contrast(ink, card), greaterThanOrEqualTo(4.5));
        final theme = Theme.of(tester.element(find.byType(Switch)));
        final toggle = tester.widget<Switch>(find.byType(Switch));
        final thumb =
            toggle.activeThumbColor ??
            theme.switchTheme.thumbColor!.resolve({WidgetState.selected})!;
        final track =
            toggle.activeTrackColor ??
            theme.switchTheme.trackColor!.resolve({WidgetState.selected})!;
        expect(thumb.computeLuminance(), greaterThan(.9));
        expect(contrast(thumb, track), greaterThanOrEqualTo(3 - .000001));
        final sync = SyncUi.of(tester.element(phone));
        expect(contrast(sync.green, card), greaterThanOrEqualTo(4.5));
        final l10n = AppLocalizations.of(tester.element(phone))!;
        final action = tester.widget<Text>(find.text(l10n.syncNow));
        expect(contrast(action.style!.color!, seed), greaterThanOrEqualTo(4.5));
        expect(tester.takeException(), isNull);
      }
      palette.value = AppPalette.dark;
      await tester.pumpAndSettle();
      expect(deviceCard().color, SyncUi.selected);
      expect(tester.widget<Text>(phone).style!.color, Colors.white);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'light conflict cells keep readable text through manual selection',
    (tester) async {
      reduceMotion(tester);
      await tester.binding.setSurfaceSize(const Size(1240, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final task = Task.blank().copyWith(title: 'Task');
      control.variants = {
        task.id: [
          for (final id in ['a', 'b'])
            SyncRevision(
              id: 'revision-$id',
              deviceId: id,
              entityId: task.id,
              parents: [],
              payload: TaskSyncCodec.encode(
                task.copyWith(description: 'Description from $id'),
              ),
            ),
        ],
      };
      control.state = LocalSyncState(
        enrolled: true,
        deviceId: 'a',
        conflictCount: 1,
      );
      final palette = ValueNotifier(AppPalette.light);
      addTearDown(palette.dispose);
      await tester.pumpWidget(
        themedPanel(
          palette,
          SyncConflictsPanel(
            control: control,
            isCurrent: () => true,
            onBack: () {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SyncConflictsPanel)),
      )!;
      final remote = find.text('Description from b', findRichText: true);
      Color cellColor() => tester
          .widgetList<Container>(
            find.ancestor(of: remote, matching: find.byType(Container)),
          )
          .map((widget) => widget.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((decoration) => decoration.color != null)
          .color!;
      expect(cellColor().computeLuminance(), greaterThan(.75));
      final ink = DefaultTextStyle.of(
        tester.element(remote.first),
      ).style.color!;
      expect(contrast(ink, cellColor()), greaterThanOrEqualTo(4.5));
      await tester.tap(find.text(l10n.syncMergeManually));
      await tester.pumpAndSettle();
      await tester.tap(remote.first);
      await tester.pumpAndSettle();
      expect(cellColor().computeLuminance(), greaterThan(.75));
      palette.value = AppPaletteGenerator.light(const Color(0xFF8B5CF6));
      await tester.pumpAndSettle();
      expect(cellColor().computeLuminance(), greaterThan(.75));
      expect(find.text(l10n.syncSaveMerge), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sync keeps every stage visible with sparse and empty progress', (
    tester,
  ) async {
    final locale = ValueNotifier(const Locale('en'));
    addTearDown(locale.dispose);
    for (final phase in [
      LocalSyncPhase.transferring,
      LocalSyncPhase.complete,
    ]) {
      for (final counts in <Map<SyncSection, int>>[
        {},
        {SyncSection.attachments: 0},
        {SyncSection.notes: 1, SyncSection.attachments: 0},
      ]) {
        await tester.pumpWidget(
          localizedPanel(
            locale,
            SingleChildScrollView(
              child: SyncProgress(
                run: LocalSyncRun(
                  'tablet',
                  phase,
                  SyncTransferProgress(counts, counts, {}),
                ),
                notesNeedFolder: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(SyncProgress));
        for (final section in SyncSection.values) {
          expect(
            find.text(syncSectionAppearance(context, section).$1),
            findsOneWidget,
          );
        }
        if (counts.values.every((count) => count == 0)) {
          final l10n = AppLocalizations.of(context)!;
          expect(
            find.text(l10n.syncUnchanged),
            findsNWidgets(SyncSection.values.length),
          );
          if (phase == LocalSyncPhase.complete) {
            expect(find.text(l10n.syncNoNewChanges), findsOneWidget);
          }
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('quick panel cancels a running exchange and allows retry', (
    tester,
  ) async {
    reduceMotion(tester);
    const peer = LocalSyncPeer(
      id: 'phone',
      name: 'Phone',
      endpoint: 'https://192.168.1.3:48766/',
      fingerprint: 'fingerprint',
    );
    control.state = LocalSyncState(enrolled: true, peers: [peer]);
    final locale = ValueNotifier(const Locale('ru'));
    addTearDown(locale.dispose);
    final gate = Completer<void>();
    control.cancelExchange = () async {
      control.emit(
        LocalSyncState(
          enrolled: true,
          busy: true,
          cancelling: true,
          peers: [peer],
          run: const LocalSyncRun('phone', LocalSyncPhase.transferring),
        ),
      );
      await gate.future;
      control.emit(
        LocalSyncState(
          enrolled: true,
          peers: [peer],
          run: const LocalSyncRun('phone', LocalSyncPhase.cancelled),
        ),
      );
    };
    await tester.pumpWidget(
      localizedPanel(locale, SyncQuickAction(control: control)),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    control.emit(
      LocalSyncState(
        enrolled: true,
        busy: true,
        canCancel: true,
        peers: [peer],
        run: const LocalSyncRun('phone', LocalSyncPhase.transferring),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final cancel = find.widgetWithText(
      OutlinedButton,
      'Прервать синхронизацию',
    );
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Прерываем синхронизацию…'),
          )
          .onPressed,
      isNull,
    );
    expect(control.calls, ['cancel']);
    locale.value = const Locale('en');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cancelling sync…'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Sync cancelled'), findsOneWidget);
    expect(find.text('Sync completed successfully.'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Retry sync'));
    await tester.pumpAndSettle();
    expect(control.calls, ['cancel', 'sync:phone']);
  });

  testWidgets('an old settings panel cannot cancel a restarted module', (
    tester,
  ) async {
    final running = LocalSyncState(
      enrolled: true,
      busy: true,
      canCancel: true,
      run: const LocalSyncRun('phone', LocalSyncPhase.transferring),
    );
    control.state = running;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SyncSettingsPanel(control: control),
          ),
        ),
      ),
    );
    await tester.pump();
    final button = find.widgetWithText(
      OutlinedButton,
      'Прервать синхронизацию',
    );
    final previousCallback = tester.widget<OutlinedButton>(button).onPressed!;
    control.generation++;
    control.emit(running);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
    previousCallback();
    await tester.pump();
    expect(control.calls, isEmpty);
  });

  testWidgets('quick sync handles progress and retry on a narrow screen', (
    tester,
  ) async {
    const peer = LocalSyncPeer(
      id: 'phone',
      name: 'Телефон',
      endpoint: 'https://192.168.1.3:48766/',
      fingerprint: 'fingerprint',
    );
    control.state = LocalSyncState(enrolled: true, peers: [peer]);
    final checks = <Completer<void>>[];
    control.exchange = (_) async {
      final result = Completer<void>();
      checks.add(result);
      control.emit(
        LocalSyncState(
          enrolled: true,
          busy: true,
          peers: [peer],
          run: LocalSyncRun(
            peer.id,
            LocalSyncPhase.transferring,
            SyncTransferProgress(
              {SyncSection.notes: 1, SyncSection.habits: 2},
              {SyncSection.notes: 1},
              [SyncSection.habits],
            ),
          ),
        ),
      );
      try {
        await result.future;
        control.emit(
          LocalSyncState(
            enrolled: true,
            peers: [peer],
            lastSync: DateTime(2026, 11, 19, 14, 30),
            conflictCount: 1,
            run: LocalSyncRun(
              peer.id,
              LocalSyncPhase.complete,
              SyncTransferProgress(
                {SyncSection.notes: 1, SyncSection.habits: 2},
                {SyncSection.notes: 1, SyncSection.habits: 2},
                [],
              ),
            ),
          ),
        );
      } on LocalSyncException catch (error) {
        control.emit(
          LocalSyncState(
            enrolled: true,
            peers: [peer],
            failure: error,
            run: LocalSyncRun(peer.id, LocalSyncPhase.failed),
          ),
        );
        rethrow;
      }
    };
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final locale = ValueNotifier(const Locale('ru'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      localizedPanel(
        locale,
        Align(
          alignment: Alignment.topRight,
          child: SyncQuickAction(control: control),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    final card = find.byType(GlassPanel);
    final enteringTop = tester.getTopLeft(card).dy;
    await tester.pumpAndSettle();
    expect(tester.getCenter(card).dx, closeTo(160, .1));
    expect(tester.getTopLeft(card).dy, closeTo(12, .1));
    expect(enteringTop, lessThan(tester.getTopLeft(card).dy));
    expect(find.text('Телефон'), findsOneWidget);
    expect(find.text('В этом сеансе обмена ещё не было.'), findsOneWidget);
    final sync = find.widgetWithText(FilledButton, 'Синхронизировать');
    await tester.ensureVisible(sync);
    await tester.tap(sync);
    await tester.pump();
    final ring = find.byWidgetPredicate(
      (widget) =>
          widget is CircularProgressIndicator &&
          widget.semanticsLabel == 'Прогресс обмена',
    );
    expect(ring, findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(tester.widget<CircularProgressIndicator>(ring).value, .25);
    expect(
      tester.getTopLeft(ring).dy,
      lessThan(tester.getTopLeft(find.text('Устройства')).dy),
    );
    expect(find.text('Заметки'), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(tester.widget<FilledButton>(sync).onPressed, isNull);
    locale.value = const Locale('en');
    await tester.pump();
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Transferring changes…'), findsOneWidget);
    expect(checks, hasLength(1));
    checks.single.completeError(
      const LocalSyncException.forReason(LocalSyncFailure.deviceNotPaired),
    );
    await tester.pumpAndSettle();
    expect(find.text('The device is not paired.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Retry sync'));
    await tester.pump();
    checks.last.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Last sync: 11/19/2026'), findsOneWidget);
    expect(find.text('Conflicts: 1'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('The device is not paired.'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(control.calls, ['sync:phone', 'sync:phone']);
  });

  testWidgets(
    'wide sync panel shows devices beside progress and selects a peer',
    (tester) async {
      control.state = LocalSyncState(
        enrolled: true,
        deviceName: 'ПК',
        localAddress: '192.168.1.2',
        peers: [
          const LocalSyncPeer(
            id: 'phone',
            name: 'Телефон',
            endpoint: 'https://192.168.1.3:48766/',
            fingerprint: 'fingerprint',
          ),
          const LocalSyncPeer(
            id: 'tablet',
            name: 'Планшет',
            endpoint: 'https://192.168.1.4:48766/',
            fingerprint: 'fingerprint',
          ),
        ],
      );
      await tester.binding.setSurfaceSize(const Size(900, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SyncQuickAction(control: control)),
        ),
      );
      await tester.tap(find.byTooltip('Локальная синхронизация'));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('Устройства')).dx,
        lessThan(tester.getCenter(find.text('Готово к обмену')).dx),
      );
      await tester.tap(find.text('Планшет'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Синхронизировать'));
      await tester.pumpAndSettle();
      expect(control.calls, ['sync:tablet']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('quick sync opens the existing setup without enrolling', (
    tester,
  ) async {
    reduceMotion(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SyncQuickAction(control: control)),
      ),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    expect(find.text('Подключённых устройств пока нет.'), findsOneWidget);
    expect(find.byType(SyncRadar), findsOneWidget);
    expect(find.text('Синхронизировать'), findsNothing);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Подключить устройство'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SyncSettingsPanel), findsOneWidget);
    expect(
      find.text('Создать пространство на этом устройстве'),
      findsOneWidget,
    );
    expect(control.calls, isEmpty);
  });

  testWidgets('radar keeps sweeping, while reduced motion stops it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: Center(child: SyncRadar(receiving: false)),
      ),
    );
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(seconds: 9));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Center(child: SyncRadar(receiving: true)),
      ),
    );
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(SyncRadar), findsOneWidget);
  });

  testWidgets('pairing exposes the sync action only after confirmation', (
    tester,
  ) async {
    reduceMotion(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SyncQuickAction(control: control)),
      ),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    const tablet = LocalSyncPeer(
      id: 'tablet',
      name: 'Redmi Pad Pro',
      endpoint: 'https://192.168.1.3:48766/',
      fingerprint: 'fingerprint',
    );
    control.emit(LocalSyncState(enrolled: true, awaitingApproval: tablet));
    await tester.pumpAndSettle();
    expect(find.text('Redmi Pad Pro запрашивает подключение.'), findsOneWidget);
    expect(find.text('Подтвердить подключение'), findsOneWidget);
    expect(find.text('Синхронизировать'), findsNothing);

    control.emit(LocalSyncState(enrolled: true, confirmingDevice: tablet.name));
    await tester.pumpAndSettle();
    expect(
      find.text('Ожидаем завершения подключения от «Redmi Pad Pro».'),
      findsOneWidget,
    );
    expect(find.text('Синхронизировать'), findsNothing);

    control.emit(LocalSyncState(enrolled: true, peers: [tablet]));
    await tester.pumpAndSettle();
    expect(find.text(tablet.name), findsOneWidget);
    expect(find.text('Сопряжено'), findsNothing);
    final sync = find.widgetWithText(FilledButton, 'Синхронизировать');
    expect(tester.widget<FilledButton>(sync).onPressed, isNotNull);
  });

  testWidgets(
    'radar shows discovered devices, comparison codes and QR fallback',
    (tester) async {
      reduceMotion(tester);
      const tablet = LocalSyncPeer(
        id: 'tablet',
        name: 'Планшет',
        endpoint: 'https://192.168.1.3:48766/',
        fingerprint: 'fingerprint',
      );
      control.state = LocalSyncState(
        enrolled: true,
        localAddress: '192.168.1.2',
        discovering: true,
        listening: true,
        nearby: [tablet],
      );
      final locale = ValueNotifier(const Locale('ru'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        localizedPanel(locale, SyncQuickAction(control: control)),
      );
      await tester.tap(find.byTooltip('Локальная синхронизация'));
      await tester.pumpAndSettle();
      expect(control.visibility, [true]);
      expect(tester.widget<SyncRadar>(find.byType(SyncRadar)).deviceIds, [
        'tablet',
      ]);
      await tester.ensureVisible(find.text('Планшет'));
      await tester.tap(find.text('Планшет'));
      await tester.pumpAndSettle();
      expect(control.calls, ['nearby:tablet:192.168.1.2']);

      control.emit(
        LocalSyncState(
          enrolled: true,
          busy: true,
          joining: true,
          pairReview: (
            peer: tablet,
            code: 'F2A7 97ED 01BC 57EA',
            canConfirm: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SyncPairCode), findsOneWidget);
      expect(find.text('Синхронизировать'), findsNothing);
      locale.value = const Locale('en');
      await tester.pumpAndSettle();
      expect(find.text('Compare the code on both screens'), findsOneWidget);
      await tester.ensureVisible(find.text('Codes match'));
      await tester.tap(find.text('Codes match'));
      expect(control.calls.last, 'confirm-nearby:true');

      control.emit(LocalSyncState(enrolled: true, localAddress: '192.168.1.2'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Show QR code'));
      await tester.tap(find.text('Show QR code'));
      await tester.pumpAndSettle();
      expect(control.calls.last, 'invite:192.168.1.2');
      control.emit(
        LocalSyncState(
          enrolled: true,
          localAddress: '192.168.1.2',
          invitation: 'aW52aXRhdGlvbg==',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SyncInvitationQr), findsOneWidget);
      expect(find.text('Scan the QR code on the other device'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(control.visibility, [true, false]);
    },
  );

  testWidgets('the displayed Pulse QR can be read back from an image', (
    tester,
  ) async {
    final boundary = GlobalKey();
    const invitation = 'aW52aXRhdGlvbg==';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: boundary,
              child: const SyncInvitationQr(invitation: invitation),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final decoded = await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 2);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        return await decodeSyncInvitationImage(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
    expect(decoded, invitation);
  });

  Future<void> show(WidgetTester tester, {double width = 800}) async {
    await tester.binding.setSurfaceSize(Size(width, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SyncSettingsPanel(control: control),
          ),
        ),
      ),
    );
    if (control.state.busy) {
      await tester.pump();
    } else {
      await tester.pumpAndSettle();
    }
  }

  testWidgets('a saved legacy device must be verified before sync', (
    tester,
  ) async {
    const tablet = LocalSyncPeer(
      id: 'tablet',
      name: 'Планшет',
      endpoint: 'https://192.168.1.3:48766/',
      fingerprint: 'fingerprint',
    );
    control.state = LocalSyncState(enrolled: true, unverifiedPeers: [tablet]);
    await show(tester);
    expect(find.text('Синхронизировать'), findsNothing);
    await tester.tap(find.text('Проверить сопряжение'));
    await tester.pumpAndSettle();
    expect(control.calls, ['verify:tablet']);
  });

  testWidgets(
    'fresh setup uses explicit enrollment and preserves the local address',
    (tester) async {
      await show(tester);
      expect(
        find.text('Создать пространство на этом устройстве'),
        findsOneWidget,
      );
      expect(find.text('Присоединиться с пустой базой'), findsOneWidget);
      expect(find.text('192.168.1.2'), findsOneWidget);
      await tester.tap(find.text('Создать пространство на этом устройстве'));
      await tester.pumpAndSettle();
      expect(control.calls, ['create']);
      expect(find.text('Приём по локальной сети'), findsNothing);
      expect(find.text('Пригласить устройство'), findsOneWidget);
    },
  );

  testWidgets('quick sync controls receiving and can change the local IP', (
    tester,
  ) async {
    reduceMotion(tester);
    control.state = LocalSyncState(enrolled: true, localAddress: '192.168.1.2');
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SyncQuickAction(control: control)),
      ),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    expect(find.text('Подключённых устройств пока нет.'), findsOneWidget);
    expect(find.text('Приём выключен'), findsOneWidget);
    final toggle = find.byType(Switch);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(control.calls, ['listen:192.168.1.2']);

    control.emit(
      LocalSyncState(
        enrolled: true,
        localAddress: '192.168.1.2',
        listening: true,
        busy: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(tester.widget<Switch>(toggle).onChanged, isNull);
    expect(find.text('Приём включён'), findsOneWidget);
    control.emit(
      LocalSyncState(
        enrolled: true,
        localAddress: '192.168.1.2',
        listening: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('IP 192.168.1.2'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '192.168.1.4');
    await tester.pump();
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(control.calls, [
      'listen:192.168.1.2',
      'listen:192.168.1.4',
      'close',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick sync reports when there is no local IP for receiving', (
    tester,
  ) async {
    reduceMotion(tester);
    control.state = LocalSyncState(enrolled: true);
    control.localAddresses = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SyncQuickAction(control: control)),
      ),
    );
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      find.text(LocalSyncException.missingLocalIp.message),
      findsOneWidget,
    );
    expect(control.calls, isEmpty);
  });

  testWidgets('invitation uses the chosen IP when several are available', (
    tester,
  ) async {
    control.state = LocalSyncState(enrolled: true, localAddress: '192.168.1.8');
    control.localAddresses = ['10.6.7.1', '192.168.1.8'];
    await show(tester, width: 360);

    final host = tester.widget<TextField>(find.byType(TextField));
    expect(host.controller!.text, '192.168.1.8');
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Пригласить устройство'));
    await tester.pumpAndSettle();
    expect(
      find.text(LocalSyncException.missingLocalIp.message),
      findsOneWidget,
    );
    expect(control.calls, isEmpty);
    await tester.tap(find.byTooltip('Выбрать локальный IP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('192.168.1.8'));
    await tester.pumpAndSettle();
    expect(find.text(LocalSyncException.missingLocalIp.message), findsNothing);
    await tester.tap(find.text('Пригласить устройство'));
    await tester.pumpAndSettle();

    expect(control.calls, ['invite:192.168.1.8']);
  });

  testWidgets('completion shows one in-app notice only with the panel closed', (
    tester,
  ) async {
    var open = false;
    final locale = ValueNotifier(const Locale('ru'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      localizedPanel(
        locale,
        Stack(
          children: [
            SyncQuickAction(
              control: control,
              onVisibilityChanged: (value) => open = value,
            ),
            SyncCompletionNotice(control: control, isPanelOpen: () => open),
          ],
        ),
      ),
    );
    const tablet = LocalSyncPeer(
      id: 'tablet',
      name: 'Планшет',
      endpoint: 'https://192.168.1.8:48766/',
      fingerprint: 'fingerprint',
    );
    final done = find.text('Sync completed successfully.');
    control.emit(LocalSyncState(enrolled: true, peers: [tablet]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Локальная синхронизация'));
    await tester.pumpAndSettle();
    control.emit(
      LocalSyncState(
        enrolled: true,
        peers: [tablet],
        run: const LocalSyncRun('tablet', LocalSyncPhase.complete),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Синхронизация завершена успешно.'), findsNothing);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    locale.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(done, findsNothing);

    control.emit(
      LocalSyncState(
        enrolled: true,
        peers: [tablet],
        run: const LocalSyncRun('tablet', LocalSyncPhase.failed),
      ),
    );
    await tester.pumpAndSettle();
    expect(done, findsNothing);

    final result = LocalSyncState(
      enrolled: true,
      peers: [tablet],
      run: LocalSyncRun('tablet', LocalSyncPhase.complete),
    );
    control.emit(result);
    await tester.pumpAndSettle();
    expect(done, findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    control.emit(result);
    await tester.pumpAndSettle();
    expect(done, findsNothing);
  });

  testWidgets(
    'narrow layout shows approval, pending and busy state without an overflow',
    (tester) async {
      control.state = LocalSyncState(
        enrolled: true,
        listening: true,
        busy: true,
        pendingCount: 3,
        endpoint: 'https://192.168.1.2:48766/',
        peers: [
          const LocalSyncPeer(
            id: 'peer',
            name: 'Phone',
            endpoint: 'https://192.168.1.3:48766/',
            fingerprint: 'fingerprint',
          ),
        ],
        awaitingApproval: const LocalSyncPeer(
          id: 'request',
          name: 'New phone',
          endpoint: 'https://192.168.1.4:48766/',
          fingerprint: 'fingerprint',
        ),
      );
      await show(tester, width: 360);
      expect(tester.takeException(), isNull);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      final sync = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Синхронизировать'),
      );
      expect(sync.onPressed, isNull);
      expect(find.textContaining('Ожидают завершения'), findsOneWidget);
      expect(find.text('Нет ожидающих разрешения конфликтов.'), findsNothing);
    },
  );
  testWidgets(
    'quick sync compares versions and resolves the displayed alternatives',
    (tester) async {
      reduceMotion(tester);
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final task = Task.blank();
      control.variants = {
        task.id: [
          for (final id in ['a', 'b'])
            SyncRevision(
              id: id,
              deviceId: id,
              entityId: task.id,
              parents: [],
              payload: TaskSyncCodec.encode(
                task.copyWith(title: 'Задача', description: 'Version $id'),
              ),
            ),
        ],
      };
      control.state = LocalSyncState(
        enrolled: true,
        deviceId: 'a',
        conflictCount: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SyncQuickAction(control: control)),
        ),
      );
      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Конфликты: 1'));
      await tester.pumpAndSettle();
      expect(find.byType(SyncSettingsPanel), findsNothing);
      expect(find.text('Разрешение конфликтов синхронизации'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'Только различия'));
      await tester.pumpAndSettle();
      expect(find.text('Оставить локальную'), findsNothing);
      expect(find.text('Оставить удалённую'), findsNothing);
      expect(find.text('Выбрать более новую'), findsNothing);
      final confirm = find.widgetWithText(FilledButton, 'Подтвердить версию');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.ensureVisible(
        find.byTooltip('Выбрать версию: Это устройство'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Выбрать версию: Это устройство'));
      await tester.pumpAndSettle();
      expect(control.calls, isEmpty);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Описание'), 70);
      await tester.pumpAndSettle();
      expect(find.text('Название'), findsNothing);
      expect(find.text('Version a', findRichText: true), findsOneWidget);
      expect(find.text('Version b', findRichText: true), findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(control.resolvedBasis, {'a', 'b'});
      expect(control.calls, ['resolve:a']);
      expect(find.text('Конфликтов нет.'), findsOneWidget);
      await tester.tap(find.byTooltip('Назад к синхронизации'));
      await tester.pumpAndSettle();
      expect(find.text('Синхронизация'), findsOneWidget);
    },
  );
  testWidgets(
    'note diff cycles decisions, blocks incomplete apply and preserves a saved draft',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const note = MarkdownSyncNote('Plan.md', '');
      control.variants = {
        'note/${note.id}': [
          for (final (id, text) in [
            ('a', '# Plan\nLocal line\nTail local\n# End\n'),
            ('b', '# Plan\nRemote line\nTail remote\n# End\n'),
          ])
            SyncRevision(
              id: id,
              deviceId: id,
              entityId: note.id,
              entityType: 'note',
              schemaVersion: 5,
              parents: [],
              payload: MarkdownSyncNote(note.path, text).encode(),
            ),
        ],
      };
      control.state = LocalSyncState(
        enrolled: true,
        deviceId: 'a',
        conflictCount: 1,
      );
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        localizedPanel(
          locale,
          SyncConflictsPanel(
            control: control,
            isCurrent: () => true,
            onBack: () {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge manually'));
      await tester.pumpAndSettle();
      final apply = find.byKey(const ValueKey('merge-apply'));
      expect(tester.widget<TextButton>(apply).onPressed, isNull);
      final editor = tester.widget<SyncNoteMergeEditor>(
        find.byType(SyncNoteMergeEditor),
      );
      for (final row in editor.draft.rows.where((row) => !row.changed)) {
        expect(
          find.byKey(ValueKey('merge-choice-${row.block}-${row.line}')),
          findsNothing,
        );
      }
      final changed = editor.draft.rows.where((row) => row.changed).toList();
      for (final (index, row) in changed.indexed) {
        final choice = find.byKey(
          ValueKey('merge-choice-${row.block}-${row.line}'),
        );
        await tester.ensureVisible(choice);
        for (var click = 0; click < (index == 0 ? 2 : 3); click++) {
          await tester.tap(choice);
          await tester.pumpAndSettle();
        }
      }
      expect(find.byType(PopupMenuButton<int>), findsNothing);
      expect(
        editor.draft.text,
        '# Plan\nRemote line\nTail local\nTail remote\n# End\n',
      );
      expect(control.calls, isEmpty);
      await tester.tap(find.byKey(const ValueKey('merge-save-draft')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge manually'));
      await tester.pumpAndSettle();
      final restored = tester
          .widget<SyncNoteMergeEditor>(find.byType(SyncNoteMergeEditor))
          .draft;
      expect(
        restored.text,
        '# Plan\nRemote line\nTail local\nTail remote\n# End\n',
      );
      expect(restored.canApply, isTrue);
      await tester.binding.setSurfaceSize(const Size(360, 760));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SyncNoteMergeEditor>(find.byType(SyncNoteMergeEditor))
            .enabled,
        isTrue,
      );
      expect(
        tester
            .widget<SyncNoteMergeEditor>(find.byType(SyncNoteMergeEditor))
            .draft
            .canApply,
        isTrue,
      );
      final firstRow = restored.rows.first;
      final left = find.byKey(
        ValueKey('merge-line-${firstRow.block}-0-${firstRow.line}'),
      );
      final right = find.byKey(
        ValueKey('merge-line-${firstRow.block}-1-${firstRow.line}'),
      );
      await tester.ensureVisible(left);
      expect(tester.getTopLeft(left).dx, lessThan(tester.getTopLeft(right).dx));
      final edit = find.byKey(const ValueKey('merge-edit-result'));
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(edit).onPressed, isNotNull);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      const text = '# Plan\nFinal edits\n# End\n';
      await tester.enterText(
        find.byKey(const ValueKey('sync-note-merge-result')),
        text,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(restored.text, text);
      locale.value = const Locale('ru');
      await tester.pumpAndSettle();
      expect(control.calls, isEmpty);
      await tester.tap(find.byKey(const ValueKey('merge-apply')));
      await tester.pumpAndSettle();
      expect(MarkdownSyncNote.decode(control.resolvedPayload!).text, text);
      expect(control.resolvedBasis, {'a', 'b'});
      expect(control.calls, ['resolve:a']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('note diff confirms replacement of manually edited text', (
    tester,
  ) async {
    final locale = ValueNotifier(const Locale('en'));
    addTearDown(locale.dispose);
    final draft = SyncNoteMergeDraft([
      'same\nlocal\nend\n',
      'same\nremote\nend\n',
    ]);
    await tester.pumpWidget(
      localizedPanel(
        locale,
        SingleChildScrollView(
          child: SyncNoteMergeEditor(
            draft: draft,
            sources: const ['PC', 'Tablet'],
            enabled: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('merge-all-0')));
    await tester.pumpAndSettle();
    final edit = find.byKey(const ValueKey('merge-edit-result'));
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('sync-note-merge-result')),
      'Handwritten',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    final allRight = find.byKey(const ValueKey('merge-all-1'));
    await tester.ensureVisible(allRight);
    await tester.tap(allRight);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(draft.text, 'Handwritten');
    await tester.tap(allRight);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset result edits'));
    await tester.pumpAndSettle();
    expect(draft.text, 'same\nremote\nend\n');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'note diff automatically applies safe changes and filters without changing the result',
    (tester) async {
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      final draft = SyncNoteMergeDraft([
        'new A\nold B\nleft C\n',
        'old A\nnew B\nright C\n',
      ], baseText: 'old A\nold B\nold C\n');
      await tester.pumpWidget(
        localizedPanel(
          locale,
          SingleChildScrollView(
            child: SyncNoteMergeEditor(
              draft: draft,
              sources: const ['PC', 'Tablet'],
              enabled: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(draft.text, 'new A\nnew B\n');
      expect(draft.conflicts.length, 1);
      final search = find.byKey(const ValueKey('merge-search'));
      await tester.enterText(search, 'right C');
      await tester.pumpAndSettle();
      final comparison = find.byKey(const ValueKey('merge-comparison'));
      expect(
        find.descendant(
          of: comparison,
          matching: find.text('new A', findRichText: true),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: comparison,
          matching: find.text('right C', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(draft.unresolvedCount, 1);
      await tester.enterText(search, '');
      await tester.tap(find.byKey(const ValueKey('merge-all-1')));
      await tester.pumpAndSettle();
      expect(draft.text, 'new A\nnew B\nright C\n');
      await tester.tap(find.byKey(const ValueKey('merge-conflicts-filter')));
      await tester.pumpAndSettle();
      expect(draft.text, 'new A\nnew B\nright C\n');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sync settings retain category and conflict choices with the compact theme and large text',
    (tester) async {
      reduceMotion(tester);
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final config = _ConfigurableControl()
        ..state = LocalSyncState(enrolled: true, localAddress: '192.168.1.8');
      addTearDown(config.events.close);
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        localizedPanel(
          locale,
          SingleChildScrollView(child: SyncSettingsPanel(control: config)),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SyncSettingsPanel)),
      )!;
      await tester.tap(find.text(l10n.syncChooseSections));
      await tester.pumpAndSettle();
      final layouts = find.widgetWithText(
        CheckboxListTile,
        l10n.pulseBoardLayouts,
      );
      await tester.ensureVisible(layouts);
      await tester.pumpAndSettle();
      await tester.tap(layouts);
      await tester.pumpAndSettle();
      expect(config.state.sections, isNot(contains(SyncSection.pulseLayout)));
      expect(config.state.sections, contains(SyncSection.attachments));
      final annualFocus = find.widgetWithText(
        CheckboxListTile,
        l10n.annualFocus,
      );
      await tester.ensureVisible(annualFocus);
      await tester.pumpAndSettle();
      await tester.tap(annualFocus);
      await tester.pumpAndSettle();
      expect(config.state.sections, isNot(contains(SyncSection.annualFocus)));
      expect(config.state.sections, contains(SyncSection.graph));
      final separate = find.widgetWithText(
        SwitchListTile,
        l10n.syncResolveIndependently,
      );
      await tester.ensureVisible(separate);
      await tester.pumpAndSettle();
      await tester.tap(separate);
      await tester.pumpAndSettle();
      expect(config.state.separateConflicts, isTrue);
      expect(config.state.sections, isNot(contains(SyncSection.pulseLayout)));
      expect(config.state.sections, isNot(contains(SyncSection.annualFocus)));
      expect(config.calls, ['sections', 'sections', 'conflict-mode']);
      await tester.binding.setSurfaceSize(const Size(320, 700));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'note diff survives dialog resizing and keeps two aligned columns at large text scale',
    (tester) async {
      reduceMotion(tester);
      await tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const note = MarkdownSyncNote('Scale.md', '');
      control.variants = {
        'note/${note.id}': [
          for (final id in ['a', 'b'])
            SyncRevision(
              id: id,
              deviceId: id,
              entityId: note.id,
              entityType: 'note',
              schemaVersion: 5,
              parents: [],
              payload: MarkdownSyncNote(
                note.path,
                List.generate(
                  40,
                  (line) =>
                      '$id: line $line with words wrapping across the column',
                ).join('\n'),
              ).encode(),
            ),
        ],
      };
      control.state = LocalSyncState(
        enrolled: true,
        deviceId: 'a',
        conflictCount: 1,
      );
      await tester.pumpWidget(
        localizedPanel(locale, SyncQuickAction(control: control)),
      );
      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conflicts: 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge manually'));
      await tester.pumpAndSettle();
      final draft = tester
          .widget<SyncNoteMergeEditor>(find.byType(SyncNoteMergeEditor))
          .draft;
      expect(
        tester.widget<Dialog>(find.byType(Dialog)).constraints!.maxWidth,
        1120,
      );
      final first = draft.rows.first;
      final choice = find.byKey(
        ValueKey('merge-choice-${first.block}-${first.line}'),
      );
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(draft.unresolvedCount, 39);
      final list = find.byKey(const ValueKey('merge-comparison'));
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      scroll.position.jumpTo(64);
      await tester.pumpAndSettle();
      final offset = scroll.position.pixels;
      final next = draft.rows[3];
      await tester.tap(
        find.byKey(ValueKey('merge-choice-${next.block}-${next.line}')),
      );
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, offset);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      final editor = tester.widget<SyncNoteMergeEditor>(
        find.byType(SyncNoteMergeEditor),
      );
      expect(
        MediaQuery.textScalerOf(
          tester.element(find.byType(SyncNoteMergeEditor)),
        ).scale(12),
        24,
      );
      expect(identical(editor.draft, draft), isTrue);
      expect(draft.unresolvedCount, 38);
      final left = tester.getRect(
        find.byKey(ValueKey('merge-line-${next.block}-0-${next.line}')),
      );
      final right = tester.getRect(
        find.byKey(ValueKey('merge-line-${next.block}-1-${next.line}')),
      );
      expect(left.top, right.top);
      expect(left.height, right.height);
      expect(left.left, lessThan(right.left));
      final horizontal = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      );
      expect(horizontal, findsOneWidget);
      final horizontalScroll = tester.state<ScrollableState>(
        find
            .descendant(of: horizontal, matching: find.byType(Scrollable))
            .first,
      );
      expect(horizontalScroll.position.maxScrollExtent, greaterThan(0));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('merge-close')));
      await tester.pumpAndSettle();
      expect(find.byType(SyncNoteMergeEditor), findsNothing);
    },
  );

  testWidgets(
    'conflict window uses clamped scrolling without compression or stretching',
    (tester) async {
      final note = MarkdownSyncNote(
        'Scroll.md',
        List.generate(40, (index) => 'local $index').join('\n'),
      );
      control.variants = {
        'note/${note.id}': [
          for (final id in ['a', 'b'])
            SyncRevision(
              id: id,
              deviceId: id,
              entityId: note.id,
              entityType: 'note',
              schemaVersion: 5,
              parents: [],
              payload: MarkdownSyncNote(
                note.path,
                id == 'a' ? note.text : note.text.replaceAll('local', 'remote'),
              ).encode(),
            ),
        ],
      };
      control.state = LocalSyncState(
        enrolled: true,
        deviceId: 'a',
        conflictCount: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          scrollBehavior: const AppScrollBehavior(),
          home: Scaffold(
            body: SyncConflictsPanel(
              control: control,
              isCurrent: () => true,
              onBack: () {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge manually'));
      await tester.pumpAndSettle();
      final panel = find.byType(SyncConflictsPanel);
      expect(
        find.descendant(
          of: panel,
          matching: find.byType(CompressionOverscroll),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.byType(StretchingOverscrollIndicator),
        ),
        findsNothing,
      );
      final list = find.byKey(const ValueKey('merge-comparison'));
      await tester.ensureVisible(list);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      expect(scroll.position.physics, isA<ClampingScrollPhysics>());
      await tester.dragFrom(
        tester.getTopLeft(list) + const Offset(70, 40),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('wide conflict panel keeps the list beside aligned versions', (
    tester,
  ) async {
    reduceMotion(tester);
    await tester.binding.setSurfaceSize(const Size(1240, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final first = Task.blank().copyWith(title: 'Первый конфликт');
    final second = Task.blank().copyWith(title: 'Второй конфликт');
    control.variants = {
      for (final task in [first, second])
        task.id: [
          for (final id in ['a', 'b'])
            SyncRevision(
              id: '${task.id}:$id',
              deviceId: id,
              entityId: task.id,
              parents: [],
              payload: TaskSyncCodec.encode(
                task.copyWith(
                  description: '${task.title} · $id',
                  status: id == 'a'
                      ? TaskStatus.inProgress
                      : TaskStatus.notStarted,
                ),
              ),
            ),
        ],
    };
    control.state = LocalSyncState(
      enrolled: true,
      deviceId: 'a',
      conflictCount: 2,
    );
    final locale = ValueNotifier(const Locale('ru'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      localizedPanel(locale, SyncQuickAction(control: control)),
    );
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Конфликты: 2'));
    await tester.pumpAndSettle();

    final listTitle = find.text('Записи с конфликтами');
    expect(listTitle, findsOneWidget);
    await tester.tap(find.text(second.title));
    await tester.pumpAndSettle();
    final local = find.text('${second.title} · a', findRichText: true);
    final remote = find.text('${second.title} · b', findRichText: true);
    expect(
      tester.getTopLeft(listTitle).dx,
      lessThan(tester.getTopLeft(local).dx),
    );
    expect(tester.getTopLeft(local).dx, lessThan(tester.getTopLeft(remote).dx));
    expect(tester.getTopLeft(local).dy, tester.getTopLeft(remote).dy);
    expect(find.text('Название'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Только различия'));
    await tester.pumpAndSettle();
    expect(find.text('Название'), findsNothing);
    expect(find.text('Изменённых полей: 2'), findsOneWidget);
    await tester.tap(find.text('Объединить вручную'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Выбрать версию: Другое устройство'), findsNothing);
    await tester.tap(remote);
    await tester.pumpAndSettle();
    locale.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('Conflicting records'), findsOneWidget);
    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Not started'), findsOneWidget);
    await tester.tap(find.text('Save merge'));
    await tester.pumpAndSettle();
    final merged = TaskSyncCodec.decode(control.resolvedPayload!);
    expect(merged.description, '${second.title} · b');
    expect(merged.status, TaskStatus.inProgress);
    expect(control.resolvedBasis, {'${second.id}:a', '${second.id}:b'});
    locale.value = const Locale('ru');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Выбрать версию: Это устройство'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Выбрать версию: Другое устройство'));
    await tester.pumpAndSettle();
    expect(control.calls, ['resolve:${second.id}:a']);
    await tester.tap(find.text('Подтвердить версию'));
    await tester.pumpAndSettle();
    expect(control.calls, ['resolve:${second.id}:a', 'resolve:${first.id}:b']);
    expect(control.resolvedBasis, {'${first.id}:a', '${first.id}:b'});
    expect(control.resolvedPayload, isNull);
  });
  testWidgets('an old panel callback cannot act on a restarted module', (
    tester,
  ) async {
    await show(tester);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(
        FilledButton,
        'Создать пространство на этом устройстве',
      ),
    );
    control.generation++;
    button.onPressed!();
    await tester.pumpAndSettle();
    expect(control.calls, isEmpty);
  });

  testWidgets('open conflict panel refreshes on receipt of a shared decision', (
    tester,
  ) async {
    final task = Task.blank().copyWith(title: 'Задача с конфликтом');
    control.variants = {
      task.id: [
        for (final id in ['pc', 'tablet'])
          SyncRevision(
            id: id,
            deviceId: id,
            entityId: task.id,
            parents: [],
            payload: TaskSyncCodec.encode(task.copyWith(description: id)),
          ),
      ],
    };
    const pc = LocalSyncPeer(
      id: 'pc',
      name: 'Мой ПК',
      endpoint: 'https://192.168.1.8:48766/',
      fingerprint: 'pin',
    );
    control.state = LocalSyncState(
      deviceId: 'tablet',
      conflictOwnerId: 'pc',
      conflictCount: 1,
      peers: [pc],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SyncConflictsPanel(
            control: control,
            isCurrent: () => true,
            onBack: () {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Конфликты решает «Мой ПК».'), findsOneWidget);
    expect(find.byTooltip('Выбрать версию: Это устройство'), findsNothing);
    control.variants.clear();
    control.emit(
      LocalSyncState(
        deviceId: 'tablet',
        conflictOwnerId: 'pc',
        peers: [pc],
        lastSync: DateTime(2026, 11, 29),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Конфликтов нет.'), findsOneWidget);
    expect(find.text('Конфликты решает «Мой ПК».'), findsNothing);
    expect(control.calls, isEmpty);
  });
  testWidgets('pending tag can be renamed with the captured revision basis', (
    tester,
  ) async {
    final r = SyncRevision(
      id: 'pending-tag',
      deviceId: 'peer',
      entityId: 'tag',
      entityType: 'tag',
      parents: [],
      payload: HierarchySyncCodec.tag(
        const Tag(id: 0, syncId: 'tag', name: 'Same', colorHex: 1),
      ),
      schemaVersion: 3,
    );
    control.waiting = [
      LocalSyncPending(r, {'pending-tag'}),
    ];
    control.state = LocalSyncState(enrolled: true, pendingCount: 1);
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final locale = ValueNotifier(const Locale('ru'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      localizedPanel(
        locale,
        SingleChildScrollView(child: SyncSettingsPanel(control: control)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Просмотреть ожидающие изменения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Исправить'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Новое имя тега'),
      'Different',
    );
    locale.value = const Locale('en');
    await tester.pumpAndSettle();
    final tagField = find.widgetWithText(TextFormField, 'New tag name');
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: tagField, matching: find.byType(EditableText)),
          )
          .controller
          .text,
      'Different',
    );
    await tester.tap(find.text('Save repair'));
    await tester.pumpAndSettle();
    expect(control.calls, ['repair:pending-tag']);
    expect(control.resolvedBasis, {'pending-tag'});
    expect(
      HierarchySyncCodec.decodeTag(control.repairedPayload!).name,
      'Different',
    );
    expect(tester.takeException(), isNull);
  });
}
