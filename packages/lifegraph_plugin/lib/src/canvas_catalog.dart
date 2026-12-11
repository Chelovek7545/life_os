import 'package:graph_api/graph_api.dart';
import 'package:notes_api/notes_api.dart';

import '../canvas_board.dart';

abstract interface class CanvasCatalogStore {
  Future<List<String>> listCanvasIds();
  Future<CanvasBoardSession> openCatalogCanvas(String id);
}

class CanvasSummary {
  const CanvasSummary({
    required this.id,
    required this.title,
    required this.cardCount,
    required this.updatedAt,
    required this.preview,
    this.sourceId,
    this.sourceKind,
  });

  final String id;
  final String title;
  final int cardCount;
  final DateTime? updatedAt;
  final CanvasBoardDocument preview;
  final String? sourceId;
  final String? sourceKind;

  List<String> get projectIds =>
      (preview.data['pulse'] is Map &&
          preview.data['pulse']['projects'] is List)
      ? (preview.data['pulse']['projects'] as List).whereType<String>().toList()
      : const [];

  static CanvasSummary? read(String id, String raw, {String? legacyTitle}) {
    final document = CanvasBoardDocument(raw)..validateScope(id);
    final metadata = document.data['pulse'];
    final meta = metadata is Map ? metadata : const {};
    final legacy =
        meta['canvasId'] == null &&
        (meta['sphereId'] == id || legacyTitle != null);
    if (!legacy && meta['canvasId'] != id) return null;
    final title = meta['title'];
    final date = meta['updatedAt'];
    final sourceId = meta['sourceId'];
    final sourceKind = meta['sourceKind'];
    return CanvasSummary(
      id: id,
      title: title is String && title.trim().isNotEmpty
          ? title
          : legacyTitle ??
                (legacy
                    ? CanvasCards.fromDocument(document).snapshots[id]?.title
                    : null) ??
                'Канвас',
      cardCount: document.nodes.where((node) => node['type'] != 'group').length,
      updatedAt: date is String ? DateTime.tryParse(date) : null,
      preview: document,
      sourceId: sourceId is String ? sourceId : (legacy ? id : null),
      sourceKind: sourceKind is String
          ? sourceKind
          : (legacy ? 'sphere' : null),
    );
  }
}

class CanvasStructure {
  CanvasStructure(
    List<GraphNodeData> catalog,
    String sourceId, {
    Set<GraphLinkType> linkTypes = const {
      GraphLinkType.hierarchy,
      GraphLinkType.sequence,
    },
    bool followSequences = false,
  }) : linkTypes = Set.unmodifiable(linkTypes),
       root = catalog.where((node) => node.id == sourceId).firstOrNull {
    final root = this.root;
    if (root == null) return;
    final byParent = <String, List<GraphNodeData>>{};
    final byPredecessor = <String, List<GraphNodeData>>{};
    for (final item in catalog) {
      if (item.parentId case final parent?) (byParent[parent] ??= []).add(item);
      if (followSequences && linkTypes.contains(GraphLinkType.sequence)) {
        for (final predecessor in graphPredecessorIds(item.attributes)) {
          (byPredecessor[predecessor] ??= []).add(item);
        }
      }
    }
    final visited = {root.id};
    nodes.add(root);
    for (var i = 0; i < nodes.length; i++) {
      final parent = nodes[i].id;
      final children = [
        if (linkTypes.contains(GraphLinkType.hierarchy)) ...?byParent[parent],
        ...?byPredecessor[parent],
      ].where((item) => visited.add(item.id)).toList();
      _children[parent] = children;
      for (final child in children) {
        _layoutParents[child.id] = parent;
      }
      nodes.addAll(children);
    }
  }

  final GraphNodeData? root;
  final Set<GraphLinkType> linkTypes;
  final _layoutParents = <String, String>{};
  final nodes = <GraphNodeData>[];
  final _children = <String, List<GraphNodeData>>{};

