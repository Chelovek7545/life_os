import 'dart:convert';
import 'dart:io';

import 'package:life_os/features/lifegraph/data/graph_notes_repository.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:sync_plugin/sync_logic.dart';

import 'drift_sync_store.dart';
import 'sync_canvas_attachments.dart';

class SyncCanvasBoards {
  const SyncCanvasBoards(this.store, this.storage, this.catalog);

  final DriftSyncStore store;
  final GraphStorageRepository storage;
  final GraphNotesRepository catalog;

  Future<void> reconcile(
    Iterable<String> sphereIds, {
    required Future<void> Function(Set<String>) refresh,
    bool afterReceive = false,
  }) async {
    final changed = <String>{};
    try {
      await storage.withSyncStorage(() async {
        if (storage.state.vaultPath.isEmpty) return;
        final paths = _CanvasFilePaths(storage);
        final boards = <String, _BoardFile>{};
        for (final sphereId in sphereIds) {
          final session = await storage.openCanvasBoard(sphereId);
          final raw = await session.read();
          final deleted = raw == null && await session.isDeleted();
          if (!afterReceive && raw == null && !deleted) continue;
          final file = _BoardFile(
            sphereId,
            session,
            raw,
            paths,
            deleted: deleted,
          );
          boards[file.scope] = file;
        }
        final snapshots = {
          for (final entry in boards.entries)
            entry.key: await entry.value.snapshot(),
        };
        final plans = await store.stageExternalNotes(
          'canvasBoard',
          snapshots.values.toList(),
          adoptUntrackedBoards: {
            if (afterReceive)
              for (final board in boards.values)
                if (board.generatedOnly) board.scope,
          },
        );
        for (final plan in plans) {
          final local = boards[plan.scope]!;
          final payload = plan.target.payload;
          if (payload == null) {
            if (!local.deleted) {
              await local.session.delete(expected: local.raw);
            }
            changed.add(local.sphereId);
            await catalog.refreshCanvasNotes(local.sphereId);
          } else {
            final unchanged =
                snapshots[local.scope]!.payloads[plan.target.entityId] ==
                payload;
            final content = unchanged
                ? local.raw!
                : await local.localize(SyncCanvasBoard.decode(payload));
            if (!unchanged) {
              await local.session.write(
                content,
                expected: local.raw,
                backupPrevious: true,
              );
            }
            changed.add(local.sphereId);
            await catalog.refreshCanvasNotes(local.sphereId);
          }
          await store.checkpointNote(plan.scope, plan.target);
        }
      });
    } on CanvasBoardConflict {
      throw const LocalSyncException.forReason(LocalSyncFailure.boardChanged);
    } finally {
      if (changed.isNotEmpty) await refresh(changed);
    }
  }
}

class _BoardFile {
  _BoardFile(
    this.sphereId,
    this.session,
    this.raw,
    this.paths, {
    required this.deleted,
  }) : _local = raw == null
           ? null
           : (CanvasBoardDocument(raw)..validateScope(sphereId));

  static const _notesPath = 'syncNotesFile';
  static const _localPath = 'syncLocalFile';
  static const _attachment = SyncAttachment.canvasKey;
  static const _placeholderText = 'Локальный файл';

  final String sphereId;
  final CanvasBoardSession session;
  final String? raw;
  final _CanvasFilePaths paths;
  final bool deleted;
  final CanvasBoardDocument? _local;

  String get scope => 'canvas:${p.canonicalize(session.path)}';

  bool get generatedOnly {
    final board = _local;
    return board != null &&
        (board.data['pulse'] as Map?)?['canvasId'] == null &&
        board.data.keys.every(const {'nodes', 'edges', 'pulse'}.contains) &&
        board.nodes.every((node) => board.entityId(node) != null) &&
        board.edges.every(
          (edge) =>
              (edge['id'] as String).startsWith('pulse-hierarchy:') ||
              (edge['id'] as String).startsWith('pulse-sequence:'),
        );
  }

