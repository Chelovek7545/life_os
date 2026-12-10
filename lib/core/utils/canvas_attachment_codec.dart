import 'dart:convert';
import 'dart:ui' as ui;
import 'package:csv/csv.dart' as csv;
import 'package:excel_community/excel_community.dart' as excel;
import 'package:flutter/foundation.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

Map<String, List<List<String>>> decodeCanvasWorkbook(Uint8List bytes) {
  final workbook = excel.Excel.decodeBytes(bytes);
  return {
    for (final entry in workbook.tables.entries)
      entry.key: [
        for (final row in entry.value.rows)
          [for (final cell in row) cell?.displayText ?? ''],
      ],
  };
}

Map<String, List<List<String>>> decodeCanvasCsv(Uint8List bytes) {
  String text;
  if (bytes.length >= 2 &&
      ((bytes[0] == 255 && bytes[1] == 254) ||
          (bytes[0] == 254 && bytes[1] == 255))) {
    if (bytes.length.isOdd) throw const FormatException('Invalid UTF-16 CSV');
    final littleEndian = bytes[0] == 255;
    text = String.fromCharCodes([
      for (var index = 2; index < bytes.length; index += 2)
        littleEndian
            ? bytes[index] | bytes[index + 1] << 8
            : bytes[index] << 8 | bytes[index + 1],
    ]);
  } else {
    text = utf8.decode(bytes);
  }
  text = text.replaceFirst(RegExp('^\uFEFF'), '');
  var codec = csv.Csv();
  final directive = RegExp(r'^sep=(.)\r?\n').firstMatch(text);
  if (directive != null) {
    codec = csv.Csv(fieldDelimiter: directive.group(1)!, autoDetect: false);
    text = text.substring(directive.end);
  }
  return {
    'CSV': [
      for (final row in codec.decode(text))
        [for (final value in row) value?.toString() ?? ''],
    ],
  };
}

Future<bool> canPreviewCanvasAttachment(String name, Uint8List bytes) async {
  try {
    final kind = canvasAttachmentKind(name);
    if (kind == null) return false;
    if (kind == CanvasAttachmentKind.image) {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } else {
      await compute(
        p.extension(name).toLowerCase() == '.csv'
            ? decodeCanvasCsv
            : decodeCanvasWorkbook,
        bytes,
      );
    }
    return true;
  } catch (_) {
    return false;
  }
}
