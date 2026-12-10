import 'sync_models.dart';

abstract interface class SyncSecretStore {
  Future<String?> read();
  Future<void> write(String value);
}

typedef SyncNetworkPreference = ({String? address, bool listening});

abstract interface class SyncNetworkSettings {
  Future<SyncNetworkPreference> read();
  Future<void> write(SyncNetworkPreference preference);
}

abstract interface class SyncSectionSettings {
  Future<Set<SyncSection>> readSections();
  Future<void> writeSections(Set<SyncSection> sections);
}

abstract interface class SyncSectionControl {
  Future<void> setSyncSections(Set<SyncSection> sections);
}

typedef SyncIssueCounts = ({int conflicts, int pending});

abstract interface class SyncNoteMergeBaseReader {
  Future<SyncRevision?> noteMergeBase(Set<String> revisionIds);
}

abstract interface class LocalSyncData {
  SyncStore get store;
  Future<SyncIdentity?> existingIdentity();
  Future<void> enroll(
    String datasetId,
    String deviceId, {
    required bool requireEmpty,
  });
  Future<bool> canJoin();
  Future<SyncIssueCounts> issueCounts();
  Future<List<SyncRevision>> pendingRevisions();
  Future<Map<String, List<SyncRevision>>> conflicts();
  Future<Map<String, String>> entityNames({bool liveOnly = false});
  Future<List<LocalSyncPending>> pendingRepairs();
  Future<void> repair(
    SyncRevision revision,
    String payload,
    Set<String> expected,
  );
  Future<void> resolve(
    SyncRevision chosen,
    Set<String> expected, {
    String? mergedPayload,
  });
}

class SyncTlsMaterial {
  const SyncTlsMaterial(this.deviceId, this.certificatePem, this.privateKeyPem);
  final String deviceId, certificatePem, privateKeyPem;
}

class LanSyncOptions {
  const LanSyncOptions({
    this.port = 48766,
    this.bindAddress = '0.0.0.0',
    this.timeout = const Duration(seconds: 15),
    this.pairingTimeout = const Duration(minutes: 2),
    this.identityFactory,
    this.addressProvider,
    this.discoveryPort = 48767,
    this.discoveryTargets = const ['255.255.255.255'],
  });
  final int port;
  final String bindAddress;
  final Duration timeout, pairingTimeout;
  final Future<SyncTlsMaterial> Function(String deviceId)? identityFactory;
  final Future<List<String>> Function()? addressProvider;
  final int discoveryPort;
  final List<String> discoveryTargets;
}

