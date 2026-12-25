import 'canvas_catalog.dart';

/// A connected component of goal-to-goal sequence edges on a single canvas.
/// The same goal may appear in components on different canvases.
class CanvasGoalChain {
  CanvasGoalChain._({
    required this.canvas,
    required this.goalIds,
    required this.predecessors,
    required this.hasBranches,
  });

  final CanvasSummary canvas;
  final List<String> goalIds;
  final Map<String, Set<String>> predecessors;
  final bool hasBranches;

  String? get savedTitle {
    final metadata = canvas.preview.data['pulse'];
    final names = metadata is Map ? metadata['goalChainNames'] : null;
    if (names is! Map) return null;
    for (final id in goalIds) {
      final title = names[id];
      if (title is String && title.trim().isNotEmpty) return title;
    }
    return null;
  }

  /// Extract components and order each by its directed edges. Only live goals
  /// participate; deleted entities must not appear as actionable steps.
  static List<CanvasGoalChain> collect(
    Iterable<CanvasSummary> canvases,
    Set<String> liveGoalIds,
  ) {
    final chains = <CanvasGoalChain>[];
    for (final canvas in canvases) {
      final cards = CanvasCards.fromDocument(canvas.preview);
      final incoming = <String, Set<String>>{};
      final outgoing = <String, Set<String>>{};
      for (final entry in cards.predecessors.entries) {
        final to = entry.key;
        if (!liveGoalIds.contains(to)) continue;
        for (final from in entry.value) {
          if (!liveGoalIds.contains(from)) continue;
          (incoming[to] ??= {}).add(from);
          (outgoing[from] ??= {}).add(to);
        }
      }

      final visited = <String>{};
      for (final id in cards.snapshots.keys) {
        if (!incoming.containsKey(id) && !outgoing.containsKey(id)) continue;
        if (!visited.add(id)) continue;
        final component = [id];
        for (var i = 0; i < component.length; i++) {
          final current = component[i];
          for (final neighbor in [
            ...?incoming[current],
            ...?outgoing[current],
          ]) {
            if (visited.add(neighbor)) component.add(neighbor);
          }
        }

        final remaining = {
          for (final id in component) id: incoming[id]?.length ?? 0,
        };
        final order = [
          for (final id in component)
            if (remaining[id] == 0) id,
        ];
        for (var i = 0; i < order.length; i++) {
          for (final next in outgoing[order[i]] ?? const <String>{}) {
            final count = remaining[next]! - 1;
            remaining[next] = count;
            if (count == 0) order.add(next);
          }
        }
        // Externally edited documents may contain cycles. Keep those goals
        // visible, with explicit predecessor labels instead of a linear path.
        final cyclic = order.length != component.length;
        if (cyclic) order.addAll(component.where((id) => remaining[id]! > 0));
        chains.add(
          CanvasGoalChain._(
            canvas: canvas,
            goalIds: List.unmodifiable(order),
            predecessors: Map.unmodifiable({
              for (final id in order)
                id: Set<String>.unmodifiable(incoming[id] ?? const {}),
            }),
            hasBranches:
                cyclic ||
                component.any(
                  (id) =>
                      (incoming[id]?.length ?? 0) > 1 ||
                      (outgoing[id]?.length ?? 0) > 1,
                ),
          ),
        );
      }
    }
    return List.unmodifiable(chains);
  }
}
