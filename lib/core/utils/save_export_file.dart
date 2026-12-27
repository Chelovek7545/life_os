import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Uses the platform's export destination. A cancelled picker returns null.
Future<String?> saveExportFile({
  required String title,
  required String fallback,
  required String extension,
  required String label,
  required String mime,
  required Uint8List bytes,
  String? languageCode,
}) async {
  final filename = '${_safeTitle(title, fallback)}.$extension';
  final file = XFile.fromData(bytes, name: filename, mimeType: mime);
  if (kIsWeb) {
    await file.saveTo(filename);
    return filename;
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    return const MethodChannel(
      'pulse/graph_folder_picker',
    ).invokeMethod<String>('saveExport', {
      'name': filename,
      'mime': mime,
      'languageCode': ?languageCode,
      'bytes': bytes,
    });
  }
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final folder = await getApplicationDocumentsDirectory();
    final path = p.join(
      folder.path,
      '${DateTime.now().millisecondsSinceEpoch}-$filename',
    );
    await file.saveTo(path);
    return path;
  }
  final location = await getSaveLocation(
    suggestedName: filename,
    acceptedTypeGroups: [
      XTypeGroup(label: label, extensions: [extension]),
    ],
  );
  if (location == null) return null;
  await file.saveTo(location.path);
  return location.path;
}

String _safeTitle(String title, String fallback) {
  final name = title
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .trim()
      .replaceFirst(RegExp(r'[ .]+$'), '');
  return name.isEmpty ? fallback : name;
}
