enum PulseBoardSize {
  wide(16),
  narrow(36);

  const PulseBoardSize(this.rows);
  static const columns = 16;
  final int rows;
}

enum PulseEdge { left, top, right, bottom }

typedef PulseCells = ({int x, int y, int w, int h});

extension PulseCellGeometry on PulseCells {
  int get right => x + w;
  int get bottom => y + h;

  PulseCells at(int x, int y) => (x: x, y: y, w: w, h: h);

  bool overlaps(PulseCells other) =>
      x < other.right &&
      right > other.x &&
      y < other.bottom &&
      bottom > other.y;

  bool contains(PulseCells other) =>
      x <= other.x &&
      right >= other.right &&
      y <= other.y &&
      bottom >= other.bottom;

  PulseCells resize(PulseEdge edge, int delta) => switch (edge) {
    PulseEdge.left => (x: x + delta, y: y, w: w - delta, h: h),
    PulseEdge.top => (x: x, y: y + delta, w: w, h: h - delta),
    PulseEdge.right => (x: x, y: y, w: w + delta, h: h),
    PulseEdge.bottom => (x: x, y: y, w: w, h: h + delta),
  };
}

class PulsePlacement {
  const PulsePlacement(
    this.id, {
    required int x,
    required int y,
    required int w,
    required int h,
  }) : cells = (x: x, y: y, w: w, h: h);

  const PulsePlacement.inCells(this.id, this.cells);

  final String id;
  final PulseCells cells;

  List<Object> toJson() => [id, cells.x, cells.y, cells.w, cells.h];
}

typedef PulseMove = ({
  PulseCells target,
  List<PulsePlacement>? placements,
  String? swapWith,
});

class PulseGrid {
  const PulseGrid(this.size, this.placements);

  static const minWidth = 4;
  static const minHeight = 2;
  final PulseBoardSize size;
  final List<PulsePlacement> placements;

  bool _fits(PulseCells cells) =>
      cells.x >= 0 &&
      cells.y >= 0 &&
      cells.w >= minWidth &&
      cells.h >= minHeight &&
      cells.x <= PulseBoardSize.columns - cells.w &&
      cells.y <= size.rows - cells.h;

  List<PulsePlacement>? _replace(Map<String, PulseCells> changes) {
    final result = <PulsePlacement>[];
    for (final item in placements) {
      final cells = changes[item.id] ?? item.cells;
      if (!_fits(cells) || result.any((other) => cells.overlaps(other.cells))) {
        return null;
      }
      result.add(PulsePlacement.inCells(item.id, cells));
    }
    return List.unmodifiable(result);
  }

  PulseMove move(PulsePlacement item, int dx, int dy) {
    final from = item.cells;
    final target = from.at(
      (from.x + dx).clamp(0, PulseBoardSize.columns - from.w),
      (from.y + dy).clamp(0, size.rows - from.h),
    );
    final hits = placements.where(
      (other) => other.id != item.id && target.overlaps(other.cells),
    );
    if (hits.isEmpty) {
      return (
        target: target,
        placements: _replace({item.id: target}),
        swapWith: null,
      );
    }
    if (hits.length == 1) {
      final other = hits.single;
      final to = other.cells;
      if (target.contains(to) || to.contains(target)) {
        final swapped = target.at(to.x, to.y);
        final result = _replace({
          item.id: swapped,
          other.id: to.at(from.x, from.y),
        });
        if (result != null) {
          return (target: swapped, placements: result, swapWith: other.id);
        }
      }
    }
    return (target: target, placements: null, swapWith: null);
  }

  PulseMove resize(
    PulsePlacement item,
    PulseEdge edge,
    int delta, {
    PulsePlacement? neighbor,
  }) {
    final start = item.cells;
    final end = switch (edge) {
      PulseEdge.left => delta.clamp(-start.x, start.w - minWidth),
      PulseEdge.top => delta.clamp(-start.y, start.h - minHeight),
      PulseEdge.right => delta.clamp(
        minWidth - start.w,
        PulseBoardSize.columns - start.right,
      ),
      PulseEdge.bottom => delta.clamp(
        minHeight - start.h,
        size.rows - start.bottom,
      ),
    };
    final other = neighbor?.cells;
    final shift = other == null
        ? end
        : switch (edge) {
            PulseEdge.right => end.clamp(
              minWidth - start.w,
              other.w - minWidth,
            ),
            PulseEdge.bottom => end.clamp(
              minHeight - start.h,
              other.h - minHeight,
            ),
            _ => throw ArgumentError.value(edge),
          };
    final target = start.resize(edge, shift);
    final result = _replace({
      item.id: target,
      if (neighbor != null && other != null)
        neighbor.id: other.resize(
          edge == PulseEdge.right ? PulseEdge.left : PulseEdge.top,
          shift,
        ),
    });
    return (target: target, placements: result, swapWith: null);
  }

  PulsePlacement? availableSpace(String id, int width, int height) {
    if (placements.any((item) => item.id == id)) return null;
    for (final (w, h) in [(width, height), (minWidth, minHeight)]) {
      for (var y = 0; y + h <= size.rows; y++) {
        for (var x = 0; x + w <= PulseBoardSize.columns; x++) {
          final cells = (x: x, y: y, w: w, h: h);
          if (!placements.any((item) => item.cells.overlaps(cells))) {
            return PulsePlacement.inCells(id, cells);
          }
        }
      }
    }
    return null;
  }

