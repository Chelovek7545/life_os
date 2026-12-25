import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:uuid/uuid.dart';
import 'local_sync_contracts.dart';
import 'conflict_session.dart';
import 'sync_attachment.dart';
import 'sync_models.dart';
import 'sync_payload.dart';

part 'lan_discovery.dart';
part 'lan_attachments.dart';

String localSyncDeviceName() {
  final host = Platform.localHostname.trim();
  final name = host.isEmpty || host == 'localhost'
      ? Platform.operatingSystem
      : host;
  return name.length > 80 ? name.substring(0, 80) : name;
}

Future<SyncTlsMaterial> generateSyncTlsIdentity(String deviceId) =>
    Isolate.run(() {
      final pair = CryptoUtils.generateRSAKeyPair(keySize: 2048);
      final private = pair.privateKey as RSAPrivateKey;
      final csr = X509Utils.generateRsaCsrPem(
        {'CN': deviceId},
        private,
        pair.publicKey as RSAPublicKey,
      );
      final cert = X509Utils.generateSelfSignedCertificate(
        private,
        csr,
        3650,
        cA: false,
        extKeyUsage: [ExtendedKeyUsage.SERVER_AUTH],
        notBefore: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
      );
      return SyncTlsMaterial(
        deviceId,
        cert,
        CryptoUtils.encodeRSAPrivateKeyToPem(private),
      );
    });

String _hash(String value) => sha256.convert(utf8.encode(value)).toString();
String _randomSecret() => base64UrlEncode(
  List<int>.generate(32, (_) => Random.secure().nextInt(256)),
);
String _fingerprint(String pem) => sha256
    .convert(
      base64Decode(
        pem
            .split('\n')
            .where((l) => !l.startsWith('-----'))
            .join()
            .replaceAll(RegExp(r'\s'), ''),
      ),
    )
    .toString();
bool _isLan(String host) {
  final ip = InternetAddress.tryParse(host);
  if (ip == null) return false;
  if (ip.isLoopback || ip.isLinkLocal) return true;
  final b = ip.rawAddress;
  return ip.type == InternetAddressType.IPv4
      ? b[0] == 10 ||
            (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
            (b[0] == 192 && b[1] == 168)
      : (b[0] & 0xfe) == 0xfc;
}

String _requireLocalIp(String input) {
  final host = input.trim();
  if (host.isEmpty) throw LocalSyncException.missingLocalIp;
  if (!_isLan(host)) {
    throw const LocalSyncException.forReason(LocalSyncFailure.invalidLocalIp);
  }
  return host;
}

Uri _endpoint(String text) {
  final u = Uri.parse(text);
  if (u.host.isEmpty && (text.trim().isEmpty || u.hasAuthority)) {
    throw const LocalSyncException.forReason(LocalSyncFailure.missingPeerIp);
  }
  if (u.scheme != 'https' ||
      !_isLan(u.host) ||
      u.userInfo.isNotEmpty ||
      u.hasQuery ||
      u.hasFragment ||
      (u.path != '/' && u.path.isNotEmpty) ||
      u.port < 1 ||
      u.port > 65535) {
    throw const LocalSyncException.forReason(LocalSyncFailure.invalidEndpoint);
  }
  return u.replace(path: '/');
}

String? _verifiedSourceEndpoint(Object? advertised, String? source) {
  if (advertised is! String || source == null) return null;
  try {
    final endpoint = _endpoint(advertised);
    return endpoint.host == source ? endpoint.toString() : null;
  } on FormatException {
    return null;
  } on LocalSyncException {
    return null;
  }
}

String _pin(Object? value) {
  if (value is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(value)) {
    throw const FormatException('Invalid certificate fingerprint.');
  }
  return value;
}

String _id(Object? value) {
  if (value is! String || value.isEmpty || value.length > 128) {
    throw const FormatException('Invalid device ID.');
  }
  return value;
}

class _Peer {
  _Peer(
    this.id,
    this.name,
    this.endpoint,
    this.pin,
    this.token, {
    this.invitationHash,
    this.verified = false,
  });
  final String id, name, endpoint, pin, token;
  final String? invitationHash;
  final bool verified;
  bool get confirmed => invitationHash == null;
  LocalSyncPeer get summary =>
      LocalSyncPeer(id: id, name: name, endpoint: endpoint, fingerprint: pin);
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'endpoint': endpoint,
    'pin': pin,
    'token': token,
    if (invitationHash != null) 'invitationHash': invitationHash,
    if (verified) 'verified': true,
  };
  factory _Peer.fromJson(Map<String, dynamic> m) {
    final token = m['token'] as String;
    if (token.length < 40 || token.length > 128) {
      throw const FormatException('Invalid peer key.');
    }
    final name = m['name'] as String;
    if (name.isEmpty || name.length > 80) {
      throw const FormatException('Invalid peer name.');
    }
    return _Peer(
      _id(m['id']),
      name,
      _endpoint(m['endpoint'] as String).toString(),
      _pin(m['pin']),
      token,
      invitationHash: m['invitationHash'] as String?,
      verified: m['verified'] == true,
    );
  }

  _Peer confirm([String? checkedName, String? checkedEndpoint]) => _Peer(
    id,
    checkedName ?? name,
    checkedEndpoint ?? endpoint,
    pin,
    token,
    verified: true,
  );
}

class _PeerNotAuthorized implements Exception {
  const _PeerNotAuthorized();
}

class _SyncInUse implements Exception {
  const _SyncInUse();
}

class _OutgoingSync {
  final clients = <HttpClient>{};
  final finished = Completer<void>();
  final cancelledSignal = Completer<void>();
  bool cancelled = false;

  void check() {
    if (cancelled) {
      throw const LocalSyncException.forReason(LocalSyncFailure.cancelled);
    }
  }

  void cancel() {
    cancelled = true;
    if (!cancelledSignal.isCompleted) cancelledSignal.complete();
    for (final client in clients.toList()) {
      client.close(force: true);
    }
  }
}

