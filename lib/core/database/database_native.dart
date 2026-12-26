import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

export 'package:drift/native.dart' show DatabaseSetup;
export 'package:sqlite3/sqlite3.dart' show sqlite3, OpenMode, SqliteException;

Future<QueryExecutor> openDefaultDatabase(Future<File> Function() file) async =>
    openDatabaseFile(await file());

QueryExecutor openDatabaseFile(File file, {DatabaseSetup? setup}) =>
    NativeDatabase.createInBackground(file, setup: setup);
