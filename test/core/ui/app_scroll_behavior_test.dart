import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';

void main() {
  testWidgets('a shared controller keeps each viewport fade independent', (
    tester,
  ) async {
    final controller = ScrollController();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(
          showScrollbar: false,
          stretchOverscroll: false,
        ),
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 400,
              height: 200,
              child: Row(
                children: [
                  for (var i = 0; i < 2; i++)
                    Expanded(
                      child: ListView(
                        controller: controller,
                        children: const [
                          SizedBox(
                            height: 600,
                            child: ColoredBox(color: Color(0xFFFF0000)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.positions.length, 2);
    controller.positions.first.jumpTo(8);
    await tester.pumpAndSettle();
    final alphas = (await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final result = [
        data[(image.width + 100) * 4 + 3],
        data[(image.width + 300) * 4 + 3],
      ];
      image.dispose();
      return result;
    }))!;
    expect(alphas[0], lessThan(150));
    expect(alphas[1], 255);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('scrollbar can be toggled and PageView skips fade and stretch', (
    tester,
  ) async {
    final controller = ScrollController();
    late StateSetter rebuild;
    var scrollbar = true;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return MaterialApp(
            theme: ThemeData(platform: TargetPlatform.windows),
            scrollBehavior: AppScrollBehavior(showScrollbar: scrollbar),
            home: ListView(
              controller: controller,
              children: const [SizedBox(height: 2000)],
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Scrollbar), findsOneWidget);
    rebuild(() => scrollbar = false);
    await tester.pumpAndSettle();
    expect(find.byType(Scrollbar), findsNothing);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    final key = GlobalKey();
    final page = PageController();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 200,
              height: 200,
              child: PageView(
                controller: page,
                children: const [
                  ColoredBox(color: Colors.red),
                  ColoredBox(color: Colors.blue),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    page.jumpTo(100);
    await tester.pumpAndSettle();
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    final alphas = (await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final result = [
        data[(image.width + 1) * 4 + 3],
        data[(image.width + 198) * 4 + 3],
      ];
      image.dispose();
      return result;
    }))!;
    expect(alphas, [255, 255]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    page.dispose();
  });

  testWidgets('fade repaints without scheduling widget rebuilds', (
    tester,
  ) async {
    final controller = ScrollController(initialScrollOffset: 1);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(
          stretchOverscroll: false,
          showScrollbar: false,
        ),
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: ListView(
              controller: controller,
              children: const [
                SizedBox(height: 800, child: ColoredBox(color: Colors.red)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final owner = tester.binding.buildOwner!;
    final scheduled = owner.onBuildScheduled;
    var rebuilds = 0;
    owner.onBuildScheduled = () {
      rebuilds++;
      scheduled?.call();
    };
    try {
      controller.jumpTo(6);
      expect(rebuilds, 0);
      await tester.pumpAndSettle();
      expect(rebuilds, 0);
    } finally {
      owner.onBuildScheduled = scheduled;
    }
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'transparent fade reveals different backgrounds and follows viewport resize',
    (tester) async {
      final controller = ScrollController(initialScrollOffset: 100);
      final key = GlobalKey();
      late StateSetter rebuild;
      var height = 200.0;
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(
            stretchOverscroll: false,
            showScrollbar: false,
          ),
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: 200,
                    height: height,
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ColoredBox(color: Color(0xFFFF0000)),
                              ),
                              Expanded(
                                child: ColoredBox(color: Color(0xFF0000FF)),
                              ),
                            ],
                          ),
                        ),
                        ListView(
                          controller: controller,
                          children: const [
                            SizedBox(
                              height: 400,
                              child: ColoredBox(color: Color(0xFF00FF00)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<List<int>> samples() async => (await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        int channel(int x, int y, int c) => data[(y * image.width + x) * 4 + c];
        final result = [
          channel(50, 1, 0),
          channel(150, 1, 2),
          channel(50, 100, 1),
        ];
        image.dispose();
        return result;
      }))!;
      final faded = await samples();
      expect(faded[0], greaterThan(200));
      expect(faded[1], greaterThan(200));
      expect(faded[2], 255);
      controller.jumpTo(0);
      rebuild(() => height = 450);
      await tester.pumpAndSettle();
      expect(controller.position.maxScrollExtent, 0);
      expect(await samples(), [0, 0, 255]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  testWidgets('nested scroll notifications do not fade the outer list', (
    tester,
  ) async {
    final outer = ScrollController();
    final inner = ScrollController();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(
          stretchOverscroll: false,
          showScrollbar: false,
        ),
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 200,
              height: 200,
              child: ListView(
                controller: outer,
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(
                    height: 30,
                    child: ColoredBox(color: Color(0xFFFF0000)),
                  ),
                  SizedBox(
                    height: 120,
                    child: ListView(
                      controller: inner,
                      children: const [SizedBox(height: 400)],
                    ),
                  ),
                  const SizedBox(height: 400),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    inner.jumpTo(100);
    await tester.pumpAndSettle();
    final red = await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final red = data[(image.width + 100) * 4];
      image.dispose();
      return red;
    });
    expect(outer.offset, 0);
    expect(red, 255);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    outer.dispose();
    inner.dispose();
  });

  for (final (start, end) in [(true, false), (false, true), (false, false)]) {
    testWidgets(
      'start=$start end=$end independently control fade with hidden scrollbar',
      (tester) async {
        final controller = ScrollController(initialScrollOffset: 100);
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.windows),
            scrollBehavior: AppScrollBehavior(
              fadeStart: start,
              fadeEnd: end,
              stretchOverscroll: false,
              showScrollbar: false,
            ),
            home: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: ListView(
                    controller: controller,
                    children: const [
                      SizedBox(
                        height: 600,
                        child: ColoredBox(color: Color(0xFFFF0000)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Scrollbar), findsNothing);
        final alphas = (await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final result = [
            data[(image.width + 100) * 4 + 3],
            data[((image.height - 2) * image.width + 100) * 4 + 3],
          ];
          image.dispose();
          return result;
        }))!;
        expect(alphas[0], start ? lessThan(40) : 255);
        expect(alphas[1], end ? lessThan(40) : 255);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );
  }

  testWidgets('short content stretches gently towards its start', (
    tester,
  ) async {
    final controller = ScrollController();
    final item = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: ListView(
                controller: controller,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    key: item,
                    height: 50,
                    child: const ColoredBox(color: Colors.red),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final normal = tester.getRect(find.byKey(item));
    expect(controller.position.maxScrollExtent, 0);
    final drag = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await drag.moveBy(const Offset(0, 130));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(find.byKey(item)).height, greaterThan(normal.height));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(item)), normal);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'short content has no top overlay during a transient overscroll',
    (tester) async {
      final controller = ScrollController();
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(
            fadeColor: Colors.black,
            stretchOverscroll: false,
          ),
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: ListView(
                    controller: controller,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    children: const [
                      SizedBox(
                        height: 200,
                        child: ColoredBox(color: Color(0xFFFF0000)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.position.maxScrollExtent, 0);
      controller.jumpTo(14);
      await tester.pump();
      expect(controller.position.outOfRange, isTrue);
      final red = await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        final value = bytes[(200 + 100) * 4];
        image.dispose();
        return value;
      });
      expect(red, 255);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets(
    'Material scroll keeps inertia and stretches content at the boundary',
    (tester) async {
      final controller = ScrollController();
      final firstItem = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          home: SizedBox(
            height: 200,
            child: ListView.builder(
              controller: controller,
              itemCount: 100,
              itemExtent: 50,
              itemBuilder: (_, index) =>
                  SizedBox(key: index == 0 ? firstItem : null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(ListView);
      await tester.fling(list, const Offset(0, -150), 1000);
      final released = controller.offset;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(controller.offset, greaterThan(released));
      await tester.pumpAndSettle();
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      final first = find.byKey(firstItem);
      double visibleHeight() =>
          tester.getBottomRight(first).dy - tester.getTopLeft(first).dy;
      final normalHeight = visibleHeight();
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, 150));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.offset, 0);
      expect(visibleHeight(), greaterThan(normalHeight));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(0, 1));
      expect(visibleHeight(), closeTo(normalHeight, .01));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  for (final axis in Axis.values) {
    for (final reverse in [false, true]) {
      final tintWithoutStretch = axis == Axis.vertical && !reverse;
      testWidgets(
        'soft fade follows $axis edges with reverse=$reverse and reveals the final item',
        (tester) async {
          final controller = ScrollController();
          final key = GlobalKey();
          var count = 20;
          late StateSetter rebuild;
          await tester.pumpWidget(
            MaterialApp(
              scrollBehavior: AppScrollBehavior(
                fadeExtent: 56,
                fadeColor: tintWithoutStretch ? Colors.black : null,
                stretchOverscroll: !tintWithoutStretch,
              ),
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    rebuild = setState;
                    return Center(
                      child: RepaintBoundary(
                        key: key,
                        child: ColoredBox(
                          color: Colors.black,
                          child: SizedBox(
                            width: 200,
                            height: 200,
                            child: ListView.builder(
                              controller: controller,
                              scrollDirection: axis,
                              reverse: reverse,
                              itemCount: count,
                              itemExtent: 50,
                              itemBuilder: (_, _) =>
                                  const ColoredBox(color: Color(0xFFFF0000)),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (tintWithoutStretch) {
            expect(find.byType(StretchingOverscrollIndicator), findsNothing);
          }
          Future<List<int>> edges() async => (await tester.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            int red(int offset) =>
                bytes[((axis == Axis.vertical
                        ? offset * 200 + 100
                        : 100 * 200 + offset) *
                    4)];
            final result = [red(1), red(100), red(175)];
            image.dispose();
            return result;
          }))!;
          final start = await edges();
          expect(start[reverse ? 2 : 0], 255);
          expect(start[reverse ? 0 : 2], lessThan(200));
          controller.jumpTo(100);
          await tester.pumpAndSettle();
          final middle = await edges();
          expect(middle[0], lessThan(100));
          expect(middle[1], 255);
          expect(middle[2], lessThan(200));
          controller.jumpTo(controller.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final end = await edges();
          expect(end[reverse ? 0 : 2], 255);
          rebuild(() => count = 4);
          await tester.pumpAndSettle();
          expect(await edges(), [255, 255, 255]);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        },
      );
    }
  }

  testWidgets(
    'reduced motion uses clamping and custom list physics remain in control',
    (tester) async {
      final controller = ScrollController();
      var reduce = false;
      ScrollPhysics? explicit;
      late StateSetter rebuild;
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduce),
                child: ListView.builder(
                  controller: controller,
                  physics: explicit,
                  itemCount: 50,
                  itemExtent: 50,
                  itemBuilder: (_, _) => const SizedBox(),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        controller.position.physics.applyBoundaryConditions(
          controller.position,
          -20,
        ),
        -20,
      );
      expect(find.byType(StretchingOverscrollIndicator), findsOneWidget);
      rebuild(() => reduce = true);
      await tester.pumpAndSettle();
      expect(
        controller.position.physics.applyBoundaryConditions(
          controller.position,
          -20,
        ),
        -20,
      );
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      rebuild(() {
        reduce = false;
        explicit = const NeverScrollableScrollPhysics();
      });
      await tester.pumpAndSettle();
      expect(controller.position.physics.allowUserScrolling, isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}