class LanSyncService
    implements
        AppPlugin,
        LocalSyncControl,
        ConflictModeControl,
        SyncSectionControl,
        SyncNoteMergeBaseReader {
  LanSyncService({
    required this.data,
    required this.secrets,
    this.networkSettings,
    this.sectionSettings,
    this.openAttachments,
    this.reconcileSelectedFiles,
    this.conflictSessions,
    this.deviceName = 'Устройство',
    this.resolveDeviceName,
    this.options = const LanSyncOptions(),
    this.reconcileNotes,
    this.applyNotes,
    this.dependencies = const {},
    this.deferNetworkStartup = false,
  });
  final LocalSyncData data;
  final SyncSecretStore secrets;
  final SyncNetworkSettings? networkSettings;
  final SyncSectionSettings? sectionSettings;
  final SyncAttachmentStore Function()? openAttachments;
  final Future<bool> Function(Set<SyncSection>, {required bool afterReceive})?
  reconcileSelectedFiles;
  final ConflictSessionStore? conflictSessions;
  final String deviceName;
  final Future<String?> Function()? resolveDeviceName;
  String? _advertisedName;
  final LanSyncOptions options;
  final Future<bool> Function()? reconcileNotes;
  final Future<bool> Function()? applyNotes;
  final bool deferNetworkStartup;
  @override
  String get id => 'sync.local';
  @override
  final Set<String> dependencies;
  bool _active = false, _busy = false, _enrolled = false;
  int _generation = 0;
  @override
  int get generation => _generation;
  SyncTlsMaterial? _material;
  Future<void>? _loading;
  Future<void>? _starting, _stopping;
  Future<void>? _networkStartup;
  Map<String, _Peer> _peers = {};
  HttpServer? _server;
  StreamSubscription<HttpRequest>? _subscription;
  final _clients = <HttpClient>{};
  final _inflight = <Future<void>>{};
  StreamController<LocalSyncState> _states = StreamController.broadcast();
  LocalSyncState _state = LocalSyncState();
  String? _advertised, _invitation, _inviteHash;
  LocalSyncException? _error;
  String? _localAddress;
  DateTime? _inviteDeadline, _lastSync;
  LocalSyncRun? _run;
  _OutgoingSync? _outgoing;
  ({String id, String peerId})? _incoming;
  Set<SyncSection>? _incomingSections;
  _AttachmentTransfer? _incomingFiles;
  Set<SyncSection> _sections = {...SyncSection.values};
  final _incomingOperations = <Future<void>>{};
  bool _incomingCancelling = false;
  bool _conflictDeliveryPaused = false;
  Timer? _incomingTimeout;
  bool _notesNeedFolder = false;
  _Peer? _pending;
  _Peer? _approvedPeer;
  Timer? _confirmationTimer;
  bool _joining = false;
  String? _approvalId;
  Completer<String>? _approval;
  String? _datasetId, _pendingPairCode;
  LocalSyncPairReview? _pairReview;
  Completer<bool>? _pairDecision;
  _LanDiscovery? _discovery;
  int _discoveryRevision = 0;
  bool _discoveryVisible = false;
  bool _resolvingPeer = false;
  Future<void>? _openingDiscovery;
  Timer? _networkTimer;
  bool _checkingNetwork = false, _wantsListening = false;
  final _nearby = <String, _NearbyDevice>{};
  int _conflictCount = 0, _pendingCount = 0;
  ConflictSession _conflictSession = (
    separate: false,
    owner: null,
    deliveryPeerId: null,
  );
  Timer? _conflictDelivery;
  bool _sendingConflict = false;
  int _conflictRetry = 2;
  bool get _offerInitiator =>
      conflictSessions != null &&
      !_conflictSession.separate &&
      _peers.values.where((peer) => peer.confirmed).length == 1;
  Set<SyncSection> get _offeredSections => {
    for (final section in _sections)
      if (section != SyncSection.attachments || openAttachments != null)
        section,
  };
  bool get _restrictsRevisions => !_sections.containsAll(SyncSection.revisions);

  SyncStore _revisionStore(Set<SyncSection>? sections) {
    final store = data.store;
    return sections != null && store is SectionedSyncStore
        ? (store as SectionedSyncStore).forSections(sections)
        : store;
  }

  Future<bool> _reconcileFiles(
    Set<SyncSection> sections, {
    bool apply = false,
  }) async {
    final selected = reconcileSelectedFiles;
    if (selected != null) return selected(sections, afterReceive: apply);
    if (!sections.contains(SyncSection.notes) &&
        !sections.contains(SyncSection.graph)) {
      return true;
    }
    return await (apply ? applyNotes ?? reconcileNotes : reconcileNotes)
            ?.call() ??
        true;
  }

  @override
  LocalSyncState get state => _state;
  @override
  Stream<LocalSyncState> get states => _states.stream;
  void _emit() {
    _state = LocalSyncState(
      listening: _server != null,
      busy: _busy || _incoming != null,
      canCancel: _outgoing != null && !_outgoing!.cancelled,
      cancelling: _outgoing?.cancelled == true || _incomingCancelling,
      enrolled: _enrolled,
      endpoint: _advertised,
      localAddress: _localAddress,
      deviceId: _material?.deviceId,
      deviceName: _advertisedName ?? deviceName,
      invitation: _invitation,
      awaitingApproval: _pending == null || _approval?.isCompleted != false
          ? null
          : LocalSyncPeer(
              id: _approvalId!,
              name: _pending!.name,
              endpoint: _pending!.endpoint,
              fingerprint: _pending!.pin,
            ),
      failure: _error,
      lastSync: _lastSync,
      run: _run,
      notesNeedFolder: _notesNeedFolder,
      joining: _joining,
      discovering: _discovery != null,
      nearby: _nearby.values.map((device) => device.peer),
      pairingCode: _pendingPairCode,
      pairReview: _pairReview,
      confirmingDevice: _peers[_approvedPeer?.id]?.confirmed == true
          ? null
          : _approvedPeer?.name,
      peers: _enrolled
          ? _peers.values.where((p) => p.verified).map((p) => p.summary)
          : const [],
      unverifiedPeers: _enrolled
          ? _peers.values
                .where((p) => p.confirmed && !p.verified)
                .map((p) => p.summary)
          : const [],
      conflictCount: _conflictCount,
      pendingCount: _pendingCount,
      separateConflicts: _conflictSession.separate,
      conflictOwnerId: _conflictSession.owner?.deviceId,
      deliveringConflict: _conflictSession.deliveryPeerId != null,
      sections: _sections,
    );
    if (!_states.isClosed) _states.add(_state);
    _scheduleConflictDelivery();
  }

  Future<String> _pairingName(int generation) async {
    final name = (await resolveDeviceName?.call())?.trim();
    _live(generation);
    final value = name == null || name.isEmpty ? deviceName.trim() : name;
    final end = value.length <= 80
        ? value.length
        : value.codeUnitAt(80) >= 0xDC00 && value.codeUnitAt(80) <= 0xDFFF
        ? 79
        : 80;
    return _advertisedName = end == 0 ? 'Устройство' : value.substring(0, end);
  }

  void _live(int generation) {
    if (!_active || generation != _generation) {
      throw const LocalSyncException.forReason(LocalSyncFailure.stopped);
    }
  }

  Future<void> _refresh() async {
    _datasetId = (await data.existingIdentity())?.datasetId;
    _enrolled = _datasetId != null;
    if (_enrolled) {
      final counts = await data.issueCounts();
      _conflictCount = counts.conflicts;
      _pendingCount = counts.pending;
      if (_conflictCount > 0 &&
          SyncPayload.preferenceTypes.any((type) => !_showsConflict(type))) {
        final conflicts = await data.conflicts();
        _conflictCount -= conflicts.keys
            .where((key) => !_showsConflict(SyncPayload.typeOf(key)))
            .length;
      }
    }
    _emit();
  }

  @override
  Future<void> setDiscoveryVisible(bool visible) async {
    _live(_generation);
    _discoveryVisible = visible;
    if (visible) await _networkStartup;
    await _configureDiscovery();
    if (_active) _emit();
  }

  bool get _needsDiscovery =>
      _discoveryVisible ||
      _resolvingPeer ||
      (_server != null &&
          _wantsListening &&
          _peers.values.any((peer) => peer.verified));

  Future<void> _configureDiscovery() async {
    if (!_active || !_needsDiscovery) {
      _closeDiscovery();
      return;
    }
    if (_discovery != null) return;
    await (_openingDiscovery ??= _openDiscovery().whenComplete(
      () => _openingDiscovery = null,
    ));
  }

  Future<void> _openDiscovery() async {
    final generation = _generation;
    _live(generation);
    final revision = _discoveryRevision;
    if (!_active || revision != _discoveryRevision) return;
    if (!_needsDiscovery || _material == null) {
      _emit();
      return;
    }

    try {
      await _pairingName(generation);
      if (revision != _discoveryRevision) return;
      final socket = await RawDatagramSocket.bind(
        options.bindAddress,
        options.discoveryPort,
        reuseAddress: false,
      );
      if (!_active || revision != _discoveryRevision || !_needsDiscovery) {
        socket.close();
        return;
      }
      _discovery = _LanDiscovery(
        socket,
        options,
        advertisement: _advertisement,
        onDevice: _rememberNearby,
        expire: _expireNearby,
      )..probe();
    } on SocketException {
      // QR pairing remains available when this network blocks UDP discovery.
    }
    if (_active && revision == _discoveryRevision) _emit();
  }

  bool get _discoverable =>
      _discovery != null &&
      _server != null &&
      _advertised != null &&
      _datasetId != null &&
      _material != null &&
      !_busy &&
      _incoming == null &&
      _pending == null &&
      _approvedPeer == null;

  Map<String, Object?>? _advertisement() => !_discoverable
      ? null
      : {
          'id': _material!.deviceId,
          'name': _advertisedName ?? deviceName,
          'dataset': _datasetId,
          'port': _server!.port,
          'pin': _fingerprint(_material!.certificatePem),
        };

  void _rememberNearby(_NearbyDevice device) {
    final localId = _material?.deviceId;
    final id = device.peer.id;
    final paired = _peers[id];
    if ((!_discoveryVisible && paired == null) ||
        (paired != null &&
            (paired.pin != device.peer.fingerprint ||
                device.dataset != _datasetId))) {
      return;
    }
    if (localId == null ||
        id == localId ||
        _nearby.length >= 64 && !_nearby.containsKey(id)) {
      return;
    }
    final old = _nearby[id];
    _nearby[id] = device;
    if (old == null || !old.sameDevice(device)) _emit();
    if (!_busy &&
        _incoming == null &&
        paired?.verified == true &&
        paired!.endpoint != device.peer.endpoint) {
      unawaited(_reconnectNearby(id));
    }
  }

  void _expireNearby() {
    final count = _nearby.length;
    final now = DateTime.now();
    _nearby.removeWhere((_, device) => !device.expires.isAfter(now));
    if (count != _nearby.length) _emit();
  }

  void _closeDiscovery() {
    _discoveryRevision++;
    _discovery?.close();
    _discovery = null;
    _nearby.clear();
  }

  Future<void> _reconnectNearby(String id) async {
    try {
      await _accept((g) => _adoptNearby(id, g), reportError: false);
    } catch (_) {
      // Discovery is a hint. Keep the saved address if authentication fails.
    }
  }

  _NearbyDevice? _candidate(String id) {
    final peer = _peers[id];
    final nearby = _nearby[id];
    return peer?.verified == true &&
            nearby != null &&
            nearby.expires.isAfter(DateTime.now()) &&
            nearby.dataset == _datasetId &&
            nearby.peer.fingerprint == peer!.pin
        ? nearby
        : null;
  }

  Future<void> _adoptNearby(String id, int g, {_OutgoingSync? outgoing}) async {
    final nearby = _candidate(id);
    final saved = _peers[id];
    if (nearby == null ||
        saved == null ||
        saved.endpoint == nearby.peer.endpoint) {
      return;
    }
    final candidate = saved.confirm(null, nearby.peer.endpoint);
    final identity = await _syncIdentity();
    final name = await _RemoteStore(
      this,
      candidate,
      g,
      identity,
      outgoing: outgoing,
    ).hello();
    _trusted(saved, g);
    await _save({..._peers, id: candidate.confirm(name)}, g);
  }

  Future<bool> _rediscover(String id, int g, _OutgoingSync outgoing) async {
    final previous = _peers[id]?.endpoint;
    _resolvingPeer = true;
    StreamSubscription<LocalSyncState>? subscription;
    Timer? timer;
    try {
      await _configureDiscovery();
      if (_discovery == null) return false;
      if (_candidate(id) == null || _candidate(id)!.peer.endpoint == previous) {
        final ready = Completer<void>();
        subscription = states.listen(
          (_) {
            final candidate = _candidate(id);
            if (candidate != null &&
                candidate.peer.endpoint != previous &&
                !ready.isCompleted) {
              ready.complete();
            }
          },
          onDone: () {
            if (!ready.isCompleted) ready.complete();
          },
        );
        timer = Timer(
          options.timeout < const Duration(seconds: 3)
              ? options.timeout
              : const Duration(seconds: 3),
          () {
            if (!ready.isCompleted) ready.complete();
          },
        );
        _discovery?.probe();
        await Future.any([ready.future, outgoing.cancelledSignal.future]);
      }
      _live(g);
      outgoing.check();
      await _adoptNearby(id, g, outgoing: outgoing);
      return _peers[id]?.endpoint != previous;
    } finally {
      timer?.cancel();
      await subscription?.cancel();
      if (_active && g == _generation) {
        _resolvingPeer = false;
        await _configureDiscovery();
      }
    }
  }

  Future<void> _checkNetwork() async {
    if (_checkingNetwork || !_active || _busy || _incoming != null) return;
    final g = _generation;
    _checkingNetwork = true;
    try {
      await _configureDiscovery();
      if (options.bindAddress != '0.0.0.0' && options.addressProvider == null) {
        return;
      }
      final choices = (await addresses().timeout(
        options.timeout,
      )).where(_isLan).toList();
      if (!_active ||
          g != _generation ||
          _busy ||
          _incoming != null ||
          choices.contains(_localAddress)) {
        return;
      }
      if (choices.isEmpty && _localAddress == null) return;
      await _accept((generation) async {
        // Recreate the UDP socket on the new interface and drop stale hints.
        _closeDiscovery();
        if (choices.isEmpty) {
          _localAddress = null;
          _advertised = null;
          if (_wantsListening) _error = LocalSyncException.missingLocalIp;
          _emit();
        } else {
          final address = choices.first;
          _localAddress = address;
          if (_wantsListening) await _listen(address, generation);
          await _saveNetwork(listening: _wantsListening);
          if (_error?.reason == LocalSyncFailure.missingLocalIp) _error = null;
          _emit();
        }
      }, reportError: false);
    } catch (_) {
      // Transient network loss is retried while the application is running.
    } finally {
      if (g == _generation) _checkingNetwork = false;
    }
  }

  Future<T> _accept<T>(
    Future<T> Function(int) action, {
    bool busy = true,
    bool reportError = true,
  }) {
    final generation = _generation;
    _live(generation);
    if (_networkStartup case final startup?) {
      return startup.then((_) {
        _live(generation);
        return _accept(action, busy: busy, reportError: reportError);
      });
    }
    if (busy && (_busy || _incoming != null)) {
      throw const LocalSyncException.forReason(LocalSyncFailure.busy);
    }
    if (busy) _busy = true;
    if (reportError) _error = null;
    _emit();
    final f = Future<T>(() => action(generation));
    late Future<void> tracked;
    tracked = f
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() => _inflight.remove(tracked));
    _inflight.add(tracked);
    return f
        .catchError((Object error, StackTrace stack) {
          if (reportError && _active && generation == _generation) {
            _error = error is LocalSyncException
                ? error
                : const LocalSyncException.forReason(
                    LocalSyncFailure.exchangeFailed,
                  );
          }
          Error.throwWithStackTrace(error, stack);
        })
        .whenComplete(() {
          if (generation == _generation) {
            if (busy) _busy = false;
            _emit();
          }
        });
  }

  @override
  Future<void> start() {
    if (_stopping != null) return _stopping!.then((_) => start());
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<void> _start() async {
    if (_active) return;
    _generation++;
    _active = true;
    _busy = false;
    _error = null;
    _run = null;
    _notesNeedFolder = false;
    if (_states.isClosed) _states = StreamController.broadcast();
    final generation = _generation;
    _conflictSession = await conflictSessions?.read() ?? _conflictSession;
    _sections = Set.unmodifiable(
      await sectionSettings?.readSections() ?? _sections,
    );
    if (!_active || generation != _generation) return;
    await _refresh();
    if (!_active || generation != _generation) return;
    if (!deferNetworkStartup) {
      await _startNetwork(generation);
      return;
    }
    _busy = true;
    _emit();
    _networkStartup = _startNetwork(generation).whenComplete(() {
      _networkStartup = null;
      if (_active && generation == _generation) {
        _busy = false;
        _emit();
      }
    });
  }

  Future<void> _startNetwork(int generation) async {
    try {
      await _load(generation);
    } catch (_) {
      if (!_active || generation != _generation) return;
      _error = const LocalSyncException.forReason(
        LocalSyncFailure.secretStorageUnavailable,
      );
    }
    if (!_active || generation != _generation) return;
    try {
      await _restoreNetwork(generation);
    } catch (_) {
      if (!_active || generation != _generation) return;
      _error ??= const LocalSyncException.forReason(
        LocalSyncFailure.restoreReceiveFailed,
      );
      _emit();
    }
    if (_active && generation == _generation && _material != null) {
      _networkTimer?.cancel();
      _networkTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_checkNetwork()),
      );
      await _configureDiscovery();
    }
  }

  Future<void> _load(int generation) async {
    if (_material != null) return;
    try {
      await (_loading ??= () async {
        final text = await secrets.read().timeout(options.timeout);
        _live(generation);
        final existing = await data.existingIdentity();
        _live(generation);
        if (text == null) {
          final id = existing?.deviceId ?? const Uuid().v4();
          _material =
              await (options.identityFactory ?? generateSyncTlsIdentity)(id);
          _live(generation);
          if (_material!.deviceId != id) {
            throw const FormatException('Wrong TLS identity.');
          }
          await _save({}, generation);
        } else {
          final m = jsonDecode(text) as Map<String, dynamic>;
          if (m['version'] != 1) {
            throw const FormatException('Unknown credential version.');
          }
          final id = _id(m['deviceId']);
          if (existing != null && existing.deviceId != id) {
            throw const LocalSyncException.forReason(
              LocalSyncFailure.deviceKeyMismatch,
            );
          }
          _material = SyncTlsMaterial(
            id,
            m['certificate'] as String,
            m['key'] as String,
          );
          _peers = {
            for (final raw in m['peers'] as List)
              _id((raw as Map<String, dynamic>)['id']): _Peer.fromJson(raw),
          };
        }
        _emit();
      }());
    } catch (_) {
      _material = null;
      _loading = null;
      _peers = {};
      rethrow;
    }
  }

  Future<void> _save(Map<String, _Peer> peers, int generation) async {
    _live(generation);
    final m = _material!;
    await secrets.write(
      jsonEncode({
        'version': 1,
        'deviceId': m.deviceId,
        'certificate': m.certificatePem,
        'key': m.privateKeyPem,
        'peers': peers.values.map((p) => p.toJson()).toList(),
      }),
    );
    _live(generation);
    _peers = peers;
    _emit();
    await _configureDiscovery();
  }

  @override
  Future<List<String>> addresses() async {
    final provider = options.addressProvider;
    if (provider != null) return provider();
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    int rank(String name) {
      final label = name.toLowerCase();
      if (RegExp(
        r'vethernet|virtual|vmware|virtualbox|wsl|docker|vpn|tailscale|wireguard|hyper-v',
      ).hasMatch(label)) {
        return 2;
      }
      if (RegExp(r'wi-?fi|wlan|ethernet|^en|^eth|беспровод').hasMatch(label)) {
        return 0;
      }
      return 1;
    }

    final candidates =
        [
          for (final network in interfaces)
            for (final address in network.addresses)
              if (_isLan(address.address) && !address.isLoopback)
                (
                  address: address.address,
                  rank: address.isLinkLocal ? 3 : rank(network.name),
                ),
        ]..sort((a, b) {
          final priority = a.rank.compareTo(b.rank);
          return priority == 0 ? a.address.compareTo(b.address) : priority;
        });
    return {for (final item in candidates) item.address}.toList();
  }

  Future<void> _restoreNetwork(int generation) async {
    final preferred = await networkSettings?.read().timeout(options.timeout);
    _wantsListening = preferred?.listening == true;
    final choices = (await addresses().timeout(
      options.timeout,
    )).where(_isLan).toList();
    _live(generation);
    final peerNetworks = {
      for (final peer in _peers.values)
        Uri.parse(peer.endpoint).host.split('.').take(3).join('.'),
    };
    final automatic = choices
        .where(
          (host) => peerNetworks.contains(host.split('.').take(3).join('.')),
        )
        .firstOrNull;
    _localAddress = choices.contains(preferred?.address)
        ? preferred?.address
        : automatic ?? choices.firstOrNull;
    _emit();
    final address = _localAddress;
    if (preferred?.listening == true && _enrolled && _material != null) {
      if (address == null) {
        _error = LocalSyncException.missingLocalIp;
        _emit();
      } else {
        await _listen(address, generation);
      }
    }
  }

  @override
  Future<void> createSpace() => _accept((g) async {
    await _load(g);
    _live(g);
    final existing = await data.existingIdentity();
    _live(g);
    if (existing == null) {
      await data.enroll(
        const Uuid().v4(),
        _material!.deviceId,
        requireEmpty: false,
      );
    }
    await _refresh();
  });
  SecurityContext _context() {
    final context = SecurityContext(withTrustedRoots: false)
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_2
      ..useCertificateChainBytes(utf8.encode(_material!.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(_material!.privateKeyPem));
    return context;
  }

  Future<void> _listen(String host, int generation) async {
    await _load(generation);
    _live(generation);
    if (_server == null) {
      final server = await HttpServer.bindSecure(
        options.bindAddress,
        options.port,
        _context(),
      );
      if (!_active || generation != _generation) {
        await server.close(force: true);
        _live(generation);
      }
      server.idleTimeout = options.timeout;
      _server = server;
      _subscription = server.listen(
        (request) {
          if (!_active || _inflight.length >= 8) {
            request.response.statusCode = 503;
            unawaited(request.response.close());
            return;
          }
          late Future<void> tracked;
          tracked = _handle(
            request,
            generation,
          ).whenComplete(() => _inflight.remove(tracked));
          _inflight.add(tracked);
        },
        onError: (Object _) {
          _error = const LocalSyncException.forReason(
            LocalSyncFailure.acceptFailed,
          );
          _emit();
        },
      );
    }
    _advertised = Uri(
      scheme: 'https',
      host: host,
      port: _server!.port,
      path: '/',
    ).toString();
    _localAddress = host;
    _emit();
  }

  @override
  Future<void> listen(String host) => _accept((g) async {
    await _listen(_requireLocalIp(host), g);
    await _saveNetwork(listening: true);
  });

  Future<void> _saveNetwork({required bool listening}) async {
    _wantsListening = listening;
    await networkSettings?.write((
      address: _localAddress,
      listening: listening,
    ));
    await _configureDiscovery();
  }

  Future<void> _closeListener() async {
    if (_incoming != null) _endIncoming(LocalSyncPhase.failed);
    _inviteHash = null;
    _invitation = null;
    _inviteDeadline = null;
    if (_approval != null && !_approval!.isCompleted) {
      _approval!.completeError(
        const LocalSyncException.forReason(LocalSyncFailure.invitationClosed),
      );
    }
    _pending = null;
    _approval = null;
    _clearApprovedPeer();
    final server = _server;
    _server = null;
    _advertised = null;
    try {
      await _subscription?.cancel();
    } finally {
      _subscription = null;
      await server?.close(force: true);
    }
    _emit();
  }

  void _clearApprovedPeer() {
    _confirmationTimer?.cancel();
    _confirmationTimer = null;
    _approvedPeer = null;
    _pendingPairCode = null;
  }

  Future<void> _completePair(_Peer peer) => _accept((generation) async {
    final saved = _peers[peer.id];
    if (saved != null && saved.confirmed && saved.token == peer.token) return;
    if (!identical(_approvedPeer, peer)) throw const _PeerNotAuthorized();
    _confirmationTimer?.cancel();
    try {
      await _save({..._peers, peer.id: peer.confirm()}, generation);
    } finally {
      _clearApprovedPeer();
    }
  });

  @override
  Future<void> closeListener() => _accept((_) async {
    try {
      await _saveNetwork(listening: false);
    } finally {
      await _closeListener();
    }
  });
  @override
  Future<void> invite(String host) => _accept((g) async {
    final localIp = _requireLocalIp(host);
    if (await data.existingIdentity() == null) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.createSpaceFirst,
      );
    }
    _live(g);
    await _listen(localIp, g);
    await _saveNetwork(listening: true);
    if (_pending != null || _approvedPeer != null) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.decidePendingPairing,
      );
    }
    await _pairingName(g);
    final identity = (await data.existingIdentity())!;
    final secret = _randomSecret();
    _inviteHash = _hash(secret);
    _inviteDeadline = DateTime.now().add(const Duration(minutes: 5));
    _invitation = base64UrlEncode(
      utf8.encode(
        jsonEncode({
          'protocol': 1,
          'confirmPairing': true,
          'endpoint': _advertised,
          'fingerprint': _fingerprint(_material!.certificatePem),
          'deviceId': identity.deviceId,
          'datasetId': identity.datasetId,
          'secret': secret,
          'expires': _inviteDeadline!.toUtc().toIso8601String(),
        }),
      ),
    );
    _emit();
  });
  @override
  Future<void> join(String invitation, String host) =>
      _withJoining((g) => _join(invitation, host, g));

  @override
  Future<void> joinNearby(String peerId, String host) => _withJoining((
    g,
  ) async {
    if (_peers[peerId]?.confirmed == true) {
      throw const LocalSyncException.forReason(LocalSyncFailure.alreadyPaired);
    }
    final device = _nearby[peerId];
    if (device == null || !device.expires.isAfter(DateTime.now())) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.nearbyDeviceGone,
      );
    }
    await _pairWith(
      uri: _endpoint(device.peer.endpoint),
      pin: device.peer.fingerprint,
      remoteId: device.peer.id,
      dataset: device.dataset,
      localIp: _requireLocalIp(host),
      generation: g,
      nearby: device.peer,
    );
  });

  Future<void> _withJoining(Future<void> Function(int) action) =>
      _accept((g) async {
        _joining = true;
        _emit();
        try {
          await action(g);
        } finally {
          _joining = false;
          _pairReview = null;
          _pairDecision = null;
        }
      });

  Future<void> _join(String invitation, String host, int g) async {
    final localIp = _requireLocalIp(host);
    if (invitation.length > 16384) {
      throw const FormatException('Invitation too large.');
    }
    final m =
        jsonDecode(
              utf8.decode(
                base64Url.decode(base64Url.normalize(invitation.trim())),
              ),
            )
            as Map<String, dynamic>;
    if (m['protocol'] != 1 ||
        !DateTime.parse(m['expires'] as String).isAfter(DateTime.now())) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.invalidInvitation,
      );
    }
    final uri = _endpoint(m['endpoint'] as String? ?? '');
    final pin = _pin(m['fingerprint']);
    final remoteId = _id(m['deviceId']);
    final dataset = _id(m['datasetId']);
    final secret = m['secret'] as String;
    if (secret.length < 40 || secret.length > 128) {
      throw const FormatException('Invalid invitation.');
    }
    if (m['confirmPairing'] != true) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.updateBothDevices,
      );
    }
    await _pairWith(
      uri: uri,
      pin: pin,
      remoteId: remoteId,
      dataset: dataset,
      localIp: localIp,
      generation: g,
      secret: secret,
    );
  }

  Future<void> _pairWith({
    required Uri uri,
    required String pin,
    required String remoteId,
    required String dataset,
    required String localIp,
    required int generation,
    String? secret,
    LocalSyncPeer? nearby,
  }) async {
    final g = generation;
    final existing = await data.existingIdentity();
    if (existing != null && existing.datasetId != dataset) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.belongsToAnotherSpace,
      );
    }
    if (existing == null && !await data.canJoin()) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.requiresEmptyDatabase,
      );
    }
    _live(g);
    await _listen(localIp, g);
    if (remoteId == _material!.deviceId) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.cannotPairWithSelf,
      );
    }
    final nonce = nearby == null ? null : _randomNonce();
    final localPin = _fingerprint(_material!.certificatePem);
    final invitationHash = _hash(secret ?? nonce!);
    if (nearby != null) {
      _pairReview = (
        peer: nearby,
        code: _comparisonCode(pin, localPin, nonce!),
        canConfirm: false,
      );
      _emit();
    }
    var peer = _peers[remoteId];
    if (peer == null ||
        peer.invitationHash != invitationHash ||
        peer.endpoint != uri.toString() ||
        peer.pin != pin) {
      final response = await _post(
        uri,
        pin,
        '/v1/pair',
        {
          'protocol': 1,
          'confirmPairing': true,
          'secret': ?secret,
          'nearbyNonce': ?nonce,
          'datasetId': dataset,
          'deviceId': _material!.deviceId,
          'name': await _pairingName(g),
          'endpoint': _advertised,
          'pin': localPin,
        },
        g,
        timeout: options.pairingTimeout + const Duration(seconds: 5),
      );
      _live(g);
      if (response['deviceId'] != remoteId ||
          response['datasetId'] != dataset) {
        throw const FormatException('Pairing identity mismatch.');
      }
      if (response['confirmPairing'] != true) {
        throw const LocalSyncException.forReason(
          LocalSyncFailure.updateBothDevices,
        );
      }
      peer = _Peer.fromJson({
        'id': remoteId,
        'name': response['name'],
        'endpoint': uri.toString(),
        'pin': pin,
        'token': response['token'],
        'invitationHash': invitationHash,
      });
      if (nearby != null) await _waitForPairDecision(peer, dataset, g);
      await data.enroll(
        dataset,
        _material!.deviceId,
        requireEmpty: existing == null,
      );
      _live(g);
      _enrolled = true;
      await _save({..._peers, peer.id: peer}, g);
    }
    try {
      final confirmation = await _post(
        uri,
        pin,
        '/v1/pair/confirm',
        {'protocol': 1, 'datasetId': dataset},
        g,
        token: peer.token,
        deviceId: _material!.deviceId,
      );
      if (confirmation['confirmed'] != true) {
        throw const FormatException('Pairing confirmation is missing.');
      }
    } on _PeerNotAuthorized {
      await _save(Map.of(_peers)..remove(peer.id), g);
      throw const LocalSyncException.forReason(
        LocalSyncFailure.confirmationExpired,
      );
    }
    await _save({..._peers, peer.id: peer.confirm()}, g);
    await _saveNetwork(listening: true);
    await _refresh();
  }

  Future<void> _waitForPairDecision(_Peer peer, String dataset, int g) async {
    final decision = _pairDecision = Completer<bool>();
    final review = _pairReview!;
    _pairReview = (peer: review.peer, code: review.code, canConfirm: true);
    _emit();
    final accepted = await decision.future.timeout(
      options.pairingTimeout,
      onTimeout: () => false,
    );
    _live(g);
    if (accepted) return;
    try {
      await _post(
        _endpoint(peer.endpoint),
        peer.pin,
        '/v1/pair/cancel',
        {'protocol': 1, 'datasetId': dataset},
        g,
        token: peer.token,
        deviceId: _material!.deviceId,
        timeout: const Duration(seconds: 2),
      );
    } catch (_) {
      // The receiver also expires an approved pairing that never completes.
    }
    throw const LocalSyncException.forReason(LocalSyncFailure.pairingCancelled);
  }

  @override
  Future<void> confirmNearby(bool accepted) async {
    _live(_generation);
    final decision = _pairDecision;
    final review = _pairReview;
    if (review == null || decision == null || decision.isCompleted) {
      throw const LocalSyncException.forReason(LocalSyncFailure.requestClosed);
    }
    _pairReview = (peer: review.peer, code: review.code, canConfirm: false);
    decision.complete(accepted);
    _emit();
  }

  @override
  Future<void> approve(String id) => _accept((g) async {
    final pending = _pending;
    final approval = _approval;
    if (pending == null ||
        _approvalId != id ||
        approval == null ||
        approval.isCompleted) {
      throw const LocalSyncException.forReason(LocalSyncFailure.requestClosed);
    }
    _live(g);
    _approvedPeer = pending;
    _confirmationTimer = Timer(options.pairingTimeout, () {
      if (!identical(_approvedPeer, pending)) return;
      _clearApprovedPeer();
      _error = const LocalSyncException.forReason(
        LocalSyncFailure.pairingDidNotComplete,
      );
      _emit();
    });
    approval.complete(pending.token);
  });
  @override
  Future<void> reject(String id) => _accept((_) async {
    if (_pending == null || _approvalId != id) {
      throw const LocalSyncException.forReason(LocalSyncFailure.requestClosed);
    }
    if (_approval != null && !_approval!.isCompleted) {
      _approval!.completeError(
        const LocalSyncException.forReason(LocalSyncFailure.pairingDeclined),
      );
    }
  });
  @override
  Future<void> revoke(String id) => _accept((g) async {
    await _load(g);
    final peers = Map<String, _Peer>.of(_peers)..remove(id);
    await _save(peers, g);
    await _forgetConflictPeer(id);
  });

  Future<void> _forgetConflictPeer(String id) async {
    if (_conflictSession.owner?.peerId == id ||
        _conflictSession.deliveryPeerId == id) {
      await _writeConflictSession((
        separate: _conflictSession.separate,
        owner: _conflictSession.owner?.peerId == id
            ? null
            : _conflictSession.owner,
        deliveryPeerId: _conflictSession.deliveryPeerId == id
            ? null
            : _conflictSession.deliveryPeerId,
      ));
      _emit();
    }
  }

  void _trusted(_Peer peer, int generation) {
    _live(generation);
    final saved = _peers[peer.id];
    if (saved == null || !saved.confirmed || saved.token != peer.token) {
      throw const LocalSyncException.forReason(LocalSyncFailure.accessRevoked);
    }
  }

  @override
  Future<void> verifyPair(String id) => _accept((g) async {
    await _load(g);
    final peer = _peers[id];
    if (peer == null || !peer.confirmed) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.deviceNotPaired,
      );
    }
    if (peer.verified) return;
    final identity = await _syncIdentity();
    String? name;
    try {
      name = await _RemoteStore(this, peer, g, identity).hello();
    } on _PeerNotAuthorized {
      await _removeUntrustedPeer(id, g);
    }
    _trusted(peer, g);
    await _save({..._peers, id: peer.confirm(name)}, g);
  });

  Future<SyncIdentity> _syncIdentity() async {
    final identity = await data.existingIdentity();
    if (identity == null || identity.deviceId != _material!.deviceId) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.finishSpaceSetup,
      );
    }
    return identity;
  }

  Future<Never> _removeUntrustedPeer(String id, int generation) async {
    await _save(Map.of(_peers)..remove(id), generation);
    await _forgetConflictPeer(id);
    throw const LocalSyncException.forReason(
      LocalSyncFailure.accessNotConfirmed,
    );
  }

  @override
  Future<void> synchronize(String id) async {
    await _checkNetwork();
    return _accept((g) {
      _conflictDeliveryPaused = false;
      return _synchronize(id, g);
    });
  }

  @override
  Future<void> cancelSynchronization() async {
    _live(_generation);
    final outgoing = _outgoing;
    if (outgoing == null) return;
    _conflictDeliveryPaused = true;
    _conflictDelivery?.cancel();
    _conflictDelivery = null;
    outgoing.cancel();
    _emit();
    await outgoing.finished.future;
  }

  Future<void> _synchronize(
    String id,
    int g, {
    bool preserveOwner = false,
  }) async {
    final outgoing = _OutgoingSync();
    _outgoing = outgoing;
    _RemoteStore? remote;
    void update(LocalSyncPhase phase, [SyncTransferProgress? transfer]) {
      if (!_active || g != _generation) return;
      _run = LocalSyncRun(id, phase, transfer ?? _run?.transfer);
      _emit();
    }

    _run = LocalSyncRun(id, LocalSyncPhase.connecting);
    _notesNeedFolder = false;
    _emit();
    try {
      await _load(g);
      outgoing.check();
      try {
        await _adoptNearby(id, g, outgoing: outgoing);
      } catch (_) {
        // A failed discovery hint must not prevent use of the trusted address.
      }
      _live(g);
      outgoing.check();
      final savedPeer = _peers[id];
      if (savedPeer == null || !savedPeer.verified) {
        throw const LocalSyncException.forReason(
          LocalSyncFailure.deviceNotPaired,
        );
      }
      var peer = savedPeer;
      final identity = await _syncIdentity();
      outgoing.check();
      void check() {
        _trusted(peer, g);
        outgoing.check();
      }

      remote = _RemoteStore(
        this,
        peer,
        g,
        identity,
        runId: const Uuid().v4(),
        outgoing: outgoing,
      );
      try {
        await remote.hello(preserveConflictOwner: preserveOwner);
      } catch (error) {
        final retryable =
            error is HandshakeException ||
            error is LocalSyncException &&
                {
                  LocalSyncFailure.unreachable,
                  LocalSyncFailure.timeout,
                  LocalSyncFailure.certificateChanged,
                }.contains(error.reason);
        if (!retryable || !await _rediscover(id, g, outgoing)) rethrow;
        peer = _peers[id]!;
        remote = _RemoteStore(
          this,
          peer,
          g,
          identity,
          runId: const Uuid().v4(),
          outgoing: outgoing,
        );
        await remote.hello(preserveConflictOwner: preserveOwner);
      }
      check();
      final sections = remote.sections ?? SyncSection.revisions;
      await _reconcileFiles(sections);
      check();
      final files = sections.contains(SyncSection.attachments)
          ? await _planAttachments(
              remote,
              _AttachmentTransfer(openAttachments!()),
            )
          : null;
      Future<void> report(SyncTransferProgress progress) async {
        check();
        update(LocalSyncPhase.transferring, progress);
        await remote!.progress(progress);
      }

      check();
      late SyncTransferProgress revisions;
      await SyncEngine().exchange(
        _GuardedStore(_revisionStore(remote.sections), check),
        remote,
        onProgress: (progress) async {
          revisions = progress;
          await report(
            files == null
                ? progress
                : SyncTransferProgress(
                    {...progress.planned, SyncSection.attachments: files.total},
                    progress.transferred,
                    progress.active,
                  ),
          );
        },
      );
      if (files != null && files.total > 0) {
        Future<void> fileProgress(int done) => report(
          SyncTransferProgress(
            {...revisions.planned, SyncSection.attachments: files.total},
            {...revisions.transferred, SyncSection.attachments: done},
            done < files.total ? {SyncSection.attachments} : {},
          ),
        );
        await fileProgress(0);
        await files.send(fileProgress);
      }
      check();
      update(LocalSyncPhase.applying);
      await remote.applying();
      final localNotesReady = await _reconcileFiles(sections, apply: true);
      check();
      final remoteNotesReady = await remote.finish(localNotesReady);
      check();
      if (!preserveOwner) {
        await _setConflictOwner(
          remote.initiatorResolves
              ? (peerId: peer.id, deviceId: identity.deviceId)
              : null,
        );
      }
      _notesNeedFolder = !localNotesReady || !remoteNotesReady;
      await _finishConflictDelivery(id);
      check();
      await _refresh();
      check();
      _lastSync = DateTime.now();
      update(LocalSyncPhase.complete);
    } on LocalSyncException {
      if (outgoing.cancelled) {
        update(LocalSyncPhase.cancelled);
      } else {
        update(LocalSyncPhase.failed);
      }
      await remote?.abort(cancelled: outgoing.cancelled);
      if (!outgoing.cancelled) rethrow;
    } on _PeerNotAuthorized {
      update(LocalSyncPhase.failed);
      await _removeUntrustedPeer(id, g);
    } catch (_) {
      update(
        outgoing.cancelled ? LocalSyncPhase.cancelled : LocalSyncPhase.failed,
      );
      await remote?.abort(cancelled: outgoing.cancelled);
      if (!outgoing.cancelled) rethrow;
    } finally {
      if (identical(_outgoing, outgoing)) _outgoing = null;
      outgoing.finished.complete();
    }
  }

  @override
  Future<Map<String, List<SyncRevision>>> conflicts() async {
    final conflicts = await data.conflicts();
    return {
      for (final entry in conflicts.entries)
        if (_showsConflict(SyncPayload.typeOf(entry.key)))
          entry.key: entry.value,
    };
  }

  bool _showsConflict(String type) =>
      !SyncPayload.preferenceTypes.contains(type) ||
      _sections.contains(SyncSection.forEntity(type));

  @override
  Future<SyncRevision?> noteMergeBase(Set<String> revisionIds) async {
    final reader = data;
    return reader is SyncNoteMergeBaseReader
        ? (reader as SyncNoteMergeBaseReader).noteMergeBase(revisionIds)
        : null;
  }

  @override
  Future<Map<String, String>> entityNames({bool liveOnly = false}) =>
      data.entityNames(liveOnly: liveOnly);
  @override
  Future<List<LocalSyncPending>> pending() => data.pendingRepairs();
  @override
  Future<void> repair(
    SyncRevision revision,
    String payload,
    Set<String> expected,
  ) => _accept((g) async {
    _live(g);
    await data.repair(revision, payload, expected);
    await _refresh();
  });
  @override
  Future<void> resolve(
    SyncRevision chosen,
    Set<String> expected, {
    String? mergedPayload,
  }) => _accept((g) async {
    _live(g);
    if (!_showsConflict(chosen.entityType)) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.conflictChanged,
      );
    }
    final owner = _conflictSession.owner;
    if (owner != null && owner.deviceId != _material?.deviceId) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.conflictOwnerOnly,
      );
    }
    if (SyncPayload.externalEntities.contains(chosen.entityType)) {
      await _reconcileFiles({SyncSection.forEntity(chosen.entityType)});
      _live(g);
    }
    if (owner == null) {
      await data.resolve(chosen, expected, mergedPayload: mergedPayload);
    } else {
      final session = (
        separate: _conflictSession.separate,
        owner: owner,
        deliveryPeerId: owner.peerId,
      );
      await conflictSessions!.resolveAndQueueDelivery(
        chosen,
        expected,
        session,
        mergedPayload: mergedPayload,
      );
      _conflictSession = session;
      _conflictRetry = 2;
    }
    if (SyncPayload.externalEntities.contains(chosen.entityType)) {
      _live(g);
      await _reconcileFiles({
        SyncSection.forEntity(chosen.entityType),
      }, apply: true);
    }
    await _refresh();
  });

  @override
  Future<void> setSyncSections(Set<SyncSection> sections) => _accept((_) async {
    final next = Set<SyncSection>.unmodifiable(sections);
    await sectionSettings?.writeSections(next);
    _sections = next;
    await _refresh();
  });

  @override
  Future<void> setSeparateConflicts(bool enabled) => _accept((_) async {
    await _writeConflictSession((
      separate: enabled,
      owner: _conflictSession.owner,
      deliveryPeerId: _conflictSession.deliveryPeerId,
    ));
    _emit();
  });

  Future<void> _writeConflictSession(ConflictSession value) async {
    if (value == _conflictSession) return;
    await conflictSessions?.write(value);
    _conflictSession = value;
  }

  Future<void> _setConflictOwner(ConflictOwner? owner) =>
      _writeConflictSession((
        separate: _conflictSession.separate,
        owner: owner,
        deliveryPeerId: _conflictSession.deliveryPeerId,
      ));

  Future<void> _finishConflictDelivery(String peerId) async {
    if (_conflictSession.deliveryPeerId == peerId) {
      await _writeConflictSession((
        separate: _conflictSession.separate,
        owner: _conflictSession.owner,
        deliveryPeerId: null,
      ));
    }
  }

  void _scheduleConflictDelivery() {
    final peer = _conflictSession.deliveryPeerId;
    if (!_active ||
        _conflictDeliveryPaused ||
        _busy ||
        _incoming != null ||
        _sendingConflict ||
        _conflictDelivery != null ||
        peer == null ||
        _peers[peer]?.verified != true) {
      return;
    }
    _conflictDelivery = Timer(Duration(seconds: _conflictRetry), () async {
      _conflictDelivery = null;
      if (!_active ||
          _busy ||
          _incoming != null ||
          _conflictSession.deliveryPeerId != peer) {
        return;
      }
      _sendingConflict = true;
      try {
        await _accept(
          (g) => _synchronize(peer, g, preserveOwner: true),
          reportError: false,
        );
        _conflictRetry = 2;
      } catch (_) {
        _conflictRetry = min(_conflictRetry * 2, 60);
      } finally {
        _sendingConflict = false;
        _scheduleConflictDelivery();
      }
    });
  }

  Future<Map<String, dynamic>> _read(Stream<List<int>> stream) async {
    final bytes = <int>[];
    await for (final chunk in stream.timeout(options.timeout)) {
      if (bytes.length + chunk.length > 6 * 1024 * 1024) {
        throw const FormatException('Message too large.');
      }
      bytes.addAll(chunk);
    }
    return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _post(
    Uri uri,
    String pin,
    String path,
    Map<String, Object?> body,
    int generation, {
    String? token,
    String? deviceId,
    Duration? timeout,
    _OutgoingSync? outgoing,
  }) async {
    _live(generation);
    outgoing?.check();
    final client = HttpClient(context: SecurityContext(withTrustedRoots: false))
      ..connectionTimeout = options.timeout
      ..autoUncompress = false
      ..badCertificateCallback = (cert, _, _) =>
          sha256.convert(cert.der).toString() == pin;
    _clients.add(client);
    outgoing?.clients.add(client);
    try {
      return await (() async {
        final request = await client.postUrl(uri.replace(path: path));
        _live(generation);
        outgoing?.check();
        request.followRedirects = false;
        request.headers.contentType = ContentType.json;
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
          request.headers.set('X-Life-Device', deviceId!);
        }
        request.write(jsonEncode(body));
        final response = await request.close();
        outgoing?.check();
        final cert = response.certificate;
        if (cert == null || sha256.convert(cert.der).toString() != pin) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.certificateChanged,
          );
        }
        if (response.statusCode == 403 && token != null) {
          throw const _PeerNotAuthorized();
        }
        if (response.statusCode == 423) {
          throw const LocalSyncException.forReason(LocalSyncFailure.peerBusy);
        }
        if (response.statusCode == 409 &&
            (path == '/v1/plan' || path == '/v1/finish')) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.peerStorageFailed,
          );
        }
        if (response.statusCode != 200) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.requestDenied,
          );
        }
        return await _read(response);
      }()).timeout(timeout ?? options.timeout);
    } on SocketException {
      outgoing?.check();
      throw LocalSyncException(
        'Не удалось подключиться к ${uri.host}:${uri.port}. Проверьте адрес, '
        'приём в Pulse и доступ к локальной сети в VPN.',
        reason: LocalSyncFailure.unreachable,
        endpoint: '${uri.host}:${uri.port}',
      );
    } on TimeoutException {
      outgoing?.check();
      throw LocalSyncException(
        'Устройство ${uri.host}:${uri.port} не ответило вовремя. Проверьте '
        'приём в Pulse и доступ к локальной сети в VPN.',
        reason: LocalSyncFailure.timeout,
        endpoint: '${uri.host}:${uri.port}',
      );
    } finally {
      outgoing?.clients.remove(client);
      _clients.remove(client);
      client.close(force: true);
    }
  }

  Future<void> _beginIncoming(
    _Peer peer,
    String id,
    int generation, {
    required bool initiatorResolves,
    required bool preserveOwner,
    required String? endpoint,
    required Set<SyncSection>? sections,
  }) async {
    if (_busy || _incoming != null) throw const _SyncInUse();
    _incoming = (id: id, peerId: peer.id);
    _incomingSections = sections;
    _incomingFiles = sections?.contains(SyncSection.attachments) == true
        ? _AttachmentTransfer(openAttachments!())
        : null;
    _incomingCancelling = false;
    _run = LocalSyncRun(peer.id, LocalSyncPhase.connecting);
    _error = null;
    _notesNeedFolder = false;
    _touchIncoming();
    final operation = Completer<void>();
    _incomingOperations.add(operation.future);
    try {
      if (!peer.verified || (endpoint != null && endpoint != peer.endpoint)) {
        await _save({
          ..._peers,
          peer.id: peer.confirm(null, endpoint),
        }, generation);
      }
      if (!preserveOwner) {
        await _setConflictOwner(
          initiatorResolves ? (peerId: peer.id, deviceId: peer.id) : null,
        );
      }
      _trusted(peer, generation);
      await _reconcileFiles(sections ?? SyncSection.revisions);
      _trusted(peer, generation);
    } catch (_) {
      if (_incoming == (id: id, peerId: peer.id)) {
        _endIncoming(LocalSyncPhase.failed);
      }
      rethrow;
    } finally {
      operation.complete();
      _incomingOperations.remove(operation.future);
    }
    _emit();
  }

  void _touchIncoming() {
    _incomingTimeout?.cancel();
    if (_incomingCancelling) return;
    _incomingTimeout = Timer(options.timeout * 2, () {
      _endIncoming(LocalSyncPhase.failed);
    });
  }

  void _updateIncoming(LocalSyncPhase phase, [SyncTransferProgress? progress]) {
    if (_incomingCancelling) return;
    final incoming = _incoming!;
    _run = LocalSyncRun(incoming.peerId, phase, progress ?? _run?.transfer);
    _emit();
  }

  void _endIncoming(LocalSyncPhase phase) {
    final incoming = _incoming;
    if (incoming == null) return;
    _incoming = null;
    _incomingSections = null;
    _incomingFiles = null;
    _incomingCancelling = false;
    _incomingTimeout?.cancel();
    _incomingTimeout = null;
    _run = LocalSyncRun(incoming.peerId, phase, _run?.transfer);
    _emit();
  }

  Future<void> _handle(HttpRequest request, int generation) async {
    Completer<void>? operation;
    try {
      _live(generation);
      if (request.method != 'POST' ||
          request.headers.contentType?.mimeType != 'application/json') {
        throw const FormatException('Invalid request.');
      }
      final body = await _read(request).timeout(options.timeout);
      _live(generation);
      if (body['protocol'] != 1) {
        throw const FormatException('Unsupported protocol.');
      }
      final identity = await data.existingIdentity();
      _live(generation);
      if (identity == null) {
        throw const LocalSyncException.forReason(LocalSyncFailure.spaceNotSet);
      }
      Map<String, Object?> result;
      if (request.uri.path == '/v1/pair') {
        final nonce = body['nearbyNonce'];
        final source = request.connectionInfo?.remoteAddress.address;
        final invited =
            nonce == null &&
            _inviteHash != null &&
            _inviteDeadline?.isAfter(DateTime.now()) == true &&
            body['secret'] is String &&
            _hash(body['secret'] as String) == _inviteHash;
        final nearby =
            nonce is String &&
            _validNonce(nonce) &&
            source != null &&
            _isLan(source) &&
            _discoverable &&
            _discoveryVisible;
        if (body['confirmPairing'] != true ||
            !(invited || nearby) ||
            body['datasetId'] != identity.datasetId ||
            _pending != null ||
            _approvedPeer != null) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.invitationUsed,
          );
        }
        final peerId = _id(body['deviceId']);
        if (peerId == identity.deviceId || _peers.containsKey(peerId)) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.alreadyPaired,
          );
        }
        final endpoint = _endpoint(body['endpoint'] as String);
        final pending = _Peer.fromJson({
          'id': peerId,
          'name': body['name'],
          'endpoint': (nearby ? endpoint.replace(host: source) : endpoint)
              .toString(),
          'pin': body['pin'],
          'token': _randomSecret(),
        });
        final approval = Completer<String>();
        _approvalId = const Uuid().v4();
        _pending = pending;
        _approval = approval;
        _pendingPairCode = nearby
            ? _comparisonCode(
                _fingerprint(_material!.certificatePem),
                pending.pin,
                nonce,
              )
            : null;
        if (invited) {
          _inviteHash = null;
          _invitation = null;
        }
        _emit();
        try {
          final token = await approval.future.timeout(options.pairingTimeout);
          _live(generation);
          result = {
            'deviceId': identity.deviceId,
            'datasetId': identity.datasetId,
            'name': _advertisedName ?? deviceName,
            'token': token,
            'confirmPairing': true,
          };
        } finally {
          if (identical(_approval, approval)) {
            _pending = null;
            _approval = null;
            if (_approvedPeer == null) _pendingPairCode = null;
            _emit();
          }
        }
      } else {
        final id = request.headers.value('X-Life-Device');
        final path = request.uri.path;
        final cancelling = path == '/v1/pair/cancel';
        final completing = path == '/v1/pair/confirm' || cancelling;
        final approved = _approvedPeer;
        final peer = completing && approved != null && approved.id == id
            ? approved
            : _peers[id];
        final auth = request.headers.value(HttpHeaders.authorizationHeader);
        if (peer == null ||
            auth == null ||
            _hash(auth) != _hash('Bearer ${peer.token}')) {
          if (auth != null && id != null) throw const _PeerNotAuthorized();
          throw const LocalSyncException.forReason(
            LocalSyncFailure.notAuthorized,
          );
        }
        if (!completing) _trusted(peer, generation);
        if (body['datasetId'] != identity.datasetId) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.differentSpaces,
          );
        }
        final runId = body['runId'] == null ? null : _id(body['runId']);
        final inSession =
            runId != null && _incoming == (id: runId, peerId: peer.id);
        final sections = inSession ? _incomingSections : null;
        final store = _revisionStore(sections);
        final files = inSession ? _incomingFiles : null;
        if (path != '/v1/hello' && !completing) {
          if (runId == null && _restrictsRevisions) {
            throw const FormatException('Sync categories must be negotiated.');
          }
          if (runId != null || _incoming != null) {
            if (!inSession) throw const _SyncInUse();
            if (_incomingCancelling && path != '/v1/abort') {
              throw const _SyncInUse();
            }
            _touchIncoming();
          }
        }
        if (inSession && path != '/v1/abort') {
          operation = Completer<void>();
          _incomingOperations.add(operation.future);
        }
        switch (path) {
          case '/v1/pair/confirm':
            await _completePair(peer);
            result = {'confirmed': true};
          case '/v1/pair/cancel':
            if (!identical(_approvedPeer, peer)) {
              throw const _PeerNotAuthorized();
            }
            _clearApprovedPeer();
            _emit();
            result = {};
          case '/v1/hello':
            final name = _advertisedName ?? await _pairingName(generation);
            final initiatorResolves =
                _offerInitiator && body['initiatorResolves'] == true;
            Set<SyncSection>? selected;
            if (runId != null &&
                body['schema'] == SyncRevision.supportedSchema) {
              if (body['sections'] != null &&
                  data.store is SectionedSyncStore) {
                selected = _decodeSections(
                  body['sections'],
                ).intersection(_offeredSections);
              } else if (_restrictsRevisions) {
                throw const FormatException(
                  'Sync categories must be negotiated.',
                );
              }
              await _beginIncoming(
                peer,
                runId,
                generation,
                initiatorResolves: initiatorResolves,
                preserveOwner: body['preserveConflictOwner'] == true,
                sections: selected,
                endpoint: _verifiedSourceEndpoint(
                  body['receiveEndpoint'],
                  request.connectionInfo?.remoteAddress.address,
                ),
              );
            }
            result = {
              'deviceId': identity.deviceId,
              'datasetId': identity.datasetId,
              'schema': SyncRevision.supportedSchema,
              'name': name,
              'progress': true,
              'initiatorResolves': initiatorResolves,
              if (selected != null)
                'sections': selected.map((section) => section.name).toList(),
            };
          case '/v1/attachments':
            if (files == null) {
              throw const FormatException('Attachments are disabled.');
            }
            result = {
              'entries': (await files.manifest()).values
                  .map((entry) => entry.toJson())
                  .toList(),
            };
          case '/v1/attachments/pull':
            if (files == null) {
              throw const FormatException('Attachments are disabled.');
            }
            result = {
              'bytes': base64Encode(
                await files.chunk(body['key'] as String, body['offset'] as int),
              ),
            };
          case '/v1/attachments/push':
            if (files == null) {
              throw const FormatException('Attachments are disabled.');
            }
            await files.receive(
              SyncAttachment.fromJson(body['entry'] as Map<String, dynamic>),
              body['offset'] as int,
              _decodeAttachmentChunk(body['bytes']),
            );
            result = {};
          case '/v1/progress':
            if (!inSession) {
              throw const FormatException('Unknown sync session.');
            }
            if (body['applying'] == true) {
              _updateIncoming(LocalSyncPhase.applying);
            } else {
              _updateIncoming(
                LocalSyncPhase.transferring,
                _decodeProgress(body),
              );
            }
            result = {};
          case '/v1/abort':
            if (!inSession) {
              throw const FormatException('Unknown sync session.');
            }
            _incomingCancelling = true;
            if (body['cancelled'] == true) {
              _conflictDeliveryPaused = true;
              _conflictDelivery?.cancel();
              _conflictDelivery = null;
            }
            _incomingTimeout?.cancel();
            _emit();
            await Future.wait(_incomingOperations.toList());
            if (_incoming == (id: runId, peerId: peer.id)) {
              _endIncoming(
                body['cancelled'] == true
                    ? LocalSyncPhase.cancelled
                    : LocalSyncPhase.failed,
              );
            }
            result = {};
          case '/v1/cursor':
            if (body['deviceId'] != peer.id) {
              throw const FormatException('Wrong cursor owner.');
            }
            result = {'cursor': await store.receivedCursor(peer.id)};
          case '/v1/plan':
            await _reconcilePeerFiles(request, peer, generation, sections);
            if (_incomingCancelling) throw const _SyncInUse();
            final plan = await store.planFeed(after: body['after'] as int);
            result = {
              'through': plan.through,
              'counts': _encodeProgressCounts(plan.counts),
            };
          case '/v1/pull':
            result = _encodeBatch(
              await store.readFeed(
                after: body['after'] as int,
                limit: body['limit'] as int? ?? 100,
              ),
            );
          case '/v1/push':
            final batch = _decodeBatch(body['batch'] as Map<String, dynamic>);
            if (batch.source.deviceId != peer.id ||
                batch.source.datasetId != identity.datasetId) {
              throw const FormatException('Wrong batch source.');
            }
            _trusted(peer, generation);
            await store.receive(batch);
            await _refresh();
            result = {'cursor': batch.cursor};
          case '/v1/finish':
            final ready = await _reconcilePeerFiles(
              request,
              peer,
              generation,
              sections,
              apply: true,
            );
            if (!_incomingCancelling &&
                (!inSession || _incoming == (id: runId, peerId: peer.id))) {
              _notesNeedFolder = !ready || body['notesReady'] == false;
              if (inSession) await _finishConflictDelivery(peer.id);
              _lastSync = DateTime.now();
              await _refresh();
              if (inSession && _incoming == (id: runId, peerId: peer.id)) {
                _endIncoming(LocalSyncPhase.complete);
              }
            }
            result = {'notesReady': ready};
          default:
            throw const FormatException('Unknown request.');
        }
        if (!cancelling) _trusted(peer, generation);
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(result));
      await request.response.close();
    } catch (error) {
      try {
        if (request.response.statusCode != 409) {
          request.response.statusCode = switch (error) {
            _PeerNotAuthorized() => 403,
            _SyncInUse() => 423,
            _ => 400,
          };
        }
        request.response.write('{"error":"request_rejected"}');
        await request.response.close();
      } catch (_) {}
    } finally {
      if (operation != null) {
        operation.complete();
        _incomingOperations.remove(operation.future);
      }
    }
  }

  Future<bool> _reconcilePeerFiles(
    HttpRequest request,
    _Peer peer,
    int generation,
    Set<SyncSection>? sections, {
    bool apply = false,
  }) async {
    bool ready;
    try {
      ready = await _reconcileFiles(
        sections ?? SyncSection.revisions,
        apply: apply,
      );
    } catch (_) {
      request.response.statusCode = 409;
      rethrow;
    }
    _trusted(peer, generation);
    return ready;
  }

  @override
  Future<void> stop() =>
      _stopping ??= _stop().whenComplete(() => _stopping = null);
  Future<void> _stop() async {
    if (!_active && _starting == null) return;
    _active = false;
    _generation++;
    _busy = false;
    _networkTimer?.cancel();
    _networkTimer = null;
    _checkingNetwork = false;
    _discoveryVisible = false;
    _resolvingPeer = false;
    _conflictDelivery?.cancel();
    _conflictDelivery = null;
    _closeDiscovery();
    if (_pairDecision case final decision? when !decision.isCompleted) {
      decision.complete(false);
    }
    for (final client in _clients.toList()) {
      client.close(force: true);
    }
    final failures = <String, Object>{};
    Future<void> close(String name, Future<void> Function() action) async {
      try {
        await action();
      } catch (error) {
        failures[name] = error;
      }
    }

    await close('listener', _closeListener);
    await close('startup', () async {
      await _starting;
      await _networkStartup;
    });
    await close('operations', () => Future.wait(_inflight.toList()));
    _material = null;
    _loading = null;
    _peers = {};
    _conflictSession = (separate: false, owner: null, deliveryPeerId: null);
    _conflictRetry = 2;
    _error = null;
    _emit();
    await close('states', _states.close);
    if (failures.isNotEmpty) throw PluginLifecycleException(failures);
  }
}

