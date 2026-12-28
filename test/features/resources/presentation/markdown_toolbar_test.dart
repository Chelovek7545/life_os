import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/note_properties_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';

Widget editor(String text, {bool editing = true, bool writable = true}) =>
    MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: MarkdownNoteEditor(
          title: 'Note',
          path: '/Notes/Note.md',
          initialContent: text,
          startEditing: editing,
          onSave: writable ? (_, _) async {} : null,
        ),
      ),
    );

TextEditingController source(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('resource-note-body')))
    .controller!;

Future<void> action(WidgetTester tester, String name) async {
  final finder = find.byKey(ValueKey('note-format-$name'));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'toolbar formats selection, supports keyboard undo and keeps history across modes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const text = '---\ntags: [Pulse]\n---\nAlpha Beta';
      await tester.pumpWidget(editor(text));
      await tester.pumpAndSettle();
      final controller = source(tester);
      final start = text.indexOf('Beta');
      controller.selection = TextSelection(
        baseOffset: start,
        extentOffset: start + 4,
      );
      await tester.pump();
      await action(tester, 'bold');
      expect(controller.text, text.replaceFirst('Beta', '**Beta**'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, text);
      await action(tester, 'redo');
      expect(controller.text, contains('**Beta**'));
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('note-formatting-toolbar')),
        findsNothing,
      );
      expect(
        tester
            .widget<Markdown>(
              find.byWidgetPredicate((widget) => widget is Markdown),
            )
            .data,
        'Alpha **Beta**',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
      await tester.pumpAndSettle();
      await action(tester, 'undo');
      expect(controller.text, text);
      await action(tester, 'redo');
      expect(controller.text, contains('**Beta**'));
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'split view keeps its toolbar on the left and editable properties on the right',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const text = '---\ntags: [Pulse]\n---\nAlpha Beta';
      await tester.pumpWidget(editor(text));
      await tester.pumpAndSettle();
      final pane = find.byKey(const ValueKey('note-preview-pane'));
      await tester.tap(find.widgetWithText(TextButton, 'Две панели'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('note-formatting-toolbar')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: pane,
          matching: find.byKey(const ValueKey('note-formatting-toolbar')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: pane, matching: find.byType(NotePropertiesPanel)),
        findsOneWidget,
      );
      final controller = source(tester);
      await tester.tap(find.byKey(const ValueKey('note-tag-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-tag-input')),
        'Notes',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(controller.text, contains('Notes'));
      await action(tester, 'undo');
      expect(controller.text, text);
      await tester.tap(find.byKey(const ValueKey('note-properties-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsNothing);
      expect(source(tester).text, text);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'heading, list and table commands edit the body and leave YAML intact',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const yaml = '---\ntags: [Pulse]\n---\n';
      await tester.pumpWidget(editor('${yaml}Title\nNext'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
      await tester.pumpAndSettle();
      final controller = source(tester);
      controller.selection = const TextSelection.collapsed(offset: 4);
      await action(tester, 'bold');
      expect(controller.text, '${yaml}Title\nNext');
      expect(find.textContaining('основного текста'), findsOneWidget);
      controller.selection = TextSelection.collapsed(offset: yaml.length + 5);
      final dropdown = find.byKey(const ValueKey('note-format-text'));
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Заголовок 2'));
      await tester.pumpAndSettle();
      expect(controller.text, '$yaml## Title\nNext');
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
      await action(tester, 'taskList');
      expect(controller.text, '$yaml## Title\n- [ ] Next');
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
      await action(tester, 'table');
      expect(controller.text.startsWith(yaml), isTrue);
      expect(controller.text, contains('| Столбец 1 | Столбец 2 |'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('source selection formats an encoded entity as a whole', (
    tester,
  ) async {
    await tester.pumpWidget(editor('&amp;'));
    await tester.pumpAndSettle();
    source(tester).selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 5,
    );
    await action(tester, 'bold');
    expect(source(tester).text, '**&amp;**');
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Markdown>(
            find.byWidgetPredicate((widget) => widget is Markdown),
          )
          .data,
      '**&amp;**',
    );
    expect(find.byKey(const ValueKey('note-formatting-toolbar')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('link dialog inserts a link and can be cancelled', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(editor('Pulse'));
    await tester.pumpAndSettle();
    final controller = source(tester);
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await action(tester, 'link');
    await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Введите адрес ссылки или путь к файлу'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('note-link-address')),
      'https://example.com/a(b).png',
    );
    await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
    await tester.pumpAndSettle();
    expect(controller.text, '[Pulse](https://example.com/a%28b%29.png)');
    final saved = controller.text;
    await action(tester, 'link');
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(controller.text, saved);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'empty front matter survives source insertion after leaving mobile Preview',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        editor('---\ntags: [Pulse]\n---', editing: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('note-properties-toggle'));
      final pane = find.byKey(const ValueKey('note-preview-pane'));
      expect(
        find.byKey(const ValueKey('note-formatting-toolbar')),
        findsNothing,
      );
      expect(
        tester.getRect(pane).right - tester.getRect(toggle).right,
        lessThanOrEqualTo(8),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
      await tester.pumpAndSettle();
      source(tester).selection = TextSelection.collapsed(
        offset: source(tester).text.length,
      );
      await action(tester, 'bulletList');
      expect(source(tester).text, '---\ntags: [Pulse]\n---\n- ');
      expect(toggle, findsOneWidget);
      expect(find.byType(NotePropertiesPanel), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('read-only Preview keeps only the properties control', (
    tester,
  ) async {
    await tester.pumpWidget(editor('Read only', writable: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note-formatting-toolbar')), findsNothing);
    expect(find.byKey(const ValueKey('resource-note-body')), findsNothing);
    final toggle = find.byKey(const ValueKey('note-properties-toggle'));
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(NotePropertiesPanel), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
