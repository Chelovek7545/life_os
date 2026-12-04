import 'dart:async';
import 'dart:convert';

import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasCatalogStore;
import 'package:notes_api/notes_api.dart';

/// Serializes changes made by the legacy graph adapters to the same board.
/// A missing store is an explicitly volatile store for isolated consumers.
class CanvasGraphData {
  CanvasGraphData({this.store});

  final CanvasCatalogStore? store;
  final _memory = <String, String>{};
  final _changes = StreamController<void>.broadcast();
  Future<void> _tail = Future.value();
  bool _closed = false;

  Stream<void> get changes => _changes.stream;
  Future<void> flush() => _tail;

  Future<List<String>> ids() async {
    await _tail;
    return store == null ? _memory.keys.toList() : store!.listCanvasIds();
  }

  Future<({CanvasBoardDocument document, CanvasBoardSession? session})?> read(
    String id,
  ) async {
    await _tail;
    final session = await store?.openCatalogCanvas(id);
    final raw = session == null ? _memory[id] : await session.read();
    if (raw == null) return null;
    final document = CanvasBoardDocument(raw)..validateScope(id);
    return (document: document, session: session);
  }

  Future<void> update(
    String id,
    void Function(Map<String, dynamic> document, CanvasBoardSession? session)
    change, {
    bool create = true,
  }) {
    if (_closed) return Future.error(StateError('Canvas storage is closed.'));
    // Capture the session before waiting, so a queued old-root edit cannot
    // accidentally apply to a newly selected root.
    final sessionFuture = store?.openCatalogCanvas(id);
    final result = _tail.then((_) async {
      final session = await sessionFuture;
      final raw = session == null ? _memory[id] : await session.read();
      if (raw == null && !create) return;
      if (raw == null && session != null && await session.isDeleted()) {
        throw StateError('Канвас удалён.');
      }
      final document = CanvasBoardDocument(
        raw ??
            jsonEncode({
              'nodes': [],
              'edges': [],
              'pulse': {'version': 1, 'sphereId': id},
            }),
      )..validateScope(id);
      final before = jsonEncode(document.data);
      change(document.data, session);
      final after = jsonEncode(document.data);
      if (raw != null && before == after) return;
      CanvasBoardDocument(after).validateScope(id);
      final content = const JsonEncoder.withIndent('  ').convert(document.data);
      if (session == null) {
        _memory[id] = content;
      } else {
        await session.write(content, expected: raw);
      }
      if (!_closed) _changes.add(null);
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> dispose() async {
    _closed = true;
    await _tail;
    await _changes.close();
  }
}
