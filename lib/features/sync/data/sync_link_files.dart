import 'dart:convert';
import 'dart:io';

import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';

class SyncLinkFiles {
  const SyncLinkFiles(this.store, this.storage);
  final DriftSyncStore store;
  final GraphStorageRepository storage;

  Future<bool> reconcile() async {
    try {
      return await storage.withLinksSyncFolder((folder) async {
        final snapshot = await folder.read();
        final files = <String, SyncLinkFile>{};
        for (final entry in snapshot.files.entries) {
          if (!SyncLinkFile.isPortable(entry.key)) {
            throw LocalSyncException(
              'Непереносимое имя файла ссылки: ${entry.key}',
            );
          }
          final link = SyncLinkFile(entry.key, entry.value);
          if (utf8.encode(link.encode()).length >
              SyncRevision.maxPayloadBytes) {
            throw LocalSyncException(
              'Файл ссылки «${entry.key}» превышает лимит 1 МиБ.',
            );
          }
          if (files.containsKey(link.id)) {
            throw const LocalSyncException(
              'Имена файлов ссылок отличаются только регистром.',
            );
          }
          files[link.id] = link;
        }
        final plans = await store.stageExternalNotes('linkNote', [
          (
            scope: folder.scope,
            idPrefix: null,
            payloads: files.map((id, file) => MapEntry(id, file.encode())),
            captureDeletes: snapshot.exists,
          ),
        ]);
        for (final plan in plans) {
          final current = files[plan.target.entityId];
          final payload = plan.target.payload;
          final desired = payload == null ? null : SyncLinkFile.decode(payload);
          await folder.write(
            (current ?? desired!).path,
            desired?.text,
            expected: current?.text,
          );
          await store.checkpointNote(folder.scope, plan.target);
        }
      });
    } on FileSystemException {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.notesFolderChanged,
      );
    }
  }
}
