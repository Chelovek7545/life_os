import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/markdown_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/note_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_templates.dart';
import 'package:life_os/l10n/app_localizations.dart';

import 'markdown_widget_test.dart' show openNote, source, tap;
import 'widget_collections_test.dart' show field, save;

const provider = r'''type: card
share: stats
title: "Shared ${n}"
state: {n: 2, checked: false}
computed: {doubled: "n * 2"}
children:
  - {type: button, label: Zero, action: {set: n, value: 0}}''';

const consumer = r'''type: card
use: stats
title: "Derived ${doubled}"
state: {step: 1}
children:
  - {type: button, label: Add, action: {increment: n, by: "step"}}
  - {type: checkbox, label: Toggle, bind: checked}
  - {type: button, label: Local, action: {increment: step, by: 1}}''';

String block(String yaml) => '```widget\n$yaml\n```';

void main() {
  final budget = File(
    'docs/widgets/shared_budget.md',
  ).readAsStringSync().replaceAll('\r\n', '\n');

  test(
    'the complete Markdown example in AI.md matches the tested budget page',
    () {
      final guide = File(
        'docs/widgets/AI.md',
      ).readAsStringSync().replaceAll('\r\n', '\n');
      final example = guide.split('````markdown\n').last.split('\n````').first;
      expect(example, budget.trimRight());
      final doc = NoteWidgetSyntax.documentFor(example);
      expect(doc.blocks, hasLength(3));
      for (final line in doc.blocks.keys) {
        expect(doc.model(line).children, isNotEmpty);
      }
    },
  );

  test(
    'forward references, multi-source values, scope, isolated errors and collisions',
    () {
      const extra = '''type: card
share: settings
title: Setup
state: {factor: 3}
children: [{type: text, value: Settings}]''';
      final multi = consumer
          .replaceFirst('use: stats', 'use: [stats, settings]')
          .replaceFirst('doubled', 'doubled * factor');
      final doc = NoteWidgetDocument({0: multi, 4: provider, 8: extra});
      expect(doc.model(0).title, 'Derived 12');
      final controls = doc.model(0).children;
      expect((controls.first as NoteButton).edit!.line, 4);
      expect((controls[1] as NoteCheck).edit!.line, 4);
      expect((controls.last as NoteButton).edit!.line, 0);
      expect(
        () => NoteWidgetDocument({0: consumer}).model(0),
        throwsFormatException,
      );
      final duplicate = NoteWidgetDocument({
        0: provider,
        1: provider,
        2: consumer,
        3: extra,
      });
      for (final line in [0, 1, 2]) {
        expect(() => duplicate.model(line), throwsFormatException);
      }
      expect(duplicate.model(3).title, 'Setup');
      for (final bad in [
        consumer.replaceFirst('step: 1', 'step: 1, n: 1'),
        consumer.replaceFirst('step: 1', 'step: 1, doubled: 1'),
        consumer.replaceFirst('increment: n', 'increment: doubled'),
        consumer.replaceFirst('use: stats', 'use: [stats, stats]'),
        consumer.replaceFirst('use: stats', 'use: []'),
        consumer.replaceFirst('use: stats', 'share: other\nuse: stats'),
        consumer.replaceFirst('use: stats', 'use: [stats, settings]'),
      ]) {
        final invalid = NoteWidgetDocument({
          0: bad,
          1: provider,
          2: extra.replaceFirst('factor', 'n'),
        });
        expect(() => invalid.model(0), throwsFormatException, reason: bad);
        expect(invalid.model(1).title, 'Shared 2');
      }
    },
  );

  test('Markdown ignores literals, malformed neighbors and unclosed fences', () {
    final text =
        '````md\n${block(provider)}\n````\n\n${block('bad: [')}\n\n${block(consumer)}\n\n${block(provider)}\n\n```widget\n$provider';
    final doc = NoteWidgetSyntax.documentFor(text);
    expect(doc.blocks, hasLength(3));
    expect(doc.model(doc.blocks.keys.elementAt(1)).title, 'Derived 4');
    expect(() => doc.validateAddition(provider), throwsFormatException);
    expect(() => doc.validateAddition(consumer), returnsNormally);
  });

  test('second insertion in either language uses a fresh source', () async {
    for (final locale in [const Locale('ru'), const Locale('en')]) {
      final labels = await AppLocalizations.delegate.load(locale);
      final one = linkedWidgetsTemplate(labels, '');
      final two = linkedWidgetsTemplate(labels, one);
      final doc = NoteWidgetSyntax.documentFor('$one\n\n$two');
      expect(doc.blocks, hasLength(6));
      for (final line in doc.blocks.keys) {
        expect(doc.model(line).children, isNotEmpty);
      }
      expect(doc.sharedName(0), 'reading');
      expect(doc.links(doc.blocks.keys.last), ['reading2']);
    }
  });

  testWidgets('edits update only the owner across prose and undo restores it', (
    tester,
  ) async {
    final text = '${block(consumer)}\n\nOutside\n\n${block(provider)}';
    String? saved;
    await openNote(tester, text, save: (value) => saved = value);
    await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
    expect(find.text('Derived 4'), findsOneWidget);
    await tap(tester, find.text('Add'));
    expect(source(tester).text, text.replaceFirst('n: 2', 'n: 3'));
    expect(find.text('Shared 3'), findsOneWidget);
    expect(find.text('Derived 6'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('note-format-undo')));
    expect(source(tester).text, text);
    await tap(tester, find.byKey(const ValueKey('note-format-redo')));
    await tap(tester, find.text('Toggle'));
    await tap(tester, find.text('Local'));
    await tap(tester, find.byKey(const ValueKey('resource-note-save')));
    expect(
      saved,
      text
          .replaceFirst('n: 2', 'n: 3')
          .replaceFirst('checked: false', 'checked: true')
          .replaceFirst('step: 1', 'step: 2'),
    );
  });

  testWidgets(
    'a dependent calculation blocks an invalid edit, unrelated errors do not',
    (tester) async {
      final guarded = consumer.replaceFirst('doubled', '10 / n');
      final text =
          '${block(provider)}\n\n${block(guarded)}\n\n${block('type: card\nuse: stats')}';
      await openNote(tester, text);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      await tap(tester, find.text('Zero'));
      expect(source(tester).text, text);
      expect(find.textContaining('/ 0'), findsOneWidget);
      await tap(tester, find.text('Add'));
      expect(find.text('Shared 3'), findsOneWidget);
    },
  );

  testWidgets(
    'linked toolbar template writes shared input, form and chart data once',
    (tester) async {
      await openNote(tester, '');
      await tap(tester, find.byKey(const ValueKey('note-format-widget')));
      await tap(tester, find.text('Связанные виджеты'));
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      expect(find.text('Общие данные · reading'), findsNWidgets(2));
      await tap(tester, find.text('320'));
      await tester.enterText(field('goal'), '200');
      await save(tester);
      expect(find.text('Прочитано 0 / 200'), findsOneWidget);
      await tap(tester, find.text('Записать чтение'));
      await tester.enterText(field('day'), '2026-03-01');
      await tester.enterText(field('pages'), '30');
      await save(tester);
      expect(find.text('Прочитано 30 / 200'), findsOneWidget);
      expect(find.text('Осталось страниц · 170'), findsOneWidget);
      expect(find.text('2026-03-01 · 30'), findsOneWidget);
      expect('2026-03-01'.allMatches(source(tester).text), hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'budget page binds a shared view to a separate form, chart and editable list',
    (tester) async {
      await openNote(tester, budget);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      await tap(tester, find.text('Добавить покупку'));
      await tap(tester, field('category'));
      await tap(tester, find.text('Еда').last);
      await tester.enterText(field('amount'), '120');
      await save(tester);
      expect(find.text('Потрачено 120 ₽ · Остаток 4880 ₽'), findsOneWidget);
      expect(find.text('По категориям · 120 ₽'), findsOneWidget);
      await tap(tester, find.text('0'));
      await tester.enterText(field('minimum'), '200');
      await save(tester);
      expect(find.text('Выбрано 0 из 1'), findsOneWidget);
      expect(find.text('По категориям · 0 ₽'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      await tap(tester, find.byIcon(Icons.edit_outlined).last);
      await tester.enterText(field('amount'), '5100');
      await save(tester);
      expect(find.text('Лимит превышен'), findsOneWidget);
      expect(find.text('По категориям · 5100 ₽'), findsOneWidget);
      await tap(tester, find.byIcon(Icons.delete_outline).last);
      await tap(tester, find.text('Удалить'));
      expect(source(tester).text, budget);
      expect(find.text('Выбрано 0 из 0'), findsOneWidget);
    },
  );

  testWidgets(
    'linked export contains only its own YAML and validates the receiving note',
    (tester) async {
      const channel = MethodChannel('pulse/graph_folder_picker');
      final messenger = tester.binding.defaultBinaryMessenger;
      MethodCall? call;
      messenger.setMockMethodCallHandler(channel, (request) async {
        call = request;
        return 'linked.widget';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openNote(
        tester,
        '${block(provider)}\n\n${block(consumer)}',
        writable: false,
        width: 360,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
            .onPressed,
        isNull,
      );
      await tap(tester, find.byIcon(Icons.more_horiz).last);
      await tap(
        tester,
        find.text('Сохранить .widget со ссылками на источники'),
      );
      final bytes = (call!.arguments as Map)['bytes'] as Uint8List;
      expect(utf8.decode(bytes), consumer);
      final file = XFile.fromData(bytes, path: 'linked.widget');
      await expectLater(readWidgetTemplate(file), throwsFormatException);
      expect(
        await readWidgetTemplate(
          file,
          document: NoteWidgetDocument({0: provider}),
        ),
        consumer,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
