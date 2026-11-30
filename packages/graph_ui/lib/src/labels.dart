import 'package:flutter/widgets.dart';

enum GraphUiLabel {
  cancel("Отмена"),
  close("Закрыть"),
  edit("Изменить"),
  delete("Удалить"),
  save("Сохранить"),
  create("Создать"),
  addChild("Добавить элемент"),
  actionMenu("Действия с узлом"),
  unavailable("Действие больше недоступно"),
  unavailableHelp(
    "Модуль был отключён. Закройте форму и выберите доступное действие.",
  ),
  deleteTitle("Удалить узел?"),
  deleteHelp(
    "Узел «{value}» будет удалён. Что сделать с дочерними элементами?",
  ),
  deleteError("Не удалось удалить узел. Повторите попытку."),
  deleteSubtree("Удалить всё поддерево"),
  keepChildren("Сохранить детей (скрыть)"),
  legacyDeleteTitle("Удалить ноду?"),
  legacyDeleteHelp(
    "Нода \"{value}\" будет удалена. Выберите, что сделать с дочерними элементами.",
  ),
  keepInvisible("Сохранить детей (станут невидимыми)"),
  actionError("Не удалось выполнить действие. Повторите попытку."),
  nameRequired("Введите название."),
  invalidColor("Введите цвет в формате HEX, например #4A90D9."),
  createError("Не удалось создать узел. Повторите попытку."),
  name("Название"),
  description("Описание"),
  color("Цвет"),
  hexColor("Цвет HEX"),
  namedColor("Цвет {value}"),
  disconnect("Отсоединить узел"),
  dragLink("Протянуть связь"),
  addOrLink("Добавить элемент или протянуть связь"),
  expand("Развернуть ветку"),
  collapse("Свернуть ветку");

  const GraphUiLabel(this._fallback);
  final String _fallback;

  String text(BuildContext context, [String value = '']) =>
      Localizations.of<GraphUiLabels>(
        context,
        GraphUiLabels,
      )?.text(this, value) ??
      _fallback.replaceFirst('{value}', value);
}

enum GraphNodeText { label, editTitle, createTitle }

class GraphUiLabels {
  const GraphUiLabels({
    required this.text,
    required this.nodeText,
    required this.childAction,
  });

  final String Function(GraphUiLabel label, String value) text;
  final String? Function(String kind, GraphNodeText label) nodeText;
  final String? Function(String id) childAction;

  static GraphUiLabels? maybeOf(BuildContext context) =>
      Localizations.of<GraphUiLabels>(context, GraphUiLabels);
}
