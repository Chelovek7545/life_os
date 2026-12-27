import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:life_os/l10n/app_localizations.dart';

import 'note_widget.dart';

String counterTemplate(AppLocalizations labels) =>
    '''type: counter
title: ${labels.noteWidgetCounter}
value: 0
step: 1
target: 10''';

String waterTemplate(AppLocalizations labels) {
  final ru = labels.localeName.startsWith('ru');
  final ml = ru ? 'мл' : 'ml';
  return '''type: card
title: ${labels.noteWidgetCard}
color: blue
state:
  water: 0
  goal: 2000
computed:
  remaining: "max(0, goal - water)"
  full: "remaining == 0"
children:
  - type: text
    value: "\${water} / \${goal} $ml"
  - type: progress
    bind: water
    target: "goal"
  - type: text
    visibleWhen: "!full"
    value: "${ru ? 'Осталось' : 'Remaining'} \${remaining} $ml"
  - type: text
    visibleWhen: "full"
    value: "${ru ? 'Цель достигнута' : 'Goal reached'}"
  - type: row
    children:
      - type: button
        label: "+\${full ? 250 : min(250, remaining)} $ml"
        enabledWhen: "!full"
        action: {increment: water, by: "min(250, remaining)"}
      - type: button
        label: "+500 $ml"
        enabledWhen: "remaining >= 500"
        action: {increment: water, by: 500}
      - type: button
        label: "0 $ml"
        action: {set: water, value: 0}''';
}

String expensesTemplate(AppLocalizations labels) {
  final ru = labels.localeName.startsWith('ru');
  return '''type: card
title: ${labels.noteWidgetExpenses}
color: green
state:
  budget: 5000
  minimum: 0
collections:
  expenses:
    fields:
      title: {type: text, label: "${ru ? 'Покупка' : 'Purchase'}"}
      amount: {type: number, label: "${ru ? 'Сумма' : 'Amount'}", min: 0.01}
      category:
        type: select
        label: "${ru ? 'Категория' : 'Category'}"
        options: ${ru ? '[Еда, Транспорт, Другое]' : '[Food, Transport, Other]'}
    items: []
views:
  selected:
    collection: expenses
    filters:
      - {field: amount, op: gte, bind: minimum}
computed:
  spent: "sum(expenses, amount)"
  left: "budget - spent"
children:
  - type: input
    label: "${ru ? 'Бюджет' : 'Budget'}"
    bind: budget
    min: 1
  - type: text
    value: "${ru ? 'Потрачено' : 'Spent'} \${spent} · ${ru ? 'Остаток' : 'Left'} \${left}"
  - type: progress
    bind: spent
    target: "budget"
  - type: form
    label: "${ru ? 'Добавить расход' : 'Add expense'}"
    collection: expenses
  - type: input
    label: "${ru ? 'Показать расходы от' : 'Show expenses from'}"
    bind: minimum
    min: 0
    visibleWhen: "count(expenses) > 0 || minimum > 0"
  - type: text
    value: "${ru ? 'Записей' : 'Entries'} — \${count(selected)} · ${ru ? 'Сумма' : 'Total'} — \${sum(selected, amount)}"
    visibleWhen: "count(expenses) > 0"
  - type: chart
    kind: donut
    label: "${ru ? 'По категориям' : 'By category'}"
    collection: selected
    groupBy: category
    aggregate: sum
    field: amount
    visibleWhen: "count(selected) > 0"
  - type: list
    collection: selected''';
}

String linkedWidgetsTemplate(AppLocalizations labels, String source) {
  final ru = labels.localeName.startsWith('ru');
  final used = RegExp(
    r'reading[0-9]*',
  ).allMatches(source).map((m) => m[0]!).toSet();
  var name = 'reading';
  for (var n = 2; used.contains(name); n++) {
    name = 'reading$n';
  }
  return '''```widget
type: card
share: $name
title: "${ru ? 'Чтение' : 'Reading'} · \${book}"
color: purple
state:
  book: "${ru ? 'Моя книга' : 'My book'}"
  goal: 320
collections:
  sessions:
    fields:
      day: {type: date, label: "${ru ? 'Дата' : 'Date'}"}
      pages: {type: integer, label: "${ru ? 'Страниц' : 'Pages'}", min: 1}
    items: []
computed:
  total: "sum(sessions, pages)"
  left: "max(0, goal - total)"
children:
  - {type: input, label: "${ru ? 'Название книги' : 'Book title'}", bind: book}
  - {type: text, value: "${ru ? 'Прочитано' : 'Read'} \${total} / \${goal}"}
  - {type: progress, bind: total, target: "goal"}
```

```widget
type: card
use: $name
title: "${ru ? 'Запись в дневник' : 'Log a session'}"
state: {}
children:
  - {type: input, label: "${ru ? 'Всего страниц' : 'Total pages'}", bind: goal, min: 1}
  - {type: form, label: "${ru ? 'Записать чтение' : 'Add reading'}", collection: sessions}
  - {type: text, value: "${ru ? 'Осталось страниц' : 'Pages left'} · \${left}"}
```

```widget
type: card
use: $name
title: "${ru ? 'История' : 'History'} · \${book}"
color: blue
state: {}
children:
  - type: chart
    kind: line
    label: "${ru ? 'Страниц по дням' : 'Pages by day'}"
    collection: sessions
    groupBy: day
    aggregate: sum
    field: pages
    visibleWhen: "count(sessions) > 0"
  - {type: list, collection: sessions}
```''';
}

Future<String> readWidgetTemplate(
  XFile file, {
  NoteWidgetDocument? document,
}) async {
  if (!file.name.toLowerCase().endsWith('.widget')) {
    throw const FormatException('.widget');
  }
  if (await file.length() > NoteWidget.maxLength * 4) {
    throw const FormatException('> 64 KiB');
  }
  final text = utf8
      .decode(await file.readAsBytes())
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .trimRight();
  if (document == null) {
    NoteWidget.parse(text);
  } else {
    document.validateAddition(text);
  }
  return text;
}