  static List<PulsePlacement>? decode(PulseBoardSize size, Object? json) {
    if (json is! List) return null;
    final result = <PulsePlacement>[];
    final ids = <String>{};
    final grid = PulseGrid(size, result);
    for (final row in json) {
      if (row case [
        final String id,
        final int x,
        final int y,
        final int w,
        final int h,
      ]) {
        final item = PulsePlacement(id, x: x, y: y, w: w, h: h);
        if (id.isEmpty ||
            !ids.add(id) ||
            !grid._fits(item.cells) ||
            result.any((other) => item.cells.overlaps(other.cells))) {
          return null;
        }
        result.add(item);
      } else {
        return null;
      }
    }
    return List.unmodifiable(result);
  }
}

abstract final class PulseWidgetId {
  static const annual = 'annual-goals';
  static const statistics = 'statistics';
  static const canvases = 'canvases';
  static const spheres = 'spheres';
  static const today = 'today';
  static const focus = 'focus-now';
  static const goals = 'goals';
  static const habits = 'habits.today';
}

class PulseBoardLayout {
  const PulseBoardLayout({required this.wide, required this.narrow});
  final List<PulsePlacement> wide;
  final List<PulsePlacement> narrow;

  List<PulsePlacement> forSize(PulseBoardSize size) =>
      size == PulseBoardSize.wide ? wide : narrow;

  PulseBoardLayout withSize(
    PulseBoardSize size,
    List<PulsePlacement> placements,
  ) => size == PulseBoardSize.wide
      ? PulseBoardLayout(wide: placements, narrow: narrow)
      : PulseBoardLayout(wide: wide, narrow: placements);

  Map<String, Object> toJson() => {
    'wide': wide.map((item) => item.toJson()).toList(),
    'narrow': narrow.map((item) => item.toJson()).toList(),
  };

  static PulseBoardLayout? decode(Object? json) {
    if (json is! Map) return null;
    final wide = PulseGrid.decode(PulseBoardSize.wide, json['wide']);
    final narrow = PulseGrid.decode(PulseBoardSize.narrow, json['narrow']);
    return wide == null || narrow == null
        ? null
        : PulseBoardLayout(wide: wide, narrow: narrow);
  }

  static const overview = PulseBoardLayout(
    wide: [
      PulsePlacement(PulseWidgetId.annual, x: 0, y: 0, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.canvases, x: 0, y: 4, w: 4, h: 12),
      PulsePlacement(PulseWidgetId.today, x: 4, y: 4, w: 4, h: 4),
      PulsePlacement(PulseWidgetId.focus, x: 8, y: 4, w: 4, h: 4),
      PulsePlacement(PulseWidgetId.statistics, x: 4, y: 8, w: 8, h: 4),
      PulsePlacement(PulseWidgetId.habits, x: 4, y: 12, w: 8, h: 4),
      PulsePlacement(PulseWidgetId.spheres, x: 12, y: 4, w: 4, h: 4),
      PulsePlacement(PulseWidgetId.goals, x: 12, y: 8, w: 4, h: 8),
    ],
    narrow: [
      PulsePlacement(PulseWidgetId.annual, x: 0, y: 0, w: 16, h: 7),
      PulsePlacement(PulseWidgetId.today, x: 0, y: 7, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.focus, x: 0, y: 11, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.statistics, x: 0, y: 15, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.habits, x: 0, y: 19, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.canvases, x: 0, y: 23, w: 16, h: 5),
      PulsePlacement(PulseWidgetId.spheres, x: 0, y: 28, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.goals, x: 0, y: 32, w: 16, h: 4),
    ],
  );

  static const daily = PulseBoardLayout(
    wide: [
      PulsePlacement(PulseWidgetId.today, x: 0, y: 0, w: 8, h: 6),
      PulsePlacement(PulseWidgetId.statistics, x: 0, y: 6, w: 8, h: 5),
      PulsePlacement(PulseWidgetId.habits, x: 0, y: 11, w: 8, h: 5),
      PulsePlacement(PulseWidgetId.focus, x: 8, y: 0, w: 8, h: 4),
      PulsePlacement(PulseWidgetId.annual, x: 8, y: 4, w: 8, h: 4),
      PulsePlacement(PulseWidgetId.canvases, x: 8, y: 8, w: 4, h: 8),
      PulsePlacement(PulseWidgetId.spheres, x: 12, y: 8, w: 4, h: 4),
      PulsePlacement(PulseWidgetId.goals, x: 12, y: 12, w: 4, h: 4),
    ],
    narrow: [
      PulsePlacement(PulseWidgetId.today, x: 0, y: 0, w: 16, h: 6),
      PulsePlacement(PulseWidgetId.focus, x: 0, y: 6, w: 16, h: 3),
      PulsePlacement(PulseWidgetId.habits, x: 0, y: 9, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.statistics, x: 0, y: 13, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.annual, x: 0, y: 17, w: 16, h: 7),
      PulsePlacement(PulseWidgetId.canvases, x: 0, y: 24, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.spheres, x: 0, y: 28, w: 16, h: 4),
      PulsePlacement(PulseWidgetId.goals, x: 0, y: 32, w: 16, h: 4),
    ],
  );
}