Map<String, int> _encodeProgressCounts(Map<SyncSection, int> counts) => {
  for (final entry in counts.entries) entry.key.name: entry.value,
};

SyncTransferProgress _decodeProgress(Map<String, dynamic> body) {
  Map<SyncSection, int> counts(Object? value) => {
    for (final entry in (value as Map<String, dynamic>).entries)
      SyncSection.values.byName(entry.key): entry.value as int,
  };
  final planned = counts(body['planned']);
  final transferred = counts(body['transferred']);
  if (planned.values.any((n) => n < 0 || n > 0x7fffffff) ||
      transferred.entries.any(
        (entry) => entry.value < 0 || entry.value > (planned[entry.key] ?? 0),
      )) {
    throw const FormatException('Invalid sync progress.');
  }
  final active = (body['active'] as List<dynamic>).cast<String>().map(
    SyncSection.values.byName,
  );
  return SyncTransferProgress(planned, transferred, active);
}

Map<String, Object?> _encodeBatch(SyncBatch b) => {
  'datasetId': b.source.datasetId,
  'deviceId': b.source.deviceId,
  'after': b.after,
  'entries': [
    for (final e in b.entries)
      {'sequence': e.sequence, 'revision': jsonDecode(e.revision.encode())},
  ],
};
SyncBatch _decodeBatch(Map<String, dynamic> m) {
  final entries = m['entries'] as List;
  if (entries.length > 100) throw const FormatException('Batch too large.');
  return SyncBatch(
    SyncIdentity(_id(m['datasetId']), _id(m['deviceId'])),
    m['after'] as int,
    entries.map((raw) {
      final e = raw as Map<String, dynamic>;
      return SyncEntry(
        e['sequence'] as int,
        SyncRevision.decode(jsonEncode(e['revision'])),
      );
    }),
  );
}

