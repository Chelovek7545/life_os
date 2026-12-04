import 'dart:convert';

import 'package:graph_api/graph_api.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/canvas_document.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart' show CanvasCatalogStore;
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

bool isGraphDataPreference(String key) =>
    key.startsWith('graph_notes.') ||
    key.startsWith('graph_positions.') ||
    key.startsWith('graph_positions:') ||
    key == 'graph_task_card_scale_v1' ||
    key.startsWith('lifegraph.canvas.v1.') ||
    key.startsWith('lifegraph.canvas.deleted.') ||
    key.startsWith('lifegraph.canvas.recovery.');

class GraphPreferenceSource {
  const GraphPreferenceSource({
    required this.name,
    required this.read,
    required this.remove,
  });
  final String name;
  final Future<Map<String, Object>> Function() read;
  final Future<void> Function(Map<String, Object> expected) remove;

  factory GraphPreferenceSource.preferences(
    SharedPreferences preferences,
  ) => GraphPreferenceSource(
    name: 'shared-preferences',
    read: () async => {
      for (final key in preferences.getKeys())
        if (isGraphDataPreference(key) && preferences.get(key) != null)
          key: preferences.get(key)!,
    },
    remove: (expected) async {
      for (final entry in expected.entries) {
        if (preferences.containsKey(entry.key) &&
            jsonEncode(preferences.get(entry.key)) != jsonEncode(entry.value)) {
          throw StateError('Данные графа изменились во время миграции.');
        }
      }
      for (final key in expected.keys) {
        if (preferences.containsKey(key) && !await preferences.remove(key)) {
          throw StateError('Не удалось завершить перенос данных графа.');
        }
      }
    },
  );

  factory GraphPreferenceSource.file(VaultFiles files, String path) =>
      GraphPreferenceSource(
        name: 'windows-com-example',
        read: () async {
          final raw = await files.read(path);
          if (raw == null) return {};
          final values = jsonDecode(raw) as Map<String, dynamic>;
          return {
            for (final entry in values.entries)
              if (entry.key.startsWith('flutter.') &&
                  isGraphDataPreference(entry.key.substring(8)) &&
                  entry.value != null)
                entry.key.substring(8): entry.value as Object,
          };
        },
        remove: (expected) async {
          final raw = await files.read(path);
          if (raw == null) {
            throw StateError('Исходные настройки миграции недоступны.');
          }
          final values = jsonDecode(raw) as Map<String, dynamic>;
          for (final entry in expected.entries) {
            final key = 'flutter.${entry.key}';
            if (values.containsKey(key) &&
                jsonEncode(values[key]) != jsonEncode(entry.value)) {
              throw StateError(
                'Старые настройки изменились во время переноса.',
              );
            }
          }
          for (final key in expected.keys) {
            values.remove('flutter.$key');
          }
          if (!await files.replace(
            path,
            const JsonEncoder.withIndent('  ').convert(values),
            expected: raw,
          )) {
            throw StateError('Не удалось завершить перенос старых настроек.');
          }
        },
      );
}

/// One-time import. A durable journal contains the complete source snapshot,
/// including already removed keys, so interrupted cleanup reuses the same files.
class GraphPreferencesMigration {
  GraphPreferencesMigration({
    required this.source,
    required this.files,
    required this.root,
    required this.folders,
    required this.canvases,
    this.project,
    this.sizeFor,
  });
  final GraphPreferenceSource source;
  final VaultFiles files;
  final String root;
  final VaultFolders folders;
  final CanvasCatalogStore canvases;
  final Future<List<GraphNodeData>> Function(String, Set<String>)? project;
  final ({double width, double height}) Function(GraphNodeData)? sizeFor;
  static const _namespace = '21b6a4be-0dd8-424b-9ba7-611cc804833a';

  String _id(Object value) => const Uuid().v5(_namespace, jsonEncode(value));
  Map<String, Object> _ordered(Map<String, Object> value) => {
    for (final key in value.keys.toList()..sort()) key: value[key]!,
  };

