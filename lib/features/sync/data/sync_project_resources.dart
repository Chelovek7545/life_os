import 'dart:io';

import 'package:drift/drift.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:life_os/features/resources/data/resource_links_store.dart';
import 'package:life_os/features/resources/data/project_resource_pins_store.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';
import 'sync_canvas_attachments.dart';

class SyncProjectResources {
  SyncProjectResources(
    this.store,
    this.storage,
    this.links, {
    this.remapReferences,
  });
  final DriftSyncStore store;
  final GraphStorageRepository storage;
  final ResourceLinksStore links;
  final Future<void> Function(String previous, String next)? remapReferences;
  late final _pins = ProjectResourcePinsStore(storage);

  SyncResourcePin? _portablePin(String projectId, String key) {
    final colon = key.indexOf(':');
    if (colon < 1) return null;
    final kind = key.substring(0, colon);
    // Per-project pins are separate from the favorite flag inside synced .link files.
    // The existing resourcePin codec does not carry link resource IDs.
    if (kind == 'link') return null;
    var id = key.substring(colon + 1);
    if (kind == 'note') {
      final path = links.resolvePath(id);
      final notesRoot = storage.graphMarkdownState.vaultPath;
      if (notesRoot.isEmpty || !p.isWithin(notesRoot, path)) return null;
      id = p.posix.joinAll(p.split(p.relative(path, from: notesRoot)));
      if (!MarkdownSyncNote.isPortable(id)) return null;
    }
    return SyncResourcePin(projectId, kind, id);
  }

  String _localPinKey(SyncResourcePin pin) {
    if (pin.kind != 'note') return '${pin.kind}:${pin.resourceId}';
    final notesRoot = storage.graphMarkdownState.vaultPath;
    final candidate = p.joinAll([notesRoot, ...p.posix.split(pin.resourceId)]);
    final listed = storage.graphMarkdownState.notes
        .where(
          (note) =>
              p.posix
                  .joinAll(
                    p.split(p.relative(note.absolutePath, from: notesRoot)),
                  )
                  .toLowerCase() ==
              pin.resourceId.toLowerCase(),
        )
        .firstOrNull;
    return 'note:${links.storedPath(listed?.absolutePath ?? candidate)}';
  }

  Future<bool> _reconcilePins() async {
    final owners = {
      for (final row in await store.db.select(store.db.projects).get()) row.id,
    };
    final local = <String, SyncResourcePin>{};
    for (final entry in (await _pins.all()).entries) {
      if (!owners.contains(entry.key)) continue;
      for (final key in entry.value) {
        final pin = _portablePin(entry.key, key);
        if (pin != null) local[pin.id] = pin;
      }
    }
    final plans = await store.stageExternalNotes('resourcePin', [
      (
        scope:
            'resourcePins:${links.scope}:${storage.graphMarkdownState.vaultPath}',
        idPrefix: null,
        payloads: local.map((id, pin) => MapEntry(id, pin.encode())),
        captureDeletes: true,
      ),
    ]);
    if (plans.isEmpty) return true;
    final known = {...local};
    for (final row in await store.db.select(store.db.syncRevisions).get()) {
      final revision = SyncRevision.decode(row.body);
      if (revision.entityType == 'resourcePin' && revision.payload != null) {
        final pin = SyncResourcePin.decode(revision.payload!);
        known[pin.id] = pin;
      }
    }
    var ready = true;
    final graph = await store.state();
    for (final plan in plans) {
      final pin = known[plan.target.entityId];
      if (pin == null) {
        ready = false;
        continue;
      }
      final deletedOwner =
          graph.winner('project/${pin.projectId}')?.deleted == true;
      if (!owners.contains(pin.projectId) && !deletedOwner) {
        ready = false;
        continue;
      }
      await _pins.set(
        pin.projectId,
        _localPinKey(pin),
        !deletedOwner && plan.target.payload != null,
      );
      await store.checkpointNote(plan.scope, plan.target);
    }
    return ready;
  }

  String _snapshotPath(SyncResourceFile file) => p.join(
    storage.state.vaultPath,
    storage.folders.backups,
    'ResourceFiles',
    file.id,
    file.attachment.digest,
    file.attachment.name,
  );

