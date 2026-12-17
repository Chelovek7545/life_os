import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';

void main() {
  for (final axis in Axis.values) {
    for (final reverse in [false, true]) {
      testWidgets(
        'short $axis reverse=$reverse compresses at a fixed start and returns',
        (tester) async {
          final controller = ScrollController();
          final item = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              scrollBehavior: const AppScrollBehavior(),
              home: Center(
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: ListView(
                    controller: controller,
                    scrollDirection: axis,
                    reverse: reverse,
                    padding: EdgeInsets.zero,
                    itemExtent: 50,
                    children: [ColoredBox(key: item, color: Colors.red)],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(controller.position.maxScrollExtent, 0);
          final initial = tester.getRect(find.byKey(item));
          double extent(Rect rect) =>
              axis == Axis.vertical ? rect.height : rect.width;
          double crossExtent(Rect rect) =>
              axis == Axis.vertical ? rect.width : rect.height;
          double anchor(Rect rect) => axis == Axis.vertical
              ? (reverse ? rect.bottom : rect.top)
              : (reverse ? rect.right : rect.left);
          final forward = reverse ? 1000.0 : -1000.0;
          final delta = axis == Axis.vertical
              ? Offset(0, forward)
              : Offset(forward, 0);
          final list = find.byType(ListView);
          final press = await tester.startGesture(tester.getCenter(list));
          await press.moveBy(delta);
          await tester.pump();
          final compressed = tester.getRect(find.byKey(item));
          expect(extent(compressed), closeTo(extent(initial) * .94, .001));
          expect(crossExtent(compressed), closeTo(crossExtent(initial), .001));
          expect(anchor(compressed), closeTo(anchor(initial), .001));
          await press.up();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 160));
          final returning = tester.getRect(find.byKey(item));
          expect(extent(returning), greaterThan(extent(compressed)));
          expect(extent(returning), lessThan(extent(initial)));
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(item)), initial);
          final pull = await tester.startGesture(tester.getCenter(list));
          await pull.moveBy(-delta);
          await tester.pump();
          final stretched = tester.getRect(find.byKey(item));
          expect(extent(stretched), closeTo(extent(initial) * 1.08, .001));
          expect(anchor(stretched), closeTo(anchor(initial), .001));
          await pull.cancel();
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(item)), initial);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        },
      );
    }
  }

  testWidgets('a list growing beyond the viewport releases compression', (
    tester,
  ) async {
    final controller = ScrollController();
    final item = GlobalKey();
    var count = 1;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ListView.builder(
                  controller: controller,
                  padding: EdgeInsets.zero,
                  itemExtent: 50,
                  itemCount: count,
                  itemBuilder: (_, i) =>
                      ColoredBox(key: i == 0 ? item : null, color: Colors.red),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = tester.getRect(find.byKey(item));
    final press = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await press.moveBy(const Offset(0, -160));
    await tester.pump();
    expect(tester.getRect(find.byKey(item)).height, lessThan(initial.height));
    rebuild(() => count = 10);
    await tester.pumpAndSettle();
    expect(controller.position.maxScrollExtent, greaterThan(0));
    expect(tester.getRect(find.byKey(item)), initial);
    await press.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('nested short lists deform without moving the outer content', (
    tester,
  ) async {
    final outer = ScrollController();
    final inner = ScrollController();
    final outerItem = GlobalKey();
    final innerItem = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: ListView(
              controller: outer,
              padding: EdgeInsets.zero,
              children: [
                SizedBox(
                  key: outerItem,
                  height: 30,
                  child: const ColoredBox(color: Colors.blue),
                ),
                SizedBox(
                  height: 120,
                  child: ListView(
                    key: const ValueKey('inner'),
                    controller: inner,
                    padding: EdgeInsets.zero,
                    itemExtent: 50,
                    children: [ColoredBox(key: innerItem, color: Colors.red)],
                  ),
                ),
                const SizedBox(height: 500),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byKey(outerItem));
    expect(inner.position.maxScrollExtent, 0);
    expect(
      inner.position.physics.shouldAcceptUserOffset(inner.position),
      isTrue,
    );
    final press = await tester.startGesture(
      tester.getCenter(find.byKey(innerItem)),
    );
    await press.moveBy(const Offset(0, -120));
    await press.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(tester.getRect(find.byKey(outerItem)), before);
    expect(outer.offset, 0);
    expect(tester.getRect(find.byKey(innerItem)).height, lessThan(50));
    await press.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    outer.dispose();
    inner.dispose();
  });

  testWidgets('mouse wheel does not compress short content', (tester) async {
    final controller = ScrollController();
    final item = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: ListView(
              controller: controller,
              padding: EdgeInsets.zero,
              itemExtent: 50,
              children: [ColoredBox(key: item, color: Colors.red)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byKey(item));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(ListView)),
        scrollDelta: const Offset(0, 140),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(item)), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('reduced motion stops an active compression', (tester) async {
    final controller = ScrollController();
    final item = GlobalKey();
    var reduce = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
              child: Center(
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: ListView(
                    controller: controller,
                    padding: EdgeInsets.zero,
                    itemExtent: 50,
                    children: [ColoredBox(key: item, color: Colors.red)],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = tester.getRect(find.byKey(item));
    final press = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await press.moveBy(const Offset(0, -160));
    await tester.pump();
    expect(tester.getRect(find.byKey(item)).height, lessThan(initial.height));
    rebuild(() => reduce = true);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(item)), initial);
    await press.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