enum LocalSyncFailure {
  missingLocalIp(
    'Укажите IP этого устройства. Выберите адрес Wi-Fi или Ethernet.',
  ),
  invalidLocalIp('Выберите локальный IP-адрес этого устройства.'),
  missingPeerIp(
    'Не указан IP второго устройства. Укажите его в Pulse и создайте новое приглашение.',
  ),
  invalidEndpoint('Нужен HTTPS-адрес устройства в локальной сети.'),
  stopped('Синхронизация остановлена.'),
  cancelled('Синхронизация отменена.'),
  busy('Дождитесь завершения текущего обмена.'),
  exchangeFailed(
    'Обмен не завершён. Проверьте адрес, соединение и доверие устройства.',
  ),
  secretStorageUnavailable(
    'Не удалось открыть защищённое хранилище. Сетевой обмен отключён.',
  ),
  restoreReceiveFailed('Не удалось восстановить приём по локальной сети.'),
  deviceKeyMismatch(
    'Ключ устройства не соответствует базе. Требуется повторная настройка.',
  ),
  acceptFailed('Не удалось принять соединение.'),
  invitationClosed('Приглашение закрыто.'),
  createSpaceFirst('Сначала создайте пространство синхронизации.'),
  decidePendingPairing('Сначала подтвердите или отклоните запрос устройства.'),
  alreadyPaired('Это устройство уже подключено.'),
  nearbyDeviceGone(
    'Устройство исчезло с радара. Откройте на нём окно синхронизации или используйте QR.',
  ),
  invalidInvitation('Приглашение истекло или не поддерживается.'),
  updateBothDevices('Обновите Pulse на обоих устройствах для сопряжения.'),
  belongsToAnotherSpace(
    'Устройство уже принадлежит другому пространству. Данные не изменены.',
  ),
  requiresEmptyDatabase(
    'Для подключения нужна пустая база. Существующие данные не изменены.',
  ),
  cannotPairWithSelf('Нельзя подключить устройство к самому себе.'),
  confirmationExpired('Подтверждение истекло. Создайте новое приглашение.'),
  pairingCancelled('Сопряжение отменено.'),
  requestClosed('Запрос уже закрыт.'),
  pairingDidNotComplete(
    'Второе устройство не завершило подключение. Создайте новое приглашение.',
  ),
  pairingDeclined('Подключение отклонено.'),
  accessRevoked('Доступ устройства отозван.'),
  deviceNotPaired('Устройство не подключено.'),
  finishSpaceSetup('Сначала завершите подключение пространства.'),
  accessNotConfirmed(
    'Второе устройство не подтвердило доступ. Выполните сопряжение заново.',
  ),
  conflictOwnerOnly('Этот конфликт решает устройство, начавшее обмен.'),
  certificateChanged('Сертификат устройства изменился.'),
  peerBusy('На втором устройстве уже идёт обмен.'),
  peerStorageFailed(
    'Не удалось прочитать или сохранить заметки или Canvas на втором устройстве.',
  ),
  requestDenied('Устройство отклонило запрос. Проверьте приглашение и доступ.'),
  spaceNotSet('Пространство не настроено.'),
  invitationUsed('Приглашение истекло или уже использовано.'),
  notAuthorized('Устройство не авторизовано.'),
  differentSpaces('Устройства принадлежат разным пространствам.'),
  matchVersions('Установите одинаковую версию Pulse на обоих устройствах.'),
  noUniqueCanvasIds('Canvas содержит карточки или связи без уникальных ID.'),
  missingLinkedCard(
    'На доске есть связь с отсутствующей карточкой. Включите карточку или уберите связь.',
  ),
  recordIdChanged('Выбранные поля меняют идентификатор записи.'),
  qrNotFound('На изображении не найден QR сопряжения Pulse.'),
  saveReceiveFailed('Не удалось сохранить настройки приёма.'),
  conflictChanged('Запись изменилась. Откройте конфликт заново.'),
  noteTooLarge(
    'Одна из Markdown-заметок превышает лимит синхронизации в 1 МБ.',
  ),
  notesDifferOnlyByCase(
    'В папке Notes есть имена, различающиеся только регистром.',
  ),
  notesFolderChanged(
    'Папка Notes недоступна или её содержимое изменилось. Повторите обмен.',
  ),
  cannotMergeVersions(
    'Эти версии нельзя объединить. Обновите список конфликтов.',
  ),
  boardChanged('Canvas изменился во время обмена. Повторите синхронизацию.'),
  canvasTooLarge('Файл Canvas превышает лимит синхронизации в 1 МиБ.'),
  canvasLinkFailed('Не удалось создать ссылку Canvas на файл в папке Notes.'),
  canvasFileUnavailable(
    'Путь к файлу карточки Canvas недоступен на этом устройстве.',
  ),
  unreachable('Не удалось подключиться к устройству.'),
  timeout('Устройство не ответило вовремя.');

  const LocalSyncFailure(this.message);
  final String message;
}

class LocalSyncException implements Exception {
  const LocalSyncException(String this._message, {this.reason, this.endpoint});
  const LocalSyncException.forReason(LocalSyncFailure this.reason)
    : _message = null,
      endpoint = null;

  static const missingLocalIp = LocalSyncException.forReason(
    LocalSyncFailure.missingLocalIp,
  );

  final String? _message;
  final LocalSyncFailure? reason;
  final String? endpoint;
  String get message => _message ?? reason!.message;
  @override
  String toString() => message;
}

class LocalSyncPeer {
  const LocalSyncPeer({
    required this.id,
    required this.name,
    required this.endpoint,
    required this.fingerprint,
  });
  final String id, name, endpoint, fingerprint;
}

