# Бюджет месяца

```widget
type: card
share: wallet
title: "Бюджет"
state: {budget: 5000, minimum: 0}
collections:
  expenses:
    fields:
      category: {type: select, label: "Категория", options: ["Еда", "Дом"]}
      amount: {type: number, label: "Сумма", min: 0.01}
    items: []
views:
  selected:
    collection: expenses
    filters: [{field: amount, op: gte, bind: minimum}]
    sort: {field: amount, order: desc}
computed:
  spent: "sum(expenses, amount)"
  left: "budget - spent"
children:
  - {type: input, label: "Лимит", bind: budget, min: 1}
  - {type: text, value: "Потрачено ${spent} ₽ · Остаток ${left} ₽"}
```

## Покупки

```widget
type: card
use: wallet
title: "Новый расход"
state: {}
children:
  - {type: form, label: "Добавить покупку", collection: expenses}
  - {type: input, label: "Показывать суммы от", bind: minimum, min: 0}
  - {type: text, value: "Лимит превышен", visibleWhen: "left < 0"}
```

## Разбор расходов

```widget
type: card
use: wallet
title: "Выбрано ${count(selected)} из ${count(expenses)}"
state: {details: true}
computed:
  subtotal: "sum(selected, amount)"
children:
  - type: chart
    kind: bar
    label: "По категориям · ${subtotal} ₽"
    collection: selected
    groupBy: category
    aggregate: sum
    field: amount
  - {type: checkbox, label: "Показать записи", bind: details}
  - {type: list, collection: selected, visibleWhen: "details"}
```
