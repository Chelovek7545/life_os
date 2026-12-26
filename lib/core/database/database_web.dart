import 'dart:io' show File;

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/common.dart';

export 'package:sqlite3/common.dart' show OpenMode, SqliteException;

Future<QueryExecutor> openDefaultDatabase(Future<File> Function() file) async {
  final database = await WasmDatabase.open(
    databaseName: 'pulse',
    sqlite3Uri: Uri.parse('sqlite3.wasm'),
    driftWorkerUri: Uri.parse('drift_worker.js'),
  );
  return database.resolvedExecutor;
}

// Native file backups and database relocation are unavailable in browsers.
typedef DatabaseSetup = void Function(CommonDatabase database);
CommonSqlite3 get sqlite3 => throw UnsupportedError('Native SQLite files');
QueryExecutor openDatabaseFile(File file, {DatabaseSetup? setup}) =>
    throw UnsupportedError('Native SQLite files');
