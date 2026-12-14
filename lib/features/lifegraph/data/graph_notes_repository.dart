import 'dart:async';
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:notes_api/notes_api.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/canvas_document.dart';
import 'canvas_graph_data.dart';

class GraphNotesRepository
    implements CanvasNotesStore, NotesCatalog, CanvasNotesCatalog {
  static String _encode(Map<String, dynamic> value) => jsonEncode(value);
  GraphNotesRepository({CanvasGraphData? data, this.storageChanges})
    : data = data ?? CanvasGraphData();
  final CanvasGraphData data;
  final Stream<void>? storageChanges;
  StreamSubscription<void>? _dataSubscription;
  StreamSubscription<void>? _storageSubscription;
  final _renamedPaths = <String, String>{};
  Future<void> _writes = Future.value();
  bool _accepting = true;
  Future<void>? _disposal;
  Future<void> _enqueue(Future<void> Function() action) {
    if (!_accepting) return Future.error(StateError('Каталог заметок закрыт.'));
    final result = _writes.then((_) => action());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  CanvasNote _resolveSource(CanvasNote note) {
    final source = note.document.source;
    String? path = source == null
        ? null
        : _renamedPaths[p.normalize(source.path)];
    if (path == null && source != null) {
      final parents =
          _renamedPaths.entries
              .where((entry) => p.isWithin(entry.key, source.path))
              .toList()
            ..sort((a, b) => b.key.length.compareTo(a.key.length));
      if (parents.isNotEmpty) {
        path = p.join(
          parents.first.value,
          p.relative(source.path, from: parents.first.key),
        );
      }
    }
    if (source == null ||
        path == null ||
        !const {
          'obsidian',
          'attachment',
          'attachment-link',
          'canvas',
        }.contains(source.sourceId)) {
      return note;
    }
    return CanvasNote(
      document: NoteDocument(
        id: note.id,
        text: note.text,
        source: NoteReference(sourceId: source.sourceId, path: path),
      ),
      x: note.x,
      y: note.y,
      width: note.width,
      height: note.height,
      index: note.index,
    );
  }

  // The file owner has already remapped Canvas references. This callback runs
  // inside its rename transaction, so it must not read or write that same vault.
  Future<void> renameSource(String previous, String next) async {
    final redirects = <String, String>{
      for (final entry in _renamedPaths.entries)
        entry.key: p.equals(entry.value, previous)
            ? next
            : p.isWithin(previous, entry.value)
            ? p.join(next, p.relative(entry.value, from: previous))
            : entry.value,
      p.normalize(previous): next,
    }..removeWhere((key, value) => p.equals(key, value));
    _renamedPaths
      ..clear()
      ..addAll(redirects);
    for (final entry in Map.of(_cache).entries) {
      _cache[entry.key] = List.unmodifiable(entry.value.map(_resolveSource));
    }
    if (_accepting) _changes.add(notes);
  }

  final Map<String, List<CanvasNote>> _cache = {};
  final _changes = StreamController<List<NoteDocument>>.broadcast();
  Future<void>? _initialization;

  Future<void> init() => _initialization ??= _initialize();
  Future<void> _initialize() async {
    await _refresh();
    void changed(void _) {
      if (!_accepting) return;
      unawaited(
        refresh().catchError((Object error, StackTrace stack) {
          if (_accepting) _changes.addError(error, stack);
        }),
      );
    }

    _dataSubscription = data.changes.listen(changed);
    _storageSubscription = storageChanges?.listen(changed);
  }

  Future<void> refresh() => _enqueue(() async {
    await init();
    await _refresh();
  });

  Future<void> _refresh() async {
    final loaded = <String, List<CanvasNote>>{};
    for (final id in await data.ids()) {
      try {
        final record = await data.read(id);
        if (record != null) {
          loaded[id] = List.unmodifiable(
            record.document.notes(record.session?.resolveNote ?? _noFiles),
          );
        }
      } on FormatException {
        // A corrupt board stays untouched and can still be recovered as a file.
      }
    }
    _cache
      ..clear()
      ..addAll(loaded);
    _changes.add(notes);
  }

  static String _noFiles(String path) =>
      throw ArgumentError('Для канваса не выбрана папка: $path');

  @override
  List<NoteDocument> get notes => List.unmodifiable(
    _cache.values.expand((items) => items).map((item) => item.document),
  );

  @override
  Stream<List<NoteDocument>> watchNotes() => Stream.multi((listener) {
    listener.add(notes);
    final subscription = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
  }, isBroadcast: true);

  @override
  Future<List<CanvasNote>?> loadNotes(String sphereId) async {
    await init();
    final record = await data.read(sphereId);
    return record == null
        ? null
        : List.unmodifiable(
            record.document.notes(record.session?.resolveNote ?? _noFiles),
          );
  }

  @override
  Future<void> refreshCanvasNotes(String scopeId) => _enqueue(() async {
    await init();
    final values = await loadNotes(scopeId);
    if (values == null) {
      _cache.remove(scopeId);
    } else {
      _cache[scopeId] = values;
    }
    _changes.add(notes);
  });

  @override
  Future<void> saveNotes(String sphereId, List<CanvasNote> values) =>
      _enqueue(() => _saveNotes(sphereId, values));

  Future<void> _saveNotes(String sphereId, List<CanvasNote> values) async {
    await init();
    values = values.map(_resolveSource).toList();
    await data.update(sphereId, (document, session) {
      final board = CanvasBoardDocument(_encode(document));
      final existing = <String, Map<String, dynamic>>{};
      final oldNotes = board.notes(session?.resolveNote ?? _noFiles);
      var index = 0;
      for (final node in board.nodes) {
        if (board.entityId(node) == null && node['type'] != 'group') {
          existing[oldNotes[index++].id] = node;
        }
      }
      final generated =
          createCanvasDocument(
                entities: [],
                notes: values,
                filePath: session?.notePath ?? _noFiles,
                metadata: {},
              )['nodes']
              as List;
      document['nodes'] = [
        for (final node in board.nodes)
          if (board.entityId(node) != null || node['type'] == 'group') node,
        for (var i = 0; i < generated.length; i++)
          {
            ...?existing[values[i].id],
            ...generated[i] as Map,
            if (existing[values[i].id] case final old?) 'id': old['id'],
            'pulse': {
              if (existing[values[i].id]?['pulse'] case final Map old) ...old,
              if ((generated[i] as Map)['pulse'] case final Map next) ...next,
            },
          },
      ];
      final ids = (document['nodes'] as List).map((node) => node['id']).toSet();
      document['edges'] = [
        for (final edge in board.edges)
          if (ids.contains(edge['fromNode']) && ids.contains(edge['toNode']))
            edge,
      ];
    });
    _cache[sphereId] = List.unmodifiable(values);
    _changes.add(notes);
  }

  @override
  Future<void> deleteNotes(String sphereId) => _enqueue(() async {
    await init();
    if (await data.read(sphereId) != null) await _saveNotes(sphereId, const []);
    _cache.remove(sphereId);
    _changes.add(notes);
  });

  Future<void> dispose() => _disposal ??= _dispose();
  Future<void> _dispose() async {
    _accepting = false;
    await _dataSubscription?.cancel();
    await _storageSubscription?.cancel();
    await _writes;
    await _changes.close();
  }
}