  List<GraphNodeData> childrenOf(String id) => _children[id] ?? const [];
  String? layoutParentOf(String id) => _layoutParents[id];

  List<GraphNodeData> selected(Set<String> ids) => [
    for (final node in nodes)
      if (ids.contains(node.id))
        CanvasCards.onBoard(
          node,
          parentId:
              linkTypes.contains(GraphLinkType.hierarchy) &&
                  node.id != root?.id &&
                  ids.contains(node.parentId)
              ? node.parentId
              : null,
          predecessors: !linkTypes.contains(GraphLinkType.sequence)
              ? const []
              : graphPredecessorIds(node.attributes).where(ids.contains),
        ),
  ];
}

/// The board owns membership and links. Titles and statuses use live entities.
class CanvasCards {
  CanvasCards.fromDocument(CanvasBoardDocument document) {
    final entityIds = <String, String>{};
    final removed = document.removedTaskIds;
    for (final card in document.nodes) {
      final id = document.entityId(card);
      if (id == null || removed.contains(id)) continue;
      entityIds[card['id'] as String] = id;
      final meta = card['pulse'];
      final kind = meta is Map ? meta['kind'] : null;
      final text = card['text'];
      final lines = text is String ? text.split('\n\n') : const <String>[];
      snapshots[id] = GraphNodeData(
        id: id,
        kind: kind is String ? kind : 'entity',
        title: lines.firstOrNull?.replaceFirst(RegExp(r'^#+\s*'), '') ?? id,
        subtitle: lines.skip(1).join('\n\n'),
        color: card['color'] is String ? card['color'] as String : '#E5E2E1',
      );
    }
    for (final edge in document.edges) {
      final from = entityIds[edge['fromNode']];
      final to = entityIds[edge['toNode']];
      if (from == null || to == null || from == to) continue;
      final meta = edge['pulse'];
      final kind = meta is Map ? meta['kind'] : null;
      final edgeId = edge['id'] as String;
      if (kind == 'hierarchy' || edgeId.startsWith('pulse-hierarchy:')) {
        if (canConnect(from, to)) parents[to] = from;
      } else if (kind == 'sequence' || edgeId.startsWith('pulse-sequence:')) {
        (predecessors[to] ??= {}).add(from);
      }
    }
  }

  final snapshots = <String, GraphNodeData>{};
  final parents = <String, String>{};
  final predecessors = <String, Set<String>>{};

  bool canConnect(String from, String to) {
    if (from == to ||
        parents[to] == from ||
        !snapshots.containsKey(from) ||
        !snapshots.containsKey(to)) {
      return false;
    }
    for (String? parent = from; parent != null; parent = parents[parent]) {
      if (parent == to) return false;
    }
    return true;
  }

  List<GraphNodeData> project(Map<String, GraphNodeData> live) {
    final children = <String, List<String>>{};
    for (final entry in parents.entries) {
      (children[entry.value] ??= []).add(entry.key);
    }
    final ids = snapshots.keys.where((id) => !parents.containsKey(id)).toList();
    for (var i = 0; i < ids.length; i++) {
      ids.addAll(children[ids[i]] ?? const []);
    }
    return [
      for (final id in ids)
        onBoard(
          live[id] ?? snapshots[id]!,
          parentId: parents[id],
          predecessors: predecessors[id] ?? const {},
        ),
    ];
  }

  static GraphNodeData onBoard(
    GraphNodeData node, {
    String? parentId,
    Iterable<String> predecessors = const [],
  }) => GraphNodeData(
    id: node.id,
    kind: node.kind,
    title: node.title,
    subtitle: node.subtitle,
    color: node.color,
    parentId: parentId,
    attributes: {
      ...node.attributes,
      'predecessorTaskIds': predecessors.toList(),
    },
  );

  void remove(String id) {
    snapshots.remove(id);
    parents.removeWhere((child, parent) => child == id || parent == id);
    predecessors.remove(id);
    for (final values in predecessors.values) {
      values.remove(id);
    }
  }
}