  Future<void> _verifiedNew(String path, String content) async {
    final previous = await files.read(path);
    if (previous == null) {
      await files.writeNew(path, content);
    } else if (previous != content) {
      throw StateError('Резервная копия миграции изменена: $path');
    }
    if (await files.read(path) != content) {
      throw StateError('Не удалось проверить сохранённые данные: $path');
    }
  }

  Future<int> run() async {
    final current = _ordered(await source.read());
    if (root.isEmpty) {
      if (current.isEmpty) return 0;
      throw StateError('Для переноса графов нужна папка Pulse.');
    }
    final directory = p.joinAll([
      root,
      ...p.posix.split(folders.backups),
      'LegacyGraphMigration',
    ]);
    final journalPath = p.join(directory, 'journal-${_id(source.name)}.json');
    final previousJournal = await files.read(journalPath);
    Map<String, dynamic>? journal;
    if (previousJournal != null) {
      journal = jsonDecode(previousJournal) as Map<String, dynamic>;
    }
    if (current.isEmpty && (journal == null || journal['completed'] == true)) {
      return 0;
    }
    Map<String, Object> snapshot = current;
    if (journal?['entries'] case final Map entries) {
      final previous = Map<String, Object>.from(entries);
      if (current.entries.every(
        (e) => jsonEncode(previous[e.key]) == jsonEncode(e.value),
      )) {
        snapshot = _ordered(previous);
      }
    }
    await files.createDirectory(directory);
    final backup = p.join(
      directory,
      'preferences-${_id([source.name, snapshot])}.json',
    );
    await _verifiedNew(
      backup,
      const JsonEncoder.withIndent(
        '  ',
      ).convert({'version': 1, 'source': source.name, 'entries': snapshot}),
    );
    final pendingJournal = jsonEncode({
      'version': 1,
      'completed': false,
      'entries': snapshot,
    });
    if (previousJournal == null) {
      await files.writeNew(journalPath, pendingJournal);
    } else if (!await files.replace(
      journalPath,
      pendingJournal,
      expected: previousJournal,
    )) {
      throw StateError('Журнал миграции изменился.');
    }

    final groups = <String, Map<String, Object>>{};
    final standalone = <String, Map<String, Object>>{};
    for (final entry in snapshot.entries) {
      String? scope;
      if (entry.key.startsWith('graph_notes.')) {
        scope = entry.key.substring('graph_notes.'.length);
      } else if (entry.key.startsWith('graph_positions.') &&
          entry.key != 'graph_positions.index' &&
          !entry.key.startsWith('graph_positions.slot.')) {
        scope = entry.key.substring('graph_positions.'.length);
        for (final suffix in ['.standalone', '.hiddenTasks', '.removedTasks']) {
          if (scope!.endsWith(suffix)) {
            scope = scope.substring(0, scope.length - suffix.length);
          }
        }
      }
      if (scope != null && RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(scope)) {
        (groups[scope] ??= {})[entry.key] = entry.value;
      } else {
        standalone[entry.key] = {entry.key: entry.value};
      }
    }
    // Complete boards and deletion records are newer than layout/note mirrors.
    for (final entry in standalone.entries) {
      await _other(entry.key, entry.value, directory, snapshot);
    }
    for (final entry in groups.entries) {
      await _scope(entry.key, _ordered(entry.value), directory);
    }
    // Nothing is removed until every source record has a verified file copy.
    final latest = await source.read();
    for (final entry in latest.entries) {
      if (!snapshot.containsKey(entry.key) ||
          jsonEncode(snapshot[entry.key]) != jsonEncode(entry.value)) {
        throw StateError('Данные графа изменились во время миграции.');
      }
    }
    await source.remove(snapshot);
    final complete = jsonEncode({
      'version': 1,
      'completed': true,
      'entries': snapshot,
    });
    if (!await files.replace(journalPath, complete, expected: pendingJournal)) {
      throw StateError('Не удалось завершить журнал миграции.');
    }
    return snapshot.length;
  }

  Object? _decode(Object? value) => value is String ? jsonDecode(value) : value;

