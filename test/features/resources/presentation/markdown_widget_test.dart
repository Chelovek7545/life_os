import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/note_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_templates.dart';
import 'package:life_os/l10n/app_localizations.dart';

const counter =
    '```widget\ntype: counter\ntitle: Книги\nvalue: 9 # keep\ntarget: 30\n```';

Future<void> openNote(
  WidgetTester tester,
  String content, {
  bool writable = true,
  ValueChanged<String>? save,
  double width = 1280,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: MarkdownNoteEditor(
          embedded: true,
          title: 'Demo',
          path: 'demo.md',
          initialContent: content,
          startEditing: true,
          onSave: writable
              ? (_, text) async {
                  save?.call(text);
                }
              : null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

TextEditingController source(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('resource-note-body')))
    .controller!;

void main() {
  testWidgets(
    'a failed recalculation keeps the last working draft and controls',
    (tester) async {
      const text = r'''```widget
type: card
title: "Деление"
state: {n: 2}
computed: {ratio: "10 / n"}
children:
  - {type: text, value: "Ответ ${ratio}"}
  - {type: button, label: "Обнулить", action: {set: n, value: 0}}
  - {type: button, label: "Удвоить", action: {set: n, value: "n * 2"}}
```''';
      await openNote(tester, text);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      await tap(tester, find.text('Обнулить'));
      expect(find.textContaining('computed.ratio'), findsOneWidget);
      expect(source(tester).text, text);
      expect(find.text('Ответ 5'), findsOneWidget);
      await tap(tester, find.text('Удвоить'));
      expect(find.text('Ответ 2.5'), findsOneWidget);
      expect(source(tester).text, text.replaceFirst('n: 2', 'n: 4'));
    },
  );

  test('reading example in the AI guide matches its stated boundary cases', () {
    final guide = File(
      'docs/widgets/AI.md',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    final yaml = guide.split('```yaml\n').last.split('\n```').first;
    NoteWidget at(int page) =>
        NoteWidget.parse(yaml.replaceFirst('pages: 0', 'pages: $page'));
    expect(at(21).title, 'Чтение · 7%');
    expect(at(21).children.whereType<NoteLabel>().last.text, contains('299'));
    final last = at(319).children.whereType<NoteRow>().single;
    expect((last.children.single as NoteButton).label, '+1');
    expect(at(320).children.whereType<NoteRow>(), isEmpty);
    expect(at(320).children.whereType<NoteCheck>().single.edit, isNotNull);
  });

  testWidgets(
    'savings formulas follow edits, undo and save without replacing expressions',
    (tester) async {
      final yaml = await tester.runAsync(
        () => readWidgetTemplate(XFile('docs/widgets/savings.widget')),
      );
      final original = '```widget\n$yaml\n```';
      String? saved;
      await openNote(tester, original, save: (value) => saved = value);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      expect(find.text('Копилка · 0%'), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile))
            .onChanged,
        isNull,
      );
      await tap(tester, find.text('+500 ₽'));
      expect(find.text('Копилка · 42%'), findsOneWidget);
      expect(find.text('Осталось 700 ₽'), findsOneWidget);
      await tap(tester, find.text('+500 ₽'));
      await tap(tester, find.text('+200 ₽'));
      expect(find.text('Цель достигнута'), findsOneWidget);
      expect(find.text('Внести остаток'), findsNothing);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        1,
      );
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      expect(find.text('Осталось 200 ₽'), findsOneWidget);
      await tap(tester, find.text('Внести остаток'));
      await tap(tester, find.text('Отметить оплату'));
      expect(find.text('Покупка оплачена'), findsOneWidget);
      expect(find.text('Цель достигнута'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Обнулить сумму'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, find.byKey(const ValueKey('resource-note-save')));
      expect(
        saved,
        original
            .replaceFirst('saved: 0', 'saved: 1200')
            .replaceFirst('confirmed: false', 'confirmed: true'),
      );
    },
  );

  testWidgets(
    'export includes just the chosen block with the current draft value',
    (tester) async {
      const channel = MethodChannel('pulse/graph_folder_picker');
      final messenger = tester.binding.defaultBinaryMessenger;
      MethodCall? call;
      messenger.setMockMethodCallHandler(channel, (request) async {
        call = request;
        return 'Книги.widget';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openNote(tester, 'Private notes\n\n$counter\n\nPrivate notes');
      await tap(tester, find.widgetWithText(TextButton, 'Предпросмотр'));
      await tap(tester, find.text('+1'));
      await tap(tester, find.byIcon(Icons.more_horiz).last);
      await tap(tester, find.text('Сохранить .widget с текущими значениями'));
      expect(call?.method, 'saveExport');
      final args = call!.arguments as Map;
      expect(args['name'], 'Книги.widget');
      final file = XFile.fromData(
        args['bytes'] as Uint8List,
        path: 'books.widget',
      );
      final yaml = await readWidgetTemplate(file);
      expect(yaml, contains('value: 10 # keep'));
      expect(yaml, isNot(contains('Private notes')));
      expect(NoteWidget.parse(yaml).title, 'Книги');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  test(
    'AI instructions, sample note and standalone template follow the same schema',
    () async {
      final block = RegExp(
        r'^```(?:widget|yaml)\n([\s\S]*?)\n```$',
        multiLine: true,
      );
      for (final name in ['AI.md', 'reading.md']) {
        final text = File(
          'docs/widgets/$name',
        ).readAsStringSync().replaceAll('\r\n', '\n');
        final standalone = text.split('````markdown\n').first;
        final examples = block.allMatches(standalone);
        expect(examples, hasLength(name == 'AI.md' ? 3 : 2), reason: name);
        for (final example in examples) {
          expect(NoteWidget.parse(example[1]!).children, isNotEmpty);
        }
      }
      expect(
        await readWidgetTemplate(XFile('docs/widgets/workout.widget')),
        contains('type: card'),
      );
    },
  );

  testWidgets(
    'shared workout template on a narrow phone saves checkbox and button edits',
    (tester) async {
      final yaml = File(
        'docs/widgets/workout.widget',
      ).readAsStringSync().trimRight();
      String? saved;
      await openNote(
        tester,
        '```widget\n$yaml\n```',
        width: 360,
        save: (value) => saved = value,
      );
      await tap(tester, find.widgetWithText(TextButton, 'Предпросмотр'));
      await tap(tester, find.text('Разминка'));
      await tap(tester, find.text('+1 подход'));
      expect(find.text('Сделано подходов — 1 из 4'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('resource-note-save')));
      expect(saved, contains('warmup: true'));
      expect(saved, contains('stretch: false'));
      expect(saved, contains('sets: 1'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'only tapped instance changes, preserving CRLF, front matter, comments, selection and undo',
    (tester) async {
      final text = '---\ntags: [read]\n---\n📚\n$counter\n\n$counter\nEnd'
          .replaceAll('\n', '\r\n');
      String? saved;
      await openNote(tester, text, save: (value) => saved = value);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      final controller = source(tester);
      controller.selection = TextSelection.collapsed(offset: text.length);
      await tap(tester, find.text('+1').last);
      final expected = text.replaceRange(
        text.lastIndexOf('9'),
        text.lastIndexOf('9') + 1,
        '10',
      );
      expect(controller.text, expected);
      expect(controller.selection.baseOffset, expected.length);
      expect(find.text('10 / 30'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      expect(controller.text, text);
      await tap(tester, find.byKey(const ValueKey('note-format-redo')));
      expect(controller.text, expected);
      await tap(tester, find.byKey(const ValueKey('resource-note-save')));
      expect(saved, expected);
    },
  );

  testWidgets(
    'toolbar inserts a water tracker, preview edits update progress and survive mode changes',
    (tester) async {
      await openNote(tester, '');
      await tap(tester, find.byKey(const ValueKey('note-format-widget')));
      await tap(tester, find.text('Трекер воды'));
      expect(source(tester).text, contains('```widget'));
      await tap(tester, find.widgetWithText(TextButton, 'Предпросмотр'));
      await tap(tester, find.text('+250 мл'));
      await tap(tester, find.text('+500 мл'));
      expect(find.text('750 / 2000 мл'), findsOneWidget);
      expect(find.text('Осталось 1250 мл'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .375,
      );
      await tap(tester, find.text('+500 мл'));
      await tap(tester, find.text('+500 мл'));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '+500 мл'))
            .onPressed,
        isNull,
      );
      await tap(tester, find.text('+250 мл'));
      expect(find.text('Цель достигнута'), findsOneWidget);
      await tap(tester, find.text('0 мл'));
      expect(find.text('0 / 2000 мл'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Редактирование'));
      expect(source(tester).text, contains('water: 0'));
    },
  );

  testWidgets(
    'read-only, literal fences, malformed YAML and incomplete blocks are inert',
    (tester) async {
      await openNote(
        tester,
        '````md\n$counter\n````\n\n```widget\nbad: [\n```\n\n$counter\n\n${counter.substring(0, counter.length - 3)}',
        writable: false,
        width: 360,
      );
      expect(find.textContaining('Проверьте виджет'), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '+1'))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'invalid fields, references, types, commands and overlarge payloads fail closed',
    () {
      for (final child in [
        'type: progress, bind: n, target: 0',
        'type: checkbox, bind: n, label: Done',
        r'type: text, value: "${missing}"',
        'type: button, label: Go, action: {run: anything}',
        'type: button, label: Go, action: {set: n, value: true}',
        'type: html',
      ]) {
        expect(
          () => NoteWidget.parse(
            'type: card\ntitle: Test\nstate: {n: 1}\nchildren:\n  - {$child}',
          ),
          throwsFormatException,
          reason: child,
        );
      }
      expect(() => NoteWidget.parse('x' * 16385), throwsFormatException);
    },
  );

  test(
    'file import validates UTF-8 YAML and rejects injected fences',
    () async {
      XFile file(String yaml) =>
          XFile.fromData(utf8.encode(yaml), path: 'a.widget');
      const yaml = 'type: counter\ntitle: Книги\nvalue: 0';
      expect(await readWidgetTemplate(file(yaml)), yaml);
      await expectLater(
        readWidgetTemplate(file('$yaml\n```\nother')),
        throwsFormatException,
      );
    },
  );
}