class _GuardedStore implements SyncStore {
  _GuardedStore(this.inner, this.check);
  final SyncStore inner;
  final void Function() check;
  @override
  Future<SyncIdentity> identity() {
    check();
    return inner.identity();
  }

  @override
  Future<SyncFeedPlan> planFeed({required int after}) {
    check();
    return inner.planFeed(after: after);
  }

  @override
  Future<SyncBatch> readFeed({int after = 0, int limit = 100}) {
    check();
    return inner.readFeed(after: after, limit: limit);
  }

  @override
  Future<int> receivedCursor(String deviceId) {
    check();
    return inner.receivedCursor(deviceId);
  }

  @override
  Future<void> receive(SyncBatch batch) {
    check();
    return inner.receive(batch);
  }
}

class _RemoteStore implements SyncStore {
  _RemoteStore(
    this.service,
    this.peer,
    this.generation,
    this.local, {
    this.runId,
    this.outgoing,
  });
  final LanSyncService service;
  final _Peer peer;
  final int generation;
  final SyncIdentity local;
  final String? runId;
  final _OutgoingSync? outgoing;
  bool _mirrorsProgress = false;
  Set<SyncSection>? sections;
  bool initiatorResolves = false;
  Future<Map<String, dynamic>> _call(
    String path,
    Map<String, Object?> body, {
    Duration? timeout,
    bool aborting = false,
  }) {
    service._trusted(peer, generation);
    if (!aborting) outgoing?.check();
    return service._post(
      _endpoint(peer.endpoint),
      peer.pin,
      path,
      {
        'protocol': 1,
        'datasetId': local.datasetId,
        if (runId != null) 'runId': runId,
        ...body,
      },
      generation,
      token: peer.token,
      deviceId: local.deviceId,
      timeout: timeout,
      outgoing: aborting ? null : outgoing,
    );
  }

