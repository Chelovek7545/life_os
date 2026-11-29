import 'sync_models.dart';

typedef ConflictOwner = ({String peerId, String deviceId});
typedef ConflictSession = ({
  bool separate,
  ConflictOwner? owner,
  String? deliveryPeerId,
});

abstract interface class ConflictSessionStore {
  Future<ConflictSession> read();
  Future<void> write(ConflictSession value);
  Future<void> resolveAndQueueDelivery(
    SyncRevision chosen,
    Set<String> basis,
    ConflictSession session, {
    String? mergedPayload,
  });
}

abstract interface class ConflictModeControl {
  Future<void> setSeparateConflicts(bool enabled);
}
