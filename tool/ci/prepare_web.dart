import 'dart:io';

import 'package:crypto/crypto.dart';

// Match the version in pubspec.lock and the checksums in sqlite3's asset_hashes.
const _version = '3.5.2';
const _digest =
    '13d3f11d05b39ba0618a7115fb41640a5d48b6300f5d3f325f554b42bd6688a4';

Future<void> main() async {
  final wasm = File('web/sqlite3.wasm');
  if (!await wasm.exists() ||
      (await sha256.bind(wasm.openRead()).single).toString() != _digest) {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse(
          'https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-$_version/sqlite3.wasm',
        ),
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('SQLite download failed: ${response.statusCode}');
      }
      final bytes = await response.fold<List<int>>(
        [],
        (all, part) => all..addAll(part),
      );
      if (sha256.convert(bytes).toString() != _digest) {
        throw StateError('Unexpected sqlite3.wasm checksum');
      }
      await wasm.writeAsBytes(bytes);
    } finally {
      client.close();
    }
  }
  // Keep the compiler's .deps file (absolute local paths) out of web/.
  final output = File('.dart_tool/drift_worker.js');
  final worker = await Process.start(Platform.resolvedExecutable, [
    'compile',
    'js',
    '-O2',
    '--no-source-maps',
    'tool/ci/drift_worker.dart',
    '-o',
    output.path,
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await worker.exitCode;
  if (exitCode == 0) await output.copy('web/drift_worker.js');
}