  Map<String, GraphPoint> _points(Object? raw) {
    final value = _decode(raw);
    if (value == null) return {};
    if (value is! Map || value['v'] != 1 || value['entities'] is! Map) {
      throw const FormatException('Неизвестный формат координат графа.');
    }
    return {
      for (final entry in (value['entities'] as Map).entries)
        entry.key as String: GraphPoint(
          (entry.value['x'] as num).toDouble(),
          (entry.value['y'] as num).toDouble(),
        ),
    };
  }

  List<CanvasNote> _notes(Object? raw) {
    final value = _decode(raw);
    if (value == null) return [];
    if (value is! Map || value['v'] != 1 || value['notes'] is! Map) {
      throw const FormatException('Неизвестный формат заметок графа.');
    }
    return [
      for (final entry in (value['notes'] as Map).entries)
        CanvasNote(
          document: NoteDocument(
            id: entry.key as String,
            text: entry.value['text'] as String? ?? '',
            source: entry.value['obsidianPath'] is! String
                ? null
                : NoteReference(
                    sourceId: entry.value['sourceId'] as String? ?? 'obsidian',
                    path: entry.value['obsidianPath'] as String,
                  ),
          ),
          x: (entry.value['x'] as num? ?? 0).toDouble(),
          y: (entry.value['y'] as num? ?? 0).toDouble(),
          width: (entry.value['w'] as num? ?? 212).toDouble(),
          height: (entry.value['h'] as num? ?? 150).toDouble(),
          index: entry.value['index'] as int? ?? 0,
        ),
    ];
  }

  Map<String, dynamic> _archive(String id, Map<String, Object> entries) => {
    'nodes': [],
    'edges': [],
    'pulse': {
      'version': 1,
      'canvasId': id,
      'title': 'Восстановленные данные графа',
      'legacyPreferences': entries,
    },
  };

  Future<void> _scope(
    String scope,
    Map<String, Object> entries,
    String directory,
  ) async {
    final session = await canvases.openCatalogCanvas(scope);
    final archiveId = 'legacy-${_id(entries)}';
    final archivePath = p.join(directory, '$archiveId.canvas');
    final savedArchive = await files.read(archivePath);
    Map<String, dynamic> document;
    if (savedArchive != null) {
      final saved = CanvasBoardDocument(savedArchive)..validateScope(archiveId);
      final metadata = saved.data['pulse'] as Map;
      if (jsonEncode(metadata['legacyPreferences']) != jsonEncode(entries)) {
        throw StateError('Архив переноса изменён.');
      }
      document = {
        ...saved.data,
        'pulse': {...metadata, 'canvasId': scope, 'sphereId': scope},
      };
    } else {
      try {
        final positions = _points(entries['graph_positions.$scope']);
        final extra = _points(entries['graph_positions.$scope.standalone']);
        final removed =
            (_decode(
                          entries['graph_positions.$scope.removedTasks'] ??
                              entries['graph_positions.$scope.hiddenTasks'],
                        )
                        as List? ??
                    [])
                .cast<String>()
                .toSet();
        final notes = _notes(entries['graph_notes.$scope']);
        final live =
            await project?.call(scope, extra.keys.toSet()) ?? <GraphNodeData>[];
        final nodes = {for (final node in live) node.id: node};
        for (final id in {...positions.keys, ...extra.keys}) {
          nodes.putIfAbsent(
            id,
            () => GraphNodeData(
              id: id,
              kind: id == scope ? 'sphere' : 'entity',
              title: 'Сохранённый узел $id',
              color: '#808080',
            ),
          );
        }
        document = Map<String, dynamic>.from(
          createSphereCanvas(
            sphereId: scope,
            entities: [
              for (final (index, node)
                  in nodes.values
                      .where((node) => !removed.contains(node.id))
                      .indexed)
                CanvasEntity(
                  node: node,
                  position:
                      positions[node.id] ??
                      extra[node.id] ??
                      GraphPoint((index % 5) * 280.0, (index ~/ 5) * 180.0),
                  width: sizeFor?.call(node).width ?? 212,
                  height: sizeFor?.call(node).height ?? 120,
                  standalone: extra.containsKey(node.id),
                ),
            ],
            notes: notes,
            filePath: session.notePath,
            removedTaskIds: removed,
          ),
        );
        document['pulse'] = <String, dynamic>{
          ...document['pulse'] as Map,
          'canvasId': scope,
          'sourceId': scope,
          'sourceKind': 'sphere',
          'title':
              nodes[scope]?.title ??
              'Восстановленный граф ${scope.substring(0, scope.length.clamp(0, 8))}',
          'legacyPreferences': entries,
        };
        CanvasBoardDocument(jsonEncode(document)).validateScope(scope);
      } on FormatException catch (error) {
        document = _archive(scope, entries);
        (document['pulse'] as Map)['migrationError'] = '$error';
      } on TypeError catch (error) {
        document = _archive(scope, entries);
        (document['pulse'] as Map)['migrationError'] = '$error';
      } on ArgumentError catch (error) {
        document = _archive(scope, entries);
        (document['pulse'] as Map)['migrationError'] = '$error';
      }
    }
    final archive = {
      ...document,
      'pulse': {
        ...document['pulse'] as Map,
        'canvasId': archiveId,
        'sphereId': scope,
      },
    };
    final archiveText = const JsonEncoder.withIndent('  ').convert(archive);
    CanvasBoardDocument(archiveText).validateScope(archiveId);
    await _verifiedNew(archivePath, archiveText);
    final existing = await session.read();
    if (existing == null &&
        !await session.isDeleted() &&
        (document['nodes'] as List).isNotEmpty) {
      final content = const JsonEncoder.withIndent('  ').convert(document);
      await session.write(content, expected: null);
      if (await session.read() != content) {
        throw StateError('Не удалось проверить перенесённый граф.');
      }
    }
  }

