# Читаю по 20 страниц

Запиши название книги и дату начала здесь.

```widget
type: counter
title: "Прочитано страниц"
color: purple
value: 0
step: 20
target: 320
```

## Заметки о главе

```widget
type: card
title: "Сегодня"
color: orange
state:
  quotes: 0
  summary: false
children:
  - type: text
    value: "Сохранено цитат — ${quotes}"
  - type: row
    children:
      - type: button
        label: "+1 цитата"
        action: {increment: quotes, by: 1}
      - type: button
        label: "Обнулить"
        action: {set: quotes, value: 0}
  - type: checkbox
    label: "Записал главную мысль"
    bind: summary
```

Что стоит попробовать на практике?
