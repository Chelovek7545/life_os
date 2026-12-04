import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasCatalogStore;
import 'package:notes_api/notes_api.dart';

/// Explicitly volatile storage for dependency-injected application fixtures.
class MemoryCanvasCatalog implements CanvasCatalogStore {
  final _sessions = <String, _Session>{};

  @override
  Future<List<String>> listCanvasIds() async => [
    for (final entry in _sessions.entries)
      if (entry.value.raw != null) entry.key,
  ];

  @override
  Future<CanvasBoardSession> openCatalogCanvas(String id) async =>
      _sessions.putIfAbsent(id, () => _Session(id));
}

class _Session implements CanvasBoardSession {
  _Session(this.id);
  final String id;
  String? raw;
  bool deleted = false;
  final recovery = <String>[];

  @override
  String get path => 'memory/$id.canvas';
  @override
  String notePath(String path) => throw ArgumentError('Нет файловой папки.');
  @override
  String resolveNote(String path) => throw ArgumentError('Нет файловой папки.');
  @override
  Future<String?> read() async => raw;
  @override
  Future<bool> isDeleted() async => deleted;
  @override
  Future<void> write(
    String content, {
    required String? expected,
    bool backupPrevious = false,
  }) async {
    if (raw != expected) throw CanvasBoardConflict(path);
    if (backupPrevious && raw != null) recovery.add(raw!);
    raw = content;
    deleted = false;
  }

  @override
  Future<void> delete({required String? expected}) async {
    if (raw != expected) throw CanvasBoardConflict(path);
    if (raw != null) recovery.add(raw!);
    raw = null;
    deleted = true;
  }
}