  Future<void> _saveSnapshot(SyncResourceFile file, Uint8List bytes) async {
    if (!file.attachment.matches(bytes)) {
      throw const FormatException('Resource checksum mismatch.');
    }
    final path = _snapshotPath(file);
    if (!p.isWithin(storage.state.vaultPath, path)) {
      throw const FormatException('Invalid resource backup path.');
    }
    final binary = storage.files as VaultBinaryFiles;
    if (await storage.files.type(path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      await storage.files.createDirectory(p.dirname(path));
      await binary.writeNewBytes(path, bytes);
    } else {
      final saved = await binary.readBytes(
        path,
        limit: SyncAttachment.maxBytes + 1,
      );
      if (!file.attachment.matches(saved)) {
        throw const FormatException('Damaged resource snapshot.');
      }
    }
  }

  Future<Uint8List?> snapshotBytes(SyncResourceFile file) async {
    final path = _snapshotPath(file);
    if (await storage.files.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    final bytes = await (storage.files as VaultBinaryFiles).readBytes(
      path,
      limit: SyncAttachment.maxBytes + 1,
    );
    if (!file.attachment.matches(bytes)) {
      throw const FormatException('Damaged resource snapshot.');
    }
    return bytes;
  }

  Future<List<SyncResourceFile>> knownVersions() async {
    final rows = await store.db.select(store.db.syncRevisions).get();
    final versions = <String, SyncResourceFile>{};
    for (final row in rows) {
      final revision = SyncRevision.decode(row.body);
      if (revision.entityType != 'resourceFile' || revision.payload == null) {
        continue;
      }
      final file = SyncResourceFile.decode(revision.payload!);
      versions['${file.id}/${file.attachment.key}'] = file;
    }
    return versions.values.toList();
  }

  Future<Map<String, String>> _captureFiles() async {
    final payloads = <String, String>{};
    final registeredLinks = {
      for (final a in await storage.listAttachments())
        if (a.linked) a.path,
    };
    for (final file in await links.files()) {
      final path = links.resolvePath(file.localPath);
      final external = !p.isWithin(links.scope, path);
      if (external && !registeredLinks.contains(path)) continue;
      if (await storage.files.type(path, followLinks: false) !=
          FileSystemEntityType.file) {
        continue;
      }
      final bytes = external
          ? await const LocalVaultFiles().readBytes(
              path,
              limit: SyncAttachment.maxBytes + 1,
            )
          : await storage.readAttachment(
              path,
              limit: SyncAttachment.maxBytes + 1,
            );
      if (bytes.length > SyncAttachment.maxBytes) {
        throw LocalSyncException(
          'Ресурс «${p.basename(path)}» превышает лимит в 32 МиБ.',
        );
      }
      final prior = file.version == null
          ? null
          : SyncResourceFile.decode(file.version!);
      final version = SyncResourceFile(
        file.id,
        file.fileType,
        SyncAttachment(
          prior?.attachment.name ?? p.basename(path),
          SyncAttachment.digestOf(bytes),
          bytes.length,
        ),
      );
      await _saveSnapshot(version, bytes);
      payloads[file.id] = version.encode();
      if (file.version != version.encode()) {
        await links.updateVersion(file.id, version.encode());
      }
    }
    return payloads;
  }

  Future<Map<String, String>> _captureLinks() async {
    final files = {
      for (final file in await links.files()) file.localPath: file,
    };
    return {
      for (final row in await links.links())
        if (row.entityType == 'project' && files.containsKey(row.filePath))
          SyncResourceLink(
            files[row.filePath]!.id,
            row.entityType,
            row.entityId,
          ).id: SyncResourceLink(
            files[row.filePath]!.id,
            row.entityType,
            row.entityId,
          ).encode(),
    };
  }

  Future<bool> reconcile({bool afterReceive = false}) async {
    if (storage.attachmentsPath.isEmpty) return (await links.links()).isEmpty;
    final scope = links.scope;
    final filePlans = await store.stageExternalNotes('resourceFile', [
      (
        scope: 'resourceFiles:$scope',
        idPrefix: null,
        payloads: await _captureFiles(),
        captureDeletes: false,
      ),
    ]);
    var ready = true;
    for (final plan in filePlans) {
      if (plan.target.payload == null) continue;
      final incoming = SyncResourceFile.decode(plan.target.payload!);
      if (await _applyFile(incoming)) {
        await store.checkpointNote(plan.scope, plan.target);
      } else {
        ready = false;
      }
    }
    final linkPlans = await store.stageExternalNotes('resourceLink', [
      (
        scope: 'resourceLinks:$scope',
        idPrefix: null,
        payloads: await _captureLinks(),
        captureDeletes: true,
      ),
    ]);
    for (final plan in linkPlans) {
      if (plan.target.payload case final payload?) {
        final incoming = SyncResourceLink.decode(payload);
        final file = await links.file(incoming.fileId);
        final owner =
            await (store.db.select(store.db.projects)
                  ..where((project) => project.id.equals(incoming.entityId)))
                .getSingleOrNull();
        if (owner == null || file == null) {
          final deleted =
              (await store.state())
                  .winner('project/${incoming.entityId}')
                  ?.deleted ==
              true;
          if (deleted) {
            await store.checkpointNote(plan.scope, plan.target);
          } else {
            ready = false;
          }
          continue;
        }
        await links.attach(incoming.entityId, file);
      } else {
        final files = {
          for (final file in await links.files()) file.localPath: file.id,
        };
        for (final row in await links.links()) {
          final id = files[row.filePath];
          if (id != null &&
              SyncResourceLink(id, row.entityType, row.entityId).id ==
                  plan.target.entityId) {
            await links.detach(row.entityId, row.filePath);
          }
        }
      }
      await store.checkpointNote(plan.scope, plan.target);
    }
    final pinsReady = await _reconcilePins();
    return (ready && pinsReady) || !afterReceive;
  }

  Future<bool> _applyFile(SyncResourceFile file) async {
    final legacy = SyncCanvasAttachments(storage);
    var path = await legacy.localPath(file.attachment);
    Uint8List? bytes = await snapshotBytes(file);
    if (bytes == null &&
        await storage.files.type(path, followLinks: false) ==
            FileSystemEntityType.file) {
      final candidate = await storage.readAttachment(
        path,
        limit: SyncAttachment.maxBytes + 1,
      );
      if (file.attachment.matches(candidate)) bytes = candidate;
    }
    if (bytes == null) return false;
    await _saveSnapshot(file, bytes);
    final claimed = (await links.files())
        .where(
          (other) =>
              other.id != file.id && other.localPath == links.storedPath(path),
        )
        .firstOrNull;
    if (claimed != null) {
      path = p.join(
        storage.attachmentsPath,
        'resource-${file.id}${p.extension(file.attachment.name)}',
      );
    }
    if (await storage.files.type(path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      await storage.importAttachment(p.basename(path), bytes, exactName: true);
    } else {
      final present = await storage.readAttachment(
        path,
        limit: SyncAttachment.maxBytes + 1,
      );
      if (!file.attachment.matches(present)) {
        final imported = await storage.importAttachment(
          p.basename(path),
          bytes,
        );
        path = imported.path;
      }
    }
    final current = await links.file(file.id);
    if (current == null) {
      await links.register(path, links.type(file.fileType), id: file.id);
    } else if (current.localPath != links.storedPath(path)) {
      await remapReferences?.call(links.resolvePath(current.localPath), path);
      await links.rebind(file.id, path);
    }
    await (store.db.update(store.db.resourceFiles)..where(
          (row) => row.id.equals(file.id) & row.scope.equals(links.scope),
        ))
        .write(
          ResourceFilesCompanion(
            fileType: Value(file.fileType),
            version: Value(file.encode()),
          ),
        );
    await (store.db.update(store.db.resources)
          ..where((row) => row.filePath.equals(links.storedPath(path))))
        .write(ResourcesCompanion(fileType: Value(file.fileType)));
    return true;
  }
}

class ResourceAttachmentTransfer implements SyncAttachmentStore {
  ResourceAttachmentTransfer(this.resources)
    : legacy = SyncCanvasAttachments(resources.storage);
  final SyncProjectResources resources;
  final SyncCanvasAttachments legacy;
  Map<String, SyncResourceFile> _snapshots = {};

  @override
  Future<List<SyncAttachment>> list() async {
    final entries = {for (final entry in await legacy.list()) entry.key: entry};
    _snapshots = {};
    for (final file in await resources.knownVersions()) {
      if (await resources.snapshotBytes(file) != null) {
        _snapshots[file.attachment.key] = file;
        entries[file.attachment.key] = file.attachment;
      }
    }
    return entries.values.toList();
  }

  @override
  Future<Uint8List> read(SyncAttachment entry) async {
    final snapshot = _snapshots[entry.key];
    if (snapshot != null) {
      final bytes = await resources.snapshotBytes(snapshot);
      if (bytes != null) return bytes;
    }
    return legacy.read(entry);
  }

  @override
  Future<void> save(SyncAttachment entry, Uint8List bytes) =>
      legacy.save(entry, bytes);
}