  Future<String?> hello({bool preserveConflictOwner = false}) async {
    final result = await _call('/v1/hello', {
      'schema': SyncRevision.supportedSchema,
      if (runId != null) ...{
        'initiatorResolves': service._offerInitiator,
        'preserveConflictOwner': preserveConflictOwner,
        if (service._advertised != null) 'receiveEndpoint': service._advertised,
        if (service.data.store is SectionedSyncStore)
          'sections': service._offeredSections
              .map((section) => section.name)
              .toList(),
      },
    });
    if (result['deviceId'] != peer.id ||
        result['datasetId'] != local.datasetId ||
        result['schema'] != SyncRevision.supportedSchema) {
      throw const LocalSyncException.forReason(LocalSyncFailure.matchVersions);
    }
    _mirrorsProgress = result['progress'] == true;
    if (runId != null) {
      final selected = result['sections'];
      if (selected != null) {
        sections = _decodeSections(selected);
        if (!service._offeredSections.containsAll(sections!)) {
          throw const FormatException('Peer selected unavailable categories.');
        }
      } else if (service._restrictsRevisions) {
        throw const LocalSyncException.forReason(
          LocalSyncFailure.matchVersions,
        );
      }
    }
    initiatorResolves =
        service._offerInitiator && result['initiatorResolves'] == true;
    final name = result['name'];
    return name is String && name.trim().isNotEmpty && name.length <= 80
        ? name
        : null;
  }

