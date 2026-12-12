import 'dart:convert';

import '../canvas_board.dart';
import '../canvas_document.dart';
import 'package:notes_api/notes_api.dart';

typedef CanvasEncodingRequest = ({
  String previous,
  Map<String, Object?> metadata,
  List<CanvasEntity>? entities,
  List<CanvasNote> notes,
  Map<String, String?> filePaths,
  List<Map<String, Object?>>? groups,
  bool metadataOnly,
});

class CanvasEncodingResult {
  CanvasEncodingResult(
    this.content,
    this.document,
    this.metadata,
    this.notesChanged,
  );
  final String content;
  final CanvasBoardDocument? document;
  final Map<String, dynamic>? metadata;
  final bool notesChanged;
}

bool sameCanvasValue(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is List && b is List) {
    return a.length == b.length &&
        Iterable<int>.generate(
          a.length,
        ).every((i) => sameCanvasValue(a[i], b[i]));
  }
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every(
          (key) => b.containsKey(key) && sameCanvasValue(a[key], b[key]),
        );
  }
  return a == b;
}

CanvasEncodingResult encodeCanvasBoard(CanvasEncodingRequest request) {
  final previous = CanvasBoardDocument(request.previous);
  final Map<String, Object?> data;
  if (request.metadataOnly) {
    data = {
      ...previous.data,
      'pulse': {
        ...?(previous.data['pulse'] as Map?),
        ...request.metadata,
      }..removeWhere((key, value) => key == 'displaySettings' && value == null),
    };
  } else {
    final generated = createCanvasDocument(
      entities: request.entities!,
      notes: request.notes,
      filePath: (path) =>
          request.filePaths[path] ?? (throw ArgumentError('External file')),
      metadata: request.metadata,
    );
    data = previous.merge(generated, groups: request.groups);
    (data['pulse'] as Map?)?.remove('graphLayout');
  }
  final document = CanvasBoardDocument.fromData(
    Map<String, dynamic>.from(data),
  );
  List<Map<String, dynamic>> notes(CanvasBoardDocument board) => [
    for (final node in board.nodes)
      if (node['type'] != 'group' && board.entityId(node) == null) node,
  ];
  final notesChanged =
      !request.metadataOnly &&
      !sameCanvasValue(notes(previous), notes(document));
  return CanvasEncodingResult(
    const JsonEncoder.withIndent('  ').convert(document.data),
    request.metadataOnly ? null : document,
    request.metadataOnly
        ? Map<String, dynamic>.from(document.data['pulse'] as Map)
        : null,
    notesChanged,
  );
}
