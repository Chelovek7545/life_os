import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/markdown_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/note_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_record_editor.dart';

import 'markdown_widget_test.dart' show openNote, source, tap;

Finder field(String name) => find.byKey(ValueKey('widget-field-$name'));
Finder dialogAction(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));
Future<void> save(WidgetTester tester) =>
    tap(tester, dialogAction('Применить'));

const data = r'''type: card
title: "${name}"
state: {name: "Demo"}
collections:
  entries:
    fields:
      text: {type: text, label: Text}
      amount: {type: number, label: Amount, min: 0}
    items:
      - {text: A, amount: 1.5}
      - {text: B, amount: 2.5}
  others:
    fields:
      done: {type: checkbox, label: Done}
    items: []
computed: {total: "sum(entries, amount)"}
children:
  - {type: text, value: "${count(entries)} · ${total} · ${avg(entries, amount)}"}
  - {type: input, bind: name, label: Name}
  - {type: form, collection: entries, label: New}
  - {type: list, collection: entries}''';

void main() {
  test('an unindented list at capacity allows deletion but no new records', () {
    final yaml = data.replaceFirst(
      '      - {text: A, amount: 1.5}\n      - {text: B, amount: 2.5}',
      List.filled(100, '    - {text: A, amount: 1}').join('\n'),
    );
    final table =
        (NoteWidget.parse(yaml).children.last as NoteEntries).collection;
    expect(
      () => table.change(record: table.items.first),
      throwsFormatException,
    );
    final edit = table.change(index: 0);
    final next = yaml.replaceRange(
      edit.offset,
      edit.offset + edit.before.length,
      edit.after,
    );
    expect(
      (NoteWidget.parse(next).children.first as NoteLabel).text,
      '99 · 99 · 1',
    );
  });

  test('the expense example in AI.md computes the documented totals', () {
    final guide = File(
      'docs/widgets/AI.md',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    var yaml = guide.split('```yaml\n')[1].split('\n```').first;
    var card = NoteWidget.parse(yaml);
    expect(card.title, 'Расходы · 0');
    expect(
      card.children.whereType<NoteLabel>().single.text,
      'Потрачено 0 · Остаток 5000',
    );
    for (final amount in [120.5, 79.5]) {
      final edit = card.children.whereType<NoteForm>().single.collection.change(
        record: {'title': 'Кофе', 'amount': amount, 'category': 'Еда'},
      );
      yaml = yaml.replaceRange(
        edit.offset,
        edit.offset + edit.before.length,
        edit.after,
      );
      card = NoteWidget.parse(yaml);
    }
    expect(card.title, 'Расходы · 2');
    expect(card.children.whereType<NoteLabel>().map((label) => label.text), [
      'Потрачено 200 · Остаток 4800',
      'Средняя покупка 100',
    ]);
    final threshold = card.children.whereType<NoteInput>().last.edit(100)!;
    final filtered = NoteWidget.parse(
      yaml.replaceRange(
        threshold.offset,
        threshold.offset + threshold.before.length,
        threshold.after,
      ),
    );
    expect(
      filtered.children.whereType<NoteLabel>().first.text,
      'Потрачено 200 · Остаток 4800',
    );
    final chart = filtered.children.whereType<NoteChart>().single;
    expect(chart.kind, NoteChartKind.donut);
    expect(chart.label, 'По категориям · 120.5 ₽');
    expect(chart.points.single, (key: 'Еда', value: 120.5));
    expect((filtered.children.last as NoteEntries).view.rows(), [0]);
  });

  test('editing block-style rows preserves comments after the list', () {
    final yaml = data.replaceFirst(
      '      - {text: B, amount: 2.5}',
      '      - text: B\n        amount: 2.5\n  # Other data',
    );
    final table =
        (NoteWidget.parse(yaml).children.last as NoteEntries).collection;
    final edit = table.change(index: 1);
    final next = yaml.replaceRange(
      edit.offset,
      edit.offset + edit.before.length,
      edit.after,
    );
    expect(next, contains('\n  # Other data\n  others:'));
    expect(
      (NoteWidget.parse(next).children.first as NoteLabel).text,
      '1 · 1.5 · 1.5',
    );
  });

  testWidgets(
    'a failed calculation keeps the draft and the form open for correction',
    (tester) async {
      final yaml = data.replaceFirst(
        'sum(entries, amount)',
        '10 / (sum(entries, amount) - 5)',
      );
      await openNote(tester, '```widget\n$yaml\n```');
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      final original = source(tester).text;
      await tap(tester, find.text('New'));
      await tester.enterText(field('text'), 'C');
      await tester.enterText(field('amount'), '1');
      await save(tester);
      expect(source(tester).text, original);
      expect(find.textContaining('/ 0'), findsOneWidget);
      await tester.enterText(field('amount'), '2');
      await save(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Text · C'), findsOneWidget);
      expect(find.text('3 · 10 · 2'), findsOneWidget);
    },
  );

  test(
    'multiline items edit preserves CRLF, another collection, formulas and surrounding text',
    () {
      final parsed = NoteWidget.parse(data);
      expect((parsed.children.first as NoteLabel).text, '2 · 4 · 2');
      final table = (parsed.children.last as NoteEntries).collection;
      const tricky = r'''😀 "text" # : [1] ${total} ```''';
      final edit = table.change(
        index: 0,
        record: {'text': tricky, 'amount': 5},
      );
      final body = 'A\n```widget\n$data\n```\nAfter'.replaceAll('\n', '\r\n');
      final original = TextEditingValue(
        text: '---\r\ntags: []\r\n---\r\n$body',
      );
      final updated = applyNoteWidgetEdit(original, body, 1, data, edit);
      expect(updated.text, startsWith('---\r\ntags: []\r\n---\r\nA\r\n'));
      expect(updated.text, endsWith('\r\n```\r\nAfter'));
      expect(updated.text, contains('  others:\r\n    fields:'));
      final yaml = updated.text
          .split('```widget\r\n')
          .last
          .split('\r\n```')
          .first
          .replaceAll('\r\n', '\n');
      final after = NoteWidget.parse(yaml);
      expect((after.children.first as NoteLabel).text, '2 · 7.5 · 3.75');
      expect(
        (after.children.last as NoteEntries).collection.items.first['text'],
        tricky,
      );
      expect(
        applyNoteWidgetEdit(updated, updated.text, 4, data, edit),
        same(updated),
      );
    },
  );

  test(
    'rejects invalid schemas, rows, read-only targets and aggregate calls',
    () {
      for (final invalid in [
        data.replaceFirst('amount: 1.5', 'amount: -5'),
        data.replaceFirst('text: A', 'unknown: A'),
        data.replaceFirst('text: A', 'text: 1'),
        data.replaceFirst('type: number', 'type: html'),
        data.replaceFirst('min: 0', 'min: 10, max: 1'),
        data.replaceFirst(
          'type: text, label: Text',
          'type: select, label: Text, options: [A, A]',
        ),
        data.replaceFirst('sum(entries, amount)', 'sum(entries, text)'),
        data.replaceFirst('sum(entries, amount)', 'avg(others, nope)'),
        data.replaceFirst('count(entries)', 'count(missing)'),
        data.replaceFirst('collection: entries', 'collection: unknown'),
        data.replaceFirst('bind: name', 'bind: total'),
        data.replaceFirst('  others:', '  name:'),
      ]) {
        expect(
          () => NoteWidget.parse(invalid),
          throwsFormatException,
          reason: invalid,
        );
      }
    },
  );

  testWidgets(
    'expense template validates and records decimals, editing, deletion, undo and save',
    (tester) async {
      String? saved;
      await openNote(tester, '', save: (text) => saved = text);
      await tap(tester, find.byKey(const ValueKey('note-format-widget')));
      await tap(tester, find.text('Журнал расходов'));
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      expect(find.text('Пока нет записей'), findsOneWidget);
      final original = source(tester).text;
      await tap(tester, find.text('Добавить расход'));
      await save(tester);
      expect(find.text('Заполните поле'), findsNWidgets(3));
      await tester.enterText(field('title'), 'Кофе');
      await tester.enterText(field('amount'), '0');
      await tap(tester, field('category'));
      await tap(tester, find.text('Еда').last);
      await save(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(source(tester).text, original);
      await tester.enterText(field('amount'), '120,50');
      await save(tester);
      expect(find.text('Потрачено 120.5 · Остаток 4879.5'), findsOneWidget);
      expect(find.text('Категория · Еда'), findsOneWidget);
      final first = source(tester).text;
      await tap(tester, find.byIcon(Icons.edit_outlined).last);
      await tester.enterText(field('amount'), '140');
      await save(tester);
      expect(find.text('Сумма · 140'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      expect(source(tester).text, first);
      await tap(tester, find.byIcon(Icons.delete_outline).last);
      await tap(tester, dialogAction('Отмена'));
      expect(source(tester).text, first);
      await tap(tester, find.byIcon(Icons.delete_outline).last);
      await tap(tester, dialogAction('Удалить'));
      expect(source(tester).text, original);
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      await tap(tester, find.byKey(const ValueKey('resource-note-save')));
      expect(saved, first);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow reading log edits scalar fields, checks date and stores optional text and checkbox',
    (tester) async {
      final yaml = File(
        'docs/widgets/reading_log.widget',
      ).readAsStringSync().trimRight();
      String? saved;
      await openNote(
        tester,
        '```widget\n$yaml\n```',
        width: 360,
        save: (text) => saved = text,
      );
      await tap(tester, find.widgetWithText(TextButton, 'Предпросмотр'));
      await tap(tester, find.text('Моя книга'));
      await tester.enterText(field('book'), r'Книга "A" ${goal}');
      await save(tester);
      expect(find.text(r'Дневник · Книга "A" ${goal}'), findsOneWidget);
      await tap(tester, find.text('320'));
      await tester.enterText(field('goal'), '100');
      await save(tester);
      await tap(tester, find.text('Записать чтение'));
      await tester.enterText(field('day'), '2025-02-29');
      await tester.enterText(field('pages'), '20');
      await save(tester);
      expect(find.text('Введите дату в формате ГГГГ-ММ-ДД'), findsOneWidget);
      await tester.enterText(field('day'), '2024-02-29');
      await tap(tester, field('shared'));
      await save(tester);
      expect(find.text('Прочитано 20 из 100'), findsOneWidget);
      expect(find.text('Сеансов — 1 · В среднем 20 стр.'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('resource-note-save')));
      expect(saved, contains('"shared":true'));
      expect(saved, contains('"note":""'));
      expect(saved, contains('"day":"2024-02-29"'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('read-only notes display records without enabled controls', (
    tester,
  ) async {
    await openNote(tester, '```widget\n$data\n```', writable: false);
    expect(find.text('Text · A'), findsOneWidget);
    expect(
      tester.widget<WidgetInputField>(find.byType(WidgetInputField)).commit,
      isNull,
    );
    expect(
      tester.widget<WidgetFormButton>(find.byType(WidgetFormButton)).commit,
      isNull,
    );
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });
}