  Future<ExternalNoteSnapshot> snapshot() async {
    final board = _local;
    final id = canvasEntryId(sphereId, 'board');
    if (board == null) {
      return (
        scope: scope,
        idPrefix: id,
        payloads: const <String, String>{},
        captureDeletes: deleted,
      );
    }
    final wire = SyncCanvasBoard(sphereId, {
      ...board.data,
      'nodes': [for (final node in board.nodes) await _portableNode(node)],
    }).encode();
    if (utf8.encode(wire).length > SyncRevision.maxPayloadBytes) {
      throw const LocalSyncException.forReason(LocalSyncFailure.canvasTooLarge);
    }
    return (
      scope: scope,
      idPrefix: id,
      payloads: {id: wire},
      captureDeletes: false,
    );
  }

  Future<Map<String, dynamic>> _portableNode(Map<String, dynamic> node) async {
    final metadata = node['pulse'];
    final details = metadata is Map
        ? Map<String, dynamic>.from(metadata)
        : <String, dynamic>{};
    final external = details.remove('externalPath');
    final isFile = node['type'] == 'file';
    final file = isFile && node['file'] is String
        ? node['file'] as String
        : null;
    final alreadyLocal =
        details[_localPath] == true && node['text'] == _placeholderText;
    details.remove('cachedText');
    details.remove(_notesPath);
    if (details['sourceId'] == 'canvas' &&
        file != null &&
        _relativeFile(file)) {
      final id = p.posix.basenameWithoutExtension(file);
      if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
        throw const FormatException('Invalid linked canvas ID.');
      }
      return {
        ...node,
        'file': '$id.canvas',
        'pulse': {...details, 'canvasLink': id},
      };
    }
    if (!isFile && external is! String && !alreadyLocal) {
      return details.containsKey(_localPath)
          ? {...node, 'pulse': details..remove(_localPath)}
          : node;
    }

    String? source;
    if (external is String) {
      source = external;
    } else if (file != null && _relativeFile(file)) {
      source = session.resolveNote(file);
    }
    final actualAttachment = source == null
        ? null
        : await paths.describeAttachment(
            source,
            linked: details['sourceId'] == 'attachment-link',
          );
    final storedAttachment = details[_attachment];
    final attachment =
        actualAttachment ??
        (storedAttachment is Map<String, dynamic>
            ? SyncAttachment.fromJson(storedAttachment)
            : null);
    if (attachment != null) {
      return {
        ...node,
        'type': 'file',
        'file': attachment.name,
        'pulse': details
          ..remove(_localPath)
          ..['sourceId'] = 'attachment'
          ..[_attachment] = attachment.toJson(),
      }..remove('text');
    }
    final relative = source == null ? null : paths.relativeNote(source);
    if (relative != null) {
      return {
        ...node,
        'type': 'file',
        'file': relative.toLowerCase(),
        'pulse': details
          ..remove(_localPath)
          ..[_notesPath] = true,
      }..remove('text');
    }
    if (external is! String && file != null && _relativeFile(file)) {
      return {...node, 'pulse': details..remove(_localPath)};
    }
    return _placeholder(node, details);
  }

  Map<String, dynamic> _placeholder(
    Map<String, dynamic> node,
    Map<String, dynamic> details,
  ) =>
      {
          ...node,
          'type': 'text',
          'text': _placeholderText,
          'pulse': details
            ..remove(_notesPath)
            ..[_localPath] = true,
        }
        ..remove('file')
        ..remove('subpath');

  Future<String> localize(SyncCanvasBoard incoming) async {
    if (incoming.sphereId != sphereId) {
      throw const FormatException('Неверный ID канваса.');
    }
    final board = CanvasBoardDocument(jsonEncode(incoming.document))
      ..validateScope(sphereId);
    final existing = {
      for (final node in _local?.nodes ?? const <Map<String, dynamic>>[])
        node['id'] as String: node,
    };
    final content = const JsonEncoder.withIndent('  ').convert({
      ...board.data,
      'nodes': [
        for (final node in board.nodes)
          await _localNode(node, existing[node['id']]),
      ],
    });
    CanvasBoardDocument(content).validateScope(sphereId);
    return content;
  }

  Future<Map<String, dynamic>> _localNode(
    Map<String, dynamic> node,
    Map<String, dynamic>? existing,
  ) async {
    final metadata = node['pulse'];
    final details = metadata is Map
        ? Map<String, dynamic>.from(metadata)
        : <String, dynamic>{};
    final notePath = details.remove(_notesPath) == true;
    final localFile = details[_localPath] == true;
    details.remove('externalPath');
    final normalized = {...node, if (metadata is Map) 'pulse': details};
    if (details['canvasLink'] case final String id) {
      if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
        throw const FormatException('Invalid linked canvas ID.');
      }
      final target = await paths.storage.openCatalogCanvas(id);
      return {
        ...normalized,
        'type': 'file',
        'file': session.notePath(target.path),
      };
    }
    if (localFile) {
      final original = existing?['pulse'];
      final originalExternal = original is Map
          ? original['externalPath']
          : null;
      if (originalExternal is String) {
        return {
          ...normalized,
          'type': 'text',
          'text': existing?['text'] ?? '',
          'pulse': {...details, 'externalPath': originalExternal},
        }..remove('file');
      }
      return _placeholder(normalized, details);
    }
    if (node['type'] != 'file') return normalized;
    final file = node['file'];
    if (file is! String || !_relativeFile(file)) {
      return _placeholder(normalized, details);
    }
    if (details[_attachment] case final Map<String, dynamic> metadata) {
      final attachment = SyncAttachment.fromJson(metadata);
      final path = await paths.attachments.localPath(attachment);
      if (!await paths.isSafe(path)) {
        throw const LocalSyncException.forReason(
          LocalSyncFailure.canvasFileUnavailable,
        );
      }
      return {...normalized, 'file': session.notePath(path)};
    }
    if (notePath) {
      final absolute = await paths.resolveNote(file);
      if (absolute == null) {
        throw const LocalSyncException.forReason(
          LocalSyncFailure.canvasLinkFailed,
        );
      }
      return {...normalized, 'file': session.notePath(absolute)};
    }
    if (!await paths.isSafe(session.resolveNote(file))) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.canvasFileUnavailable,
      );
    }
    return normalized;
  }

  bool _relativeFile(String value) =>
      value.isNotEmpty &&
      !p.posix.isAbsolute(value) &&
      !p.windows.isAbsolute(value) &&
      p.posix.normalize(value) == value &&
      p.posix
          .split(value)
          .every(
            (part) =>
                part != '..' &&
                part != '.' &&
                !RegExp(r'[\\:\x00]').hasMatch(part),
          );
}

