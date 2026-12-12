import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/graph_task_progress.dart';
import 'package:life_os/l10n/app_localizations.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('progress paints the completed half in $direction', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Directionality(
            textDirection: direction,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: const SizedBox(
                  width: 200,
                  child: GraphTaskProgress(
                    progress: (completed: 1, total: 2),
                    color: Colors.blue,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.semantics.byValue('50%'), findsOne);
      final bar = find.descendant(
        of: find.byType(GraphTaskProgress),
        matching: find.byType(CustomPaint),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final rect = tester.getRect(bar);
      final filled = Offset(
        direction == TextDirection.ltr ? rect.left + 10 : rect.right - 10,
        rect.center.dy,
      );
      final empty = Offset(
        direction == TextDirection.ltr ? rect.right - 10 : rect.left + 10,
        rect.center.dy,
      );
      final pixels = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int pixel(Offset global) {
            final point = boundary.globalToLocal(global);
            return bytes.getUint32(
              (point.dy.floor() * image.width + point.dx.floor()) * 4,
            );
          }

          return (pixel(filled), pixel(empty));
        } finally {
          image.dispose();
        }
      }))!;
      expect(pixels.$1, 0x2196f3ff);
      expect(pixels.$2, isNot(pixels.$1));
      expect(tester.takeException(), isNull);
    });
  }
}
