import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graph_canvas/graph_canvas.dart';

void main() {
  test(
    'queries match a full scan through updates, negative coordinates and large objects',
    () {
      final random = Random(82);
      final index = GraphSpatialIndex<int>();
      final values = <int, Rect>{};
      for (var id = 0; id < 1500; id++) {
        final rect = Rect.fromLTWH(
          random.nextDouble() * 40000 - 20000,
          random.nextDouble() * 40000 - 20000,
          50 + random.nextDouble() * 1500,
          50 + random.nextDouble() * 1500,
        );
        values[id] = rect;
        index.update(id, rect);
      }
      values[1500] = const Rect.fromLTRB(-1e8, -1e8, 1e8, 1e8);
      index.update(1500, values[1500]!);
      for (var step = 0; step < 100; step++) {
        final id = random.nextInt(1500);
        final rect = values[id]!.shift(
          Offset(random.nextDouble() * 3000, -random.nextDouble() * 3000),
        );
        values[id] = rect;
        index.update(id, rect);
        final window = Rect.fromLTWH(
          random.nextDouble() * 40000 - 20000,
          random.nextDouble() * 40000 - 20000,
          900,
          600,
        );
        expect(index.query(window, pinned: [0]), [
          for (final entry in values.entries)
            if (entry.key == 0 || window.overlaps(entry.value)) entry.key,
        ]);
      }
      index.remove(0);
      values.remove(0);
      expect(
        index.query(const Rect.fromLTRB(-1e10, -1e10, 1e10, 1e10)),
        values.keys,
      );
      expect(index.query(null), values.keys);
      index.clear();
      expect(index.query(null), isEmpty);
    },
  );

  test('a small viewport examines nearby buckets instead of every object', () {
    final index = GraphSpatialIndex<int>();
    for (var i = 0; i < 10000; i++) {
      index.update(
        i,
        Rect.fromLTWH((i % 100) * 1024.0, (i ~/ 100) * 1024.0, 100, 100),
      );
    }
    expect(index.query(const Rect.fromLTWH(0, 0, 200, 200)), [0]);
    expect(index.lastQueryCandidateCount, lessThan(10));
    index.update(9999, const Rect.fromLTWH(50, 50, 100, 100));
    expect(index.query(const Rect.fromLTWH(0, 0, 200, 200)), [0, 9999]);
    expect(index.lastQueryCandidateCount, lessThan(10));
  });
}
