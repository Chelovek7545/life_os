import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvas_add_dialog.dart';

void main() {
  final taskEditor = _editor('task', 'Создать задачу');
  final projectEditor = _editor('project', 'Создать проект');
  final goalEditor = _editor('goal', 'Создать цель');

  Future<void> open(
    WidgetTester tester, {
    required Size viewport,
    double textScale = 1,
    required ValueChanged<Object?> onSelect,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 68, top: 24, bottom: 24),
              child: SizedBox(
                width: 360,
                child: CanvasAddPanel(
                  editors: [taskEditor, projectEditor, goalEditor],
                  onSelected: onSelect,
                  onClose: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(1000, 720), 1.0),
    (const Size(360, 460), 1.5),
  ]) {
    testWidgets('insertion panel keeps remaining actions reachable at $size', (
      tester,
    ) async {
      Object? selected;
      await open(
        tester,
        viewport: size,
        textScale: scale,
        onSelect: (value) => selected = value,
      );
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Создать цель'), findsNothing);
      expect(find.text('Создать задачу'), findsNothing);
      expect(find.text('Создать проект'), findsNothing);
      expect(find.text('Добавить заметку'), findsNothing);
      expect(find.text('Добавить фото'), findsNothing);
      expect(find.byIcon(Icons.table_chart_outlined), findsNothing);
      expect(find.text('Добавить из списка'), findsOneWidget);
      final frame = find.text('Создать рамку');
      await tester.ensureVisible(frame);
      await tester.pumpAndSettle();
      await tester.tap(frame);
      expect(selected, CanvasAddAction.frame);
      expect(tester.takeException(), isNull);
    });
  }
}

GraphNodeEditor _editor(String kind, String label) => GraphNodeEditor(
  kind: kind,
  builder: (_, _) => const SizedBox.shrink(),
  standaloneForm: GraphStandaloneForm(
    label: label,
    builder: (_, _) => const SizedBox.shrink(),
  ),
);
