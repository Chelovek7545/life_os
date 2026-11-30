import 'package:flutter/widgets.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:sync_plugin/sync_logic.dart';

String labelSyncFailure(BuildContext context, LocalSyncException error) {
  final l10n = context.l10n;
  final endpoint = error.endpoint;
  return switch (error.reason) {
    LocalSyncFailure.missingLocalIp => l10n.syncFailureMissingLocalIp,
    LocalSyncFailure.invalidLocalIp => l10n.syncFailureInvalidLocalIp,
    LocalSyncFailure.missingPeerIp => l10n.syncFailureMissingPeerIp,
    LocalSyncFailure.invalidEndpoint => l10n.syncFailureInvalidEndpoint,
    LocalSyncFailure.stopped => l10n.syncFailureStopped,
    LocalSyncFailure.cancelled => l10n.syncCancelled,
    LocalSyncFailure.busy => l10n.syncFailureBusy,
    LocalSyncFailure.exchangeFailed => l10n.syncFailureExchangeFailed,
    LocalSyncFailure.secretStorageUnavailable =>
      l10n.syncFailureSecretStorageUnavailable,
    LocalSyncFailure.restoreReceiveFailed =>
      l10n.syncFailureRestoreReceiveFailed,
    LocalSyncFailure.deviceKeyMismatch => l10n.syncFailureDeviceKeyMismatch,
    LocalSyncFailure.acceptFailed => l10n.syncFailureAcceptFailed,
    LocalSyncFailure.invitationClosed => l10n.syncFailureInvitationClosed,
    LocalSyncFailure.createSpaceFirst => l10n.syncFailureCreateSpaceFirst,
    LocalSyncFailure.decidePendingPairing =>
      l10n.syncFailureDecidePendingPairing,
    LocalSyncFailure.alreadyPaired => l10n.syncFailureAlreadyPaired,
    LocalSyncFailure.nearbyDeviceGone => l10n.syncFailureNearbyDeviceGone,
    LocalSyncFailure.invalidInvitation => l10n.syncFailureInvalidInvitation,
    LocalSyncFailure.updateBothDevices => l10n.syncFailureUpdateBothDevices,
    LocalSyncFailure.belongsToAnotherSpace =>
      l10n.syncFailureBelongsToAnotherSpace,
    LocalSyncFailure.requiresEmptyDatabase =>
      l10n.syncFailureRequiresEmptyDatabase,
    LocalSyncFailure.cannotPairWithSelf => l10n.syncFailureCannotPairWithSelf,
    LocalSyncFailure.confirmationExpired => l10n.syncFailureConfirmationExpired,
    LocalSyncFailure.pairingCancelled => l10n.syncFailurePairingCancelled,
    LocalSyncFailure.requestClosed => l10n.syncFailureRequestClosed,
    LocalSyncFailure.pairingDidNotComplete =>
      l10n.syncFailurePairingDidNotComplete,
    LocalSyncFailure.pairingDeclined => l10n.syncFailurePairingDeclined,
    LocalSyncFailure.accessRevoked => l10n.syncFailureAccessRevoked,
    LocalSyncFailure.deviceNotPaired => l10n.syncFailureDeviceNotPaired,
    LocalSyncFailure.finishSpaceSetup => l10n.syncFailureFinishSpaceSetup,
    LocalSyncFailure.accessNotConfirmed => l10n.syncFailureAccessNotConfirmed,
    LocalSyncFailure.conflictOwnerOnly => l10n.syncFailureConflictOwnerOnly,
    LocalSyncFailure.certificateChanged => l10n.syncFailureCertificateChanged,
    LocalSyncFailure.peerBusy => l10n.syncFailurePeerBusy,
    LocalSyncFailure.peerStorageFailed => l10n.syncFailurePeerStorageFailed,
    LocalSyncFailure.requestDenied => l10n.syncFailureRequestDenied,
    LocalSyncFailure.spaceNotSet => l10n.syncFailureSpaceNotSet,
    LocalSyncFailure.invitationUsed => l10n.syncFailureInvitationUsed,
    LocalSyncFailure.notAuthorized => l10n.syncFailureNotAuthorized,
    LocalSyncFailure.differentSpaces => l10n.syncFailureDifferentSpaces,
    LocalSyncFailure.matchVersions => l10n.syncFailureMatchVersions,
    LocalSyncFailure.noUniqueCanvasIds => l10n.syncFailureNoUniqueCanvasIds,
    LocalSyncFailure.missingLinkedCard => l10n.syncFailureMissingLinkedCard,
    LocalSyncFailure.recordIdChanged => l10n.syncFailureRecordIdChanged,
    LocalSyncFailure.qrNotFound => l10n.syncQrNotFound,
    LocalSyncFailure.saveReceiveFailed => l10n.syncFailureSaveReceiveFailed,
    LocalSyncFailure.conflictChanged => l10n.syncFailureConflictChanged,
    LocalSyncFailure.noteTooLarge => l10n.syncFailureNoteTooLarge,
    LocalSyncFailure.notesDifferOnlyByCase =>
      l10n.syncFailureNotesDifferOnlyByCase,
    LocalSyncFailure.notesFolderChanged => l10n.syncFailureNotesFolderChanged,
    LocalSyncFailure.cannotMergeVersions => l10n.syncFailureCannotMergeVersions,
    LocalSyncFailure.boardChanged => l10n.syncFailureBoardChanged,
    LocalSyncFailure.canvasTooLarge => l10n.syncFailureCanvasTooLarge,
    LocalSyncFailure.canvasLinkFailed => l10n.syncFailureCanvasLinkFailed,
    LocalSyncFailure.canvasFileUnavailable =>
      l10n.syncFailureCanvasFileUnavailable,
    LocalSyncFailure.unreachable =>
      endpoint == null
          ? l10n.syncFailureExchangeFailed
          : l10n.syncFailureUnreachable(endpoint),
    LocalSyncFailure.timeout =>
      endpoint == null
          ? l10n.syncFailureExchangeFailed
          : l10n.syncFailureTimeout(endpoint),
    null => error.message,
  };
}

String? labelSyncStateError(BuildContext context, LocalSyncState state) =>
    switch (state.failure) {
      final failure? => labelSyncFailure(context, failure),
      null => state.error,
    };
