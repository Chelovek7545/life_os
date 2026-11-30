import 'package:flutter/widgets.dart';

enum GraphCanvasLabel {
  group("Группа"),
  name("Название"),
  expand("Развернуть ветку"),
  collapse("Свернуть ветку"),
  notePlaceholder("Заметка…"),
  selected("Выбрано: {count}"),
  pan("Перемещение холста"),
  select("Выделение рамкой (Ctrl + перетаскивание)"),
  zoomIn("Zoom in"),
  zoomOut("Zoom out"),
  fit("Fit graph"),
  addNote("Add note"),
  nameRequired("Укажите название.");

  const GraphCanvasLabel(this._fallback);
  final String _fallback;

  String text(BuildContext context, [int count = 0]) =>
      Localizations.of<GraphCanvasLabels>(
        context,
        GraphCanvasLabels,
      )?.text(this, count) ??
      _fallback.replaceFirst('{count}', '$count');
}

class GraphCanvasLabels {
  const GraphCanvasLabels(this.text);
  final String Function(GraphCanvasLabel label, int count) text;
}
