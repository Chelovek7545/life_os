import 'package:graph_api/graph_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'canvas_graph_data.dart';

/// Compatibility adapter for graph layouts stored inside their Canvas file.
class GraphPositionsRepository implements GraphPositionsStore {
  GraphPositionsRepository({CanvasGraphData? data})
    : data = data ?? CanvasGraphData();

  final CanvasGraphData data;
  static const _lastSphereKey = 'life_graph.last_sphere';

  Future<Map<String, dynamic>?> _layout(String scopeId) async {
    final record = await data.read(scopeId);
    final metadata = record?.document.data['pulse'];
    final layout = metadata is Map ? metadata['graphLayout'] : null;
    return layout is Map ? Map<String, dynamic>.from(layout) : null;
  }

  Map<String, GraphPoint> _points(Object? raw) => raw is! Map
      ? const {}
      : {
          for (final entry in raw.entries)
            if (entry.value case {'x': final num x, 'y': final num y})
              entry.key as String: GraphPoint(x.toDouble(), y.toDouble()),
        };

  @override
  Future<Map<String, GraphPoint>?> loadPositions(String scopeId) async {
    final record = await data.read(scopeId);
    if (record == null) return null;
    final metadata = record.document.data['pulse'];
    final layout = metadata is Map ? metadata['graphLayout'] : null;
    if (layout is Map && layout.containsKey('positions')) {
      return _points(layout['positions']);
    }
    final geometry = record.document.entityGeometry;
    return geometry.isEmpty
        ? null
        : {
            for (final entry in geometry.entries)
              entry.key: GraphPoint(entry.value.x, entry.value.y),
          };
  }

  Future<void> _save(
    String scopeId,
    String name,
    Map<String, GraphPoint> positions,
  ) => data.update(scopeId, (document, _) {
    final metadata = Map<String, dynamic>.from(document['pulse'] as Map? ?? {});
    final layout = Map<String, dynamic>.from(
      metadata['graphLayout'] as Map? ?? {},
    );
    layout[name] = {
      for (final entry in positions.entries)
        entry.key: {'x': entry.value.x, 'y': entry.value.y},
    };
    metadata['graphLayout'] = layout;
    document['pulse'] = metadata;
    final nodes = document['nodes'] as List;
    final known = {
      for (final node in nodes)
        if (node['pulse'] case {'entityId': final String id}) id,
    };
    for (final entry in positions.entries) {
      if (known.contains(entry.key)) {
        final node =
            nodes.firstWhere(
                  (node) => (node['pulse'] as Map?)?['entityId'] == entry.key,
                )
                as Map;
        node['x'] = entry.value.x;
        node['y'] = entry.value.y;
        continue;
      }
      nodes.add({
        'id': 'pulse:${entry.key}',
        'type': 'text',
        'text': entry.key,
        'x': entry.value.x,
        'y': entry.value.y,
        'width': 212,
        'height': 120,
        'pulse': {
          'entityId': entry.key,
          'kind': entry.key == scopeId ? 'sphere' : 'entity',
          if (name == 'standalone') 'standalone': true,
        },
      });
    }
  });

  @override
  Future<void> savePositions(String id, Map<String, GraphPoint> positions) =>
      _save(id, 'positions', positions);

  @override
  Future<Map<String, GraphPoint>> loadStandalonePositions(String id) async {
    final record = await data.read(id);
    if (record == null) return const {};
    final layout = await _layout(id);
    if (layout?.containsKey('standalone') == true) {
      return _points(layout!['standalone']);
    }
    return {
      for (final entry in record.document.entityGeometry.entries)
        if (record.document.standaloneEntityIds.contains(entry.key))
          entry.key: GraphPoint(entry.value.x, entry.value.y),
    };
  }

  @override
  Future<void> saveStandalonePositions(
    String id,
    Map<String, GraphPoint> values,
  ) => _save(id, 'standalone', values);

  @override
  Future<Set<String>> loadRemovedTaskIds(String id) async {
    final record = await data.read(id);
    if (record == null) return {};
    final layout = await _layout(id);
    final raw = layout?['removedTaskIds'];
    return raw is List
        ? raw.cast<String>().toSet()
        : record.document.removedTaskIds;
  }

  @override
  Future<void> saveRemovedTaskIds(String id, Set<String> ids) =>
      data.update(id, (document, _) {
        final metadata = Map<String, dynamic>.from(
          document['pulse'] as Map? ?? {},
        );
        final layout = Map<String, dynamic>.from(
          metadata['graphLayout'] as Map? ?? {},
        );
        layout['removedTaskIds'] = ids.toList()..sort();
        metadata['graphLayout'] = layout;
        metadata['removedTaskIds'] = ids.toList()..sort();
        document['pulse'] = metadata;
      });

  @override
  Future<void> deletePositions(String id) => data.update(id, (document, _) {
    final metadata = document['pulse'];
    if (metadata is Map) metadata.remove('graphLayout');
  }, create: false);

  // Navigation preference, not graph content.
  @override
  Future<String?> loadLastSphereId() async =>
      (await SharedPreferences.getInstance()).getString(_lastSphereKey);

  @override
  Future<void> saveLastSphereId(String id) async =>
      (await SharedPreferences.getInstance()).setString(_lastSphereKey, id);
}
