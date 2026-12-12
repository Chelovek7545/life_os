import 'dart:ui';

/// A bounded grid index with a fallback for very large objects and viewports.
class GraphSpatialIndex<T extends Object> {
  GraphSpatialIndex({this.cellSize = 512, this.maxCells = 256})
    : assert(cellSize > 0),
      assert(maxCells > 0);

  final double cellSize;
  final int maxCells;
  final _entries = <T, ({Rect bounds, int order, List<(int, int)>? cells})>{};
  final _buckets = <(int, int), Set<T>>{};
  final _large = <T>{};
  int _nextOrder = 0;
  int lastQueryCandidateCount = 0;

  List<(int, int)>? _cells(Rect bounds) {
    final left = (bounds.left / cellSize).floor();
    final right = (bounds.right / cellSize).floor();
    final top = (bounds.top / cellSize).floor();
    final bottom = (bounds.bottom / cellSize).floor();
    if (right - left + 1 > maxCells ||
        bottom - top + 1 > maxCells ||
        (right - left + 1) * (bottom - top + 1) > maxCells) {
      return null;
    }
    return [
      for (var x = left; x <= right; x++)
        for (var y = top; y <= bottom; y++) (x, y),
    ];
  }

  void update(T id, Rect bounds) {
    final old = _entries[id];
    if (old?.bounds == bounds) return;
    final order = old?.order ?? _nextOrder++;
    remove(id);
    final cells = _cells(bounds);
    _entries[id] = (bounds: bounds, order: order, cells: cells);
    if (cells == null) {
      _large.add(id);
    } else {
      for (final cell in cells) {
        (_buckets[cell] ??= {}).add(id);
      }
    }
  }

  void remove(T id) {
    final old = _entries.remove(id);
    if (old == null) return;
    _large.remove(id);
    for (final cell in old.cells ?? const <(int, int)>[]) {
      final bucket = _buckets[cell]!;
      bucket.remove(id);
      if (bucket.isEmpty) _buckets.remove(cell);
    }
  }

  List<T> query(Rect? window, {Iterable<T> pinned = const []}) {
    final cells = window == null ? null : _cells(window);
    final candidates = cells == null
        ? _entries.keys.toSet()
        : <T>{..._large, for (final cell in cells) ...?_buckets[cell]};
    final keep = pinned.toSet();
    candidates.addAll(keep.where(_entries.containsKey));
    lastQueryCandidateCount = candidates.length;
    return candidates
        .where(
          (id) =>
              window == null ||
              keep.contains(id) ||
              _entries[id]!.bounds.overlaps(window),
        )
        .toList()
      ..sort((a, b) => _entries[a]!.order.compareTo(_entries[b]!.order));
  }

  void clear() {
    _entries.clear();
    _buckets.clear();
    _large.clear();
    _nextOrder = 0;
    lastQueryCandidateCount = 0;
  }
}
