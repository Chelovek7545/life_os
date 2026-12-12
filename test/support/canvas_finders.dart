import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graph_components/graph_components.dart';
import 'package:graph_canvas/graph_canvas.dart';

/// Canvas text can live in the scene's semantics instead of a Text widget.
Finder canvasText(
  String text, {
  bool skipOffstage = true,
  bool findRichText = false,
}) => find.byElementPredicate((element) {
  final widget = element.widget;
  return (!findRichText &&
          widget is Text &&
          (widget.data ?? widget.textSpan?.toPlainText()) == text) ||
      (findRichText &&
          widget is RichText &&
          widget.text.toPlainText() == text) ||
      (widget is Semantics &&
          widget.properties.checked == null &&
          widget.properties.label == text &&
          element.findAncestorWidgetOfExactType<GraphView>() != null);
}, skipOffstage: skipOffstage);

Finder canvasCards() => find.byWidgetPredicate(
  (widget) =>
      widget is GraphNodeCard ||
      (widget is Semantics &&
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>).value.startsWith('painted-node:')),
);
