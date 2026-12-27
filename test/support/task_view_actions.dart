import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:life_os/features/tasks/presentation/components/task_view_picker.dart';

Future<void> expandTaskViews(WidgetTester tester) async {
  final buttons = find.descendant(
    of: find.byType(TaskViewPicker),
    matching: find.byType(IconButton),
  );
  if (buttons.evaluate().length == 1) {
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
  }
}
