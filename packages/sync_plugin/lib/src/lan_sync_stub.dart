import 'package:plugin_runtime/plugin_runtime.dart';
import 'local_sync_contracts.dart';
import 'conflict_session.dart';
import 'sync_attachment.dart';
import 'sync_models.dart';

String localSyncDeviceName() => 'Устройство';

Future<SyncTlsMaterial> generateSyncTlsIdentity(String deviceId) =>
    Future.error(UnsupportedError('TLS identity is unavailable on web.'));

class LanSyncService
    implements
        AppPlugin,
        LocalSyncControl,
        ConflictModeControl,
        SyncSectionControl,
        SyncNoteMergeBaseReader {
  @override
  int get generation => 0;
  @override
  Future<Map<String, String>> entityNames({bool liveOnly = false}) async => {};
  @override
  Future<List<LocalSyncPending>> pending() async => [];
  @override
  Future<void> repair(
    SyncRevision revision,
    String payload,
    Set<String> expected,
  ) async => _unsupported();
  LanSyncService({
    required LocalSyncData data,
    required SyncSecretStore secrets,
    SyncNetworkSettings? networkSettings,
    SyncSectionSettings? sectionSettings,
    SyncAttachmentStore Function()? openAttachments,
    this.reconcileSelectedFiles,
    ConflictSessionStore? conflictSessions,
    String deviceName = 'Устройство',
    Future<String?> Function()? resolveDeviceName,
    LanSyncOptions options = const LanSyncOptions(),
    this.reconcileNotes,
    this.applyNotes,
    Set<String> dependencies = const {},
    bool deferNetworkStartup = false,
  });
  final Future<bool> Function(Set<SyncSection>, {required bool afterReceive})?
  reconcileSelectedFiles;
  final Future<bool> Function()? reconcileNotes;
  final Future<bool> Function()? applyNotes;
  Never _unsupported() =>
      throw UnsupportedError('LAN sync is available only on native platforms.');
  @override
  String get id => 'sync.local';
  @override
  Set<String> get dependencies => const {};
  @override
  LocalSyncState get state => LocalSyncState();
  @override
  Stream<LocalSyncState> get states => const Stream.empty();
  @override
  Future<void> start() async => _unsupported();
  @override
  Future<void> stop() async {}
  @override
  Future<List<String>> addresses() async => [];
  @override
  Future<void> createSpace() async => _unsupported();
  @override
  Future<void> listen(String host) async => _unsupported();
  @override
  Future<void> closeListener() async => _unsupported();
  @override
  Future<void> invite(String host) async => _unsupported();
  @override
  Future<void> join(String invitation, String host) async => _unsupported();
  @override
  Future<void> setDiscoveryVisible(bool visible) async {}
  @override
  Future<void> joinNearby(String peerId, String host) async => _unsupported();
  @override
  Future<void> confirmNearby(bool accepted) async => _unsupported();
  @override
  Future<void> approve(String id) async => _unsupported();
  @override
  Future<void> reject(String id) async => _unsupported();
  @override
  Future<void> verifyPair(String id) async => _unsupported();
  @override
  Future<void> synchronize(String id) async => _unsupported();
  @override
  Future<void> cancelSynchronization() async => _unsupported();
  @override
  Future<void> setSeparateConflicts(bool enabled) async => _unsupported();
  @override
  Future<void> setSyncSections(Set<SyncSection> sections) async =>
      _unsupported();
  @override
  Future<void> revoke(String id) async => _unsupported();
  @override
  Future<Map<String, List<SyncRevision>>> conflicts() async => _unsupported();
  @override
  Future<SyncRevision?> noteMergeBase(Set<String> revisionIds) async =>
      _unsupported();
  @override
  Future<void> resolve(
    SyncRevision chosen,
    Set<String> expected, {
    String? mergedPayload,
  }) async => _unsupported();
}