class LocalSyncPending {
  LocalSyncPending(this.revision, Iterable<String> basis)
    : basis = Set.unmodifiable(basis);
  final SyncRevision revision;
  final Set<String> basis;
}

typedef LocalSyncPairReview = ({
  LocalSyncPeer peer,
  String code,
  bool canConfirm,
});

enum LocalSyncPhase {
  connecting,
  transferring,
  applying,
  complete,
  failed,
  cancelled,
}

class LocalSyncRun {
  const LocalSyncRun(this.peerId, this.phase, [this.transfer]);
  final String peerId;
  final LocalSyncPhase phase;
  final SyncTransferProgress? transfer;
}

class LocalSyncState {
  LocalSyncState({
    this.listening = false,
    this.busy = false,
    this.canCancel = false,
    this.cancelling = false,
    this.enrolled = false,
    this.endpoint,
    this.localAddress,
    this.deviceId,
    this.deviceName = defaultDeviceName,
    this.invitation,
    this.awaitingApproval,
    this.joining = false,
    this.discovering = false,
    this.pairingCode,
    this.pairReview,
    this.confirmingDevice,
    String? error,
    this.failure,
    this.lastSync,
    this.run,
    this.notesNeedFolder = false,
    Iterable<LocalSyncPeer> peers = const [],
    Iterable<LocalSyncPeer> unverifiedPeers = const [],
    Iterable<LocalSyncPeer> nearby = const [],
    this.conflictCount = 0,
    this.pendingCount = 0,
    this.sections = const {...SyncSection.revisions, SyncSection.attachments},
    this.separateConflicts = false,
    this.conflictOwnerId,
    this.deliveringConflict = false,
  }) : error = failure?.message ?? error,
       peers = List.unmodifiable(peers),
       unverifiedPeers = List.unmodifiable(unverifiedPeers),
       nearby = List.unmodifiable(nearby);
  static const defaultDeviceName = 'Это устройство';

  final bool listening, busy, enrolled;
  final bool canCancel, cancelling;
  final String? endpoint, invitation, error, deviceId;
  final LocalSyncException? failure;
  final String? localAddress;
  final String deviceName;
  final LocalSyncPeer? awaitingApproval;
  final bool joining;
  final bool discovering;
  final String? pairingCode;
  final LocalSyncPairReview? pairReview;
  final String? confirmingDevice;
  final List<LocalSyncPeer> peers;
  final List<LocalSyncPeer> unverifiedPeers;
  final List<LocalSyncPeer> nearby;
  final DateTime? lastSync;
  final LocalSyncRun? run;
  final bool notesNeedFolder;
  final int conflictCount, pendingCount;
  final Set<SyncSection> sections;
  final bool separateConflicts, deliveringConflict;
  final String? conflictOwnerId;
  bool get canResolveConflicts =>
      conflictOwnerId == null || conflictOwnerId == deviceId;
}

abstract interface class LocalSyncControl {
  Future<Map<String, String>> entityNames({bool liveOnly = false});
  Future<List<LocalSyncPending>> pending();
  Future<void> repair(
    SyncRevision revision,
    String payload,
    Set<String> expected,
  );
  int get generation;
  LocalSyncState get state;
  Stream<LocalSyncState> get states;
  Future<List<String>> addresses();
  Future<void> createSpace();
  Future<void> listen(String host);
  Future<void> closeListener();
  Future<void> invite(String host);
  Future<void> join(String invitation, String host);
  Future<void> setDiscoveryVisible(bool visible);
  Future<void> joinNearby(String peerId, String host);
  Future<void> confirmNearby(bool accepted);
  Future<void> approve(String id);
  Future<void> reject(String id);
  Future<void> verifyPair(String id);
  Future<void> synchronize(String id);
  Future<void> cancelSynchronization();
  Future<void> revoke(String id);
  Future<Map<String, List<SyncRevision>>> conflicts();
  Future<void> resolve(
    SyncRevision chosen,
    Set<String> expected, {
    String? mergedPayload,
  });
}