  Future<void> progress(SyncTransferProgress progress) async {
    if (!_mirrorsProgress) return;
    await _call('/v1/progress', {
      'planned': _encodeProgressCounts(progress.planned),
      'transferred': _encodeProgressCounts(progress.transferred),
      'active': progress.active.map((section) => section.name).toList(),
    });
  }

  Future<void> applying() async {
    if (_mirrorsProgress) await _call('/v1/progress', {'applying': true});
  }

  Future<void> abort({bool cancelled = false}) async {
    if (!_mirrorsProgress && runId == null) return;
    try {
      await _call(
        '/v1/abort',
        {'cancelled': cancelled},
        timeout: const Duration(seconds: 2),
        aborting: true,
      );
    } catch (_) {
      // The receiver also clears an interrupted session after a timeout.
    }
  }

  Future<bool> finish(bool localNotesReady) async =>
      (await _call('/v1/finish', {'notesReady': localNotesReady}))['notesReady']
          as bool;

  @override
  Future<SyncFeedPlan> planFeed({required int after}) async {
    final result = await _call('/v1/plan', {'after': after});
    final counts = result['counts'] as Map<String, dynamic>;
    return SyncFeedPlan(result['through'] as int, {
      for (final entry in counts.entries)
        SyncSection.values.byName(entry.key): entry.value as int,
    });
  }

  @override
  Future<SyncIdentity> identity() async =>
      SyncIdentity(local.datasetId, peer.id);
  @override
  Future<SyncBatch> readFeed({int after = 0, int limit = 100}) async {
    final batch = _decodeBatch(
      await _call('/v1/pull', {'after': after, 'limit': limit}),
    );
    if (batch.source.deviceId != peer.id ||
        batch.source.datasetId != local.datasetId ||
        batch.after != after) {
      throw const FormatException('Wrong feed identity.');
    }
    return batch;
  }

  @override
  Future<int> receivedCursor(String deviceId) async =>
      (await _call('/v1/cursor', {'deviceId': deviceId}))['cursor'] as int;
  @override
  Future<void> receive(SyncBatch batch) async {
    final result = await _call('/v1/push', {'batch': _encodeBatch(batch)});
    if (result['cursor'] != batch.cursor) {
      throw const FormatException('Wrong acknowledgement.');
    }
  }
}