  Future<void> _other(
    String key,
    Map<String, Object> entries,
    String directory,
    Map<String, Object> snapshot,
  ) async {
    final archiveId = 'legacy-${_id(entries)}';
    var document = _archive(archiveId, entries);
    String? scope;
    if (key.startsWith('lifegraph.canvas.v1.')) {
      scope = key.substring('lifegraph.canvas.v1.'.length);
    }
    if (key.startsWith('lifegraph.canvas.recovery.') || scope != null) {
      try {
        final parsed = CanvasBoardDocument(entries[key] as String);
        if (scope != null) parsed.validateScope(scope);
        final original = parsed.data;
        document = {
          ...original,
          'pulse': {
            if (original['pulse'] case final Map metadata) ...metadata,
            'version': 1,
            'canvasId': archiveId,
            'legacyPreferences': entries,
          },
        };
        if (scope != null && RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(scope)) {
          final session = await canvases.openCatalogCanvas(scope);
          if (await session.read() == null && !await session.isDeleted()) {
            final primary = {
              ...original,
              'pulse': {
                if (original['pulse'] case final Map metadata) ...metadata,
                'version': 1,
                'canvasId': scope,
              },
            };
            final content = const JsonEncoder.withIndent('  ').convert(primary);
            CanvasBoardDocument(content).validateScope(scope);
            await session.write(content, expected: null);
            if (await session.read() != content) {
              throw StateError('Не удалось проверить перенесённый канвас.');
            }
          }
        }
      } on FormatException {
        // The unrecognized source survives in the verified archive metadata.
      } on TypeError {
        // A non-string legacy value is preserved by the same raw archive.
      }
    } else if (key.startsWith('lifegraph.canvas.deleted.') &&
        entries[key] == true) {
      final id = key.substring('lifegraph.canvas.deleted.'.length);
      if (!snapshot.containsKey('lifegraph.canvas.v1.$id') &&
          RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
        final session = await canvases.openCatalogCanvas(id);
        if (await session.read() == null) {
          await session.delete(expected: null);
          if (!await session.isDeleted()) {
            throw StateError('Не удалось перенести отметку удаления.');
          }
        }
      }
    }
    final content = const JsonEncoder.withIndent('  ').convert(document);
    CanvasBoardDocument(content).validateScope(archiveId);
    await _verifiedNew(p.join(directory, '$archiveId.canvas'), content);
  }
}
