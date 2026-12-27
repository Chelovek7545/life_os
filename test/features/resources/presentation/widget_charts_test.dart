import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/note_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_chart.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_record_editor.dart';

import 'markdown_widget_test.dart' show openNote, source, tap;
import 'widget_collections_test.dart' show field, save;

void main() {
  final yaml = File(
    'docs/widgets/analytics.widget',
  ).readAsStringSync().replaceAll('\r\n', '\n').trimRight();
  final markdown = '```widget\n$yaml\n```';

  test(
    'views aggregate filtered rows and charts group independently of list order',
    () {
      final card = NoteWidget.parse(yaml);
      final charts = card.children.whereType<NoteChart>().toList();
      expect(charts[0].points, [
        (key: '2026-03-01', value: 40),
        (key: '2026-03-03', value: 25),
        (key: '2026-03-05', value: 45),
      ]);
      expect(charts[1].points.map((p) => p.value), [45, 27.5, 10]);
      expect(charts[2].points.first, (key: 'Бег', value: 2));
      expect((card.children.last as NoteEntries).view.rows(), [3, 2, 0, 1]);
      final filtered = NoteWidget.parse(
        yaml
            .replaceFirst('query: ""', 'query: "бЕ"')
            .replaceFirst('minimum: 0', 'minimum: 26'),
      );
      expect(filtered.title, 'Тренировки · 1 из 4');
      expect((filtered.children.last as NoteEntries).view.rows(), [2]);
      expect(
        filtered.children.whereType<NoteChart>().first.points.single.value,
        30,
      );
      expect(
        filtered.children.whereType<NoteLabel>().single.text,
        'Всего 30 мин · Среднее 30 мин',
      );
    },
  );

  test('date bounds, ties and empty selections', () {
    final dates = yaml
        .replaceFirst(
          'minutes, op: gte, bind: minimum',
          'day, op: lt, value: "2026-03-04"',
        )
        .replaceFirst('minutes: 25', 'minutes: 30');
    final view = (NoteWidget.parse(dates).children.last as NoteEntries).view;
    expect(view.rows(), [0, 2, 1]);
    expect(view.rows(query: 'ЙО'), [1]);
    final empty = NoteWidget.parse(
      yaml.replaceFirst('minimum: 0', 'minimum: 60'),
    );
    expect(
      empty.children.whereType<NoteChart>().every((c) => c.points.isEmpty),
      isTrue,
    );
    expect(
      empty.children.whereType<NoteLabel>().single.text,
      'Всего 0 мин · Среднее 0 мин',
    );
  });

  test(
    'a false checkbox is an active filter and exact comparisons preserve case',
    () {
      final card = NoteWidget.parse('''type: card
title: "Tasks"
state: {complete: false}
collections:
  tasks:
    fields:
      done: {type: checkbox, label: Done}
      tag: {type: text, label: Tag}
    items: [{done: false, tag: A}, {done: true, tag: A}, {done: false, tag: a}]
views:
  selected:
    collection: tasks
    filters:
      - {field: done, op: eq, bind: complete}
      - {field: tag, op: ne, value: "a"}
children:
  - {type: list, collection: selected}''');
      expect((card.children.single as NoteEntries).view.rows(), [0]);
    },
  );

  testWidgets('large legends combine the tail and bars can reveal all groups', (
    tester,
  ) async {
    final entries = List.generate(10, (i) => '{group: "G$i"}').join(', ');
    final example =
        '''type: card
title: "Group size"
state: {}
collections:
  data:
    fields:
      group: {type: text, label: Group}
    items: [$entries]
children:
  - {type: chart, collection: data, label: Entries, groupBy: group, aggregate: count, kind: donut, order: labelAsc}
  - {type: chart, collection: data, label: Bars, groupBy: group, aggregate: count, kind: bar, order: labelDesc}''';
    await openNote(
      tester,
      '```widget\n$example\n```',
      writable: false,
      width: 360,
    );
    expect(find.text('Другие группы'), findsOneWidget);
    expect(find.text('3 · 30%'), findsOneWidget);
    expect(find.text('G0'), findsOneWidget);
    await tap(tester, find.text('Показать ещё'));
    expect(find.text('G0'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  test('invalid references, criteria and metrics fail even without rows', () {
    final empty = yaml.replaceRange(
      yaml.indexOf('    items:'),
      yaml.indexOf('views:'),
      '    items: []\n',
    );
    for (final (old, next) in [
      ('bind: minimum}', 'bind: missing}'),
      ('bind: minimum}', 'bind: minimum, value: 0}'),
      ('op: gte', 'op: contains'),
      ('op: contains', 'op: lte'),
      ('field: minutes, order: desc', 'field: minutes, order: random'),
      ('field: minutes, order: desc', 'field: bogus, order: asc'),
      ('groupBy: day', 'groupBy: invalid'),
      ('aggregate: avg', 'aggregate: median'),
      ('aggregate: count', 'aggregate: count\n    field: minutes'),
      ('field: minutes\n  - type: chart', 'field: day\n  - type: chart'),
      ('kind: line', 'kind: html'),
      ('label: "Минут по дням"', 'order: wrong'),
      ('collection: sessions', 'collection: selected'),
      ('selected:', 'sessions:'),
      ('collection: sessions}', 'collection: selected}'),
    ]) {
      final invalid = empty.replaceFirst(old, next);
      expect(invalid, isNot(empty));
      expect(
        () => NoteWidget.parse(invalid),
        throwsFormatException,
        reason: next,
      );
    }
  });

  testWidgets(
    'phone shows grouped charts, point navigation, filters and no matches',
    (tester) async {
      await openNote(tester, markdown, width: 360);
      await tap(tester, find.widgetWithText(TextButton, 'Предпросмотр'));
      expect(find.byType(WidgetChart), findsNWidgets(3));
      expect(find.text('2026-03-05 · 45'), findsOneWidget);
      await tap(
        tester,
        find.descendant(
          of: find.byType(WidgetChart),
          matching: find.byIcon(Icons.chevron_left),
        ),
      );
      expect(find.text('2026-03-03 · 25'), findsOneWidget);
      expect(find.text('2 · 50%'), findsOneWidget);
      await tap(tester, find.text('0'));
      await tester.enterText(field('minimum'), '26');
      await save(tester);
      expect(find.text('Тренировки · 2 из 4'), findsOneWidget);
      expect(find.text('Всего 75 мин · Среднее 38 мин'), findsOneWidget);
      expect(find.text('1 · 50%'), findsNWidgets(2));
      await tap(tester, find.text('26'));
      await tester.enterText(field('minimum'), '60');
      await save(tester);
      expect(find.text('Нет данных'), findsNWidgets(3));
      expect(find.text('Нет совпадений'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'local sorting and search leave YAML alone and edit the correct underlying row',
    (tester) async {
      await openNote(tester, markdown);
      await tap(tester, find.widgetWithText(TextButton, 'Две панели'));
      final original = source(tester).text;
      final list = find.byType(WidgetRecordList);
      Finder inList(Finder child) => find.descendant(of: list, matching: child);
      String first() => tester
          .widget<Text>(
            inList(find.textContaining(RegExp(r'^Минут · \d+$'))).first,
          )
          .data!;
      expect(first(), 'Минут · 45');
      await tap(tester, find.byTooltip('Сортировка списка'));
      await tap(tester, find.text('Дата').last);
      expect(first(), 'Минут · 10');
      await tap(tester, find.text('Дата · По возрастанию'));
      expect(first(), 'Минут · 45');
      await tester.enterText(inList(find.byType(TextField)), 'бег');
      await tester.pumpAndSettle();
      expect(first(), 'Минут · 25');
      expect(source(tester).text, original);
      await tap(tester, inList(find.byIcon(Icons.edit_outlined)).first);
      await tester.enterText(field('minutes'), '28');
      await save(tester);
      expect(
        source(tester).text,
        contains('"day":"2026-03-03","sport":"Бег","minutes":28'),
      );
      expect(find.text('Всего 113 мин · Среднее 28 мин'), findsOneWidget);
      await tap(tester, inList(find.byIcon(Icons.delete_outline)).first);
      await tap(tester, find.text('Удалить'));
      expect(source(tester).text, isNot(contains('2026-03-03')));
      expect(source(tester).text, contains('"minutes":30'));
      await tap(tester, find.byKey(const ValueKey('note-format-undo')));
      expect(source(tester).text, contains('"minutes":28'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'negative bars render, invalid shares explain the constraint in read-only mode',
    (tester) async {
      final signed = markdown
          .replaceFirst('min: 1', 'min: -50')
          .replaceFirst('minimum: 0', 'minimum: -50')
          .replaceFirst('minutes: 45', 'minutes: -45')
          .replaceFirst(
            'aggregate: count',
            'aggregate: sum\n    field: minutes',
          );
      await openNote(tester, signed, width: 360, writable: false);
      final bars = find.byWidgetPredicate(
        (w) => w is WidgetChart && w.chart.kind == NoteChartKind.bar,
      );
      expect(
        find.descendant(of: bars, matching: find.text('-45')),
        findsOneWidget,
      );
      expect(find.textContaining('Для долей'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
