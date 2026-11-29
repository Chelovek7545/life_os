import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:life_os/core/database/database.dart';
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';

class DriftConflictSessions implements ConflictSessionStore {
  DriftConflictSessions(this.sync);

  final DriftSyncStore sync;

  @override
  Future<ConflictSession> read() async {
    final row = await sync.db
        .select(sync.db.syncConflictSettings)
        .getSingleOrNull();
    final config = row?.config;
    final decoded = config == null ? null : jsonDecode(config);
    if (decoded case {
      'separate': final bool separate,
      'peer': final String? peer,
      'owner': final String? owner,
      'delivery': final String? delivery,
    }) {
      return (
        separate: separate,
        owner: peer == null || owner == null
            ? null
            : (peerId: peer, deviceId: owner),
        deliveryPeerId: delivery,
      );
    }
    // The old coordinator setting does not grant ownership in the new mode.
    return (
      separate:
          decoded is Map &&
          decoded.containsKey('coordinatorId') &&
          decoded['coordinatorId'] == null,
      owner: null,
      deliveryPeerId: null,
    );
  }

  @override
  Future<void> write(ConflictSession value) async {
    await sync.db
        .into(sync.db.syncConflictSettings)
        .insertOnConflictUpdate(
          SyncConflictSettingsCompanion(
            singleton: const Value(1),
            config: Value(
              jsonEncode({
                'separate': value.separate,
                'peer': value.owner?.peerId,
                'owner': value.owner?.deviceId,
                'delivery': value.deliveryPeerId,
              }),
            ),
          ),
        );
  }

  @override
  Future<void> resolveAndQueueDelivery(
    SyncRevision chosen,
    Set<String> basis,
    ConflictSession session, {
    String? mergedPayload,
  }) => sync.db.transaction(() async {
    await sync.resolve(chosen, basis, mergedPayload: mergedPayload);
    await write(session);
  });
}