class _CanvasFilePaths {
  _CanvasFilePaths(this.storage)
    : directory = storage.graphMarkdownState.vaultPath,
      vault = storage.state.vaultPath,
      attachments = SyncCanvasAttachments(storage) {
    for (final note in storage.graphMarkdownState.notes) {
      if (relativeNote(note.absolutePath) case final path?) {
        _notes[path.toLowerCase()] = note.absolutePath;
      }
    }
  }

  final GraphStorageRepository storage;
  final String directory, vault;
  final SyncCanvasAttachments attachments;
  final _attachmentDescriptions = <(String, bool), Future<SyncAttachment?>>{};
  Future<SyncAttachment?> describeAttachment(
    String path, {
    required bool linked,
  }) => _attachmentDescriptions.putIfAbsent((
    path,
    linked,
  ), () => attachments.describePath(path, linked: linked));
  final _notes = <String, String>{};

  String? relativeNote(String path) {
    if (directory.isEmpty ||
        !p.isAbsolute(path) ||
        !p.isWithin(directory, p.normalize(path))) {
      return null;
    }
    final relative = p.posix.joinAll(
      p.split(p.relative(path, from: directory)),
    );
    return MarkdownSyncNote.isPortable(relative) ? relative : null;
  }

  Future<String?> resolveNote(String relative) async {
    if (directory.isEmpty || !MarkdownSyncNote.isPortable(relative)) {
      return null;
    }
    final target =
        _notes[relative.toLowerCase()] ??
        p.joinAll([directory, ...p.posix.split(relative)]);
    return await isSafe(target) ? target : null;
  }

  Future<bool> isSafe(String target) async {
    if (!p.isWithin(vault, target)) return false;
    final segments = p.split(p.relative(target, from: vault));
    var path = vault;
    for (final (index, segment) in segments.indexed) {
      path = p.join(path, segment);
      final type = await storage.files.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) return true;
      final expected = index == segments.length - 1
          ? FileSystemEntityType.file
          : FileSystemEntityType.directory;
      if (type != expected) return false;
    }
    return true;
  }
}
