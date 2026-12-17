import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:sync_plugin/sync_logic.dart';

typedef SyncFieldDifference = ({
  String label,
  List<String?> values,
  bool text,
  bool changed,
  List<String>? path,
});
typedef SyncDifferenceSection = ({
  String? title,
  List<SyncFieldDifference> fields,
});

const _equals = DeepCollectionEquality();

String syncEntityKind(AppLocalizations l10n, String type) => switch (type) {
  'task' => l10n.graphTask,
  'workLog' => l10n.syncWorkLog,
  'project' => l10n.graphProject,
  'goal' => l10n.graphGoal,
  'sphere' => l10n.graphSphere,
  'tag' => l10n.syncTag,
  'habit' => l10n.syncHabit,
  'habitEntry' => l10n.syncHabitEntry,
  'note' => l10n.syncMarkdownNote,
  'linkNote' => l10n.libraryLinks,
  'sticker' => l10n.syncSticker,
  'canvasNode' => l10n.syncNodePosition,
  'canvasBoard' => l10n.syncCanvasBoard,
  'pulseLayout' => l10n.pulseBoardLayouts,
  'annualFocus' => l10n.annualFocus,
  'resourcePin' => l10n.resourcePinned,
  _ => l10n.syncRecord,
};

String syncRevisionTitle(
  AppLocalizations l10n,
  SyncRevision revision, [
  Map<String, String> names = const {},
]) {
  final data = _payload(revision);
  if (data == null) return names[revision.key] ?? l10n.syncDeletion;
  return switch (revision.entityType) {
    'annualFocus' => '${l10n.annualFocus} · ${revision.entityId}',
    'resourcePin' =>
      names['project/${data['projectId']}'] ?? l10n.resourcePinned,
    'canvasBoard' =>
      names['sphere/${data['sphereId']}'] ??
          syncEntityKind(l10n, revision.entityType),
    'canvasNode' =>
      _entityName(names, data['nodeId']) ??
          syncEntityKind(l10n, revision.entityType),
    'habitEntry' => [
      names['habit/${data['habitId']}'],
      data['dateKey'],
    ].nonNulls.join(' · '),
    'sticker' =>
      _caption(data['markdownPath'] ?? data['text']) ?? l10n.syncSticker,
    _ =>
      _caption(
            data['title'] ??
                data['name'] ??
                data['path'] ??
                data['description'],
          ) ??
          names[revision.key] ??
          syncEntityKind(l10n, revision.entityType),
  };
}

List<SyncDifferenceSection> compareSyncVersions(
  AppLocalizations l10n,
  List<SyncRevision> versions,
  Map<String, String> names, {
  bool includeUnchanged = false,
}) {
  final payloads = versions.map(_payload).toList();
  final type = versions.first.entityType;
  final sections = <SyncDifferenceSection>[];
  final deletion = versions.any((version) => version.deleted);
  if (deletion) {
    sections.add((
      title: null,
      fields: [
        (
          label: l10n.syncRecordState,
          values: [
            for (final version in versions)
              version.deleted ? l10n.syncRecordDeleted : l10n.syncRecordSaved,
          ],
          text: false,
          changed: true,
          path: null,
        ),
      ],
    ));
  }
  if (type == 'canvasBoard') {
    sections.addAll(_boards(l10n, payloads, names));
  } else {
    final fields = _fields(
      l10n,
      payloads,
      names,
      omit: const {'id', 'stickerId', 'nodeId'},
      includeUnchanged: includeUnchanged,
    );
    if (fields.isNotEmpty) sections.add((title: null, fields: fields));
  }
  if (!sections.any(
        (section) => section.fields.any((field) => field.changed),
      ) &&
      !_same(payloads)) {
    sections.add((
      title: null,
      fields: [
        (
          label: l10n.syncVersionData,
          values: versions.map((version) => version.payload).toList(),
          text: true,
          changed: true,
          path: null,
        ),
      ],
    ));
  }
  return sections;
}

String buildMergedSyncPayload(
  List<SyncRevision> versions,
  Map<SyncFieldDifference, int> choices,
) {
  final base = versions.first;
  final canvas = base.entityType == 'canvasBoard';
  Map<String, dynamic> read(SyncRevision revision) {
    final payload = _payload(revision)!;
    if (canvas) {
      final document = payload['document'] as Map<String, dynamic>;
      for (final key in ['nodes', 'edges']) {
        final entries = _byId(document[key]);
        if (entries.length != (document[key] as List).length) {
          throw const LocalSyncException.forReason(
            LocalSyncFailure.noUniqueCanvasIds,
          );
        }
        document[key] = {'entries': entries, 'order': entries.keys.toList()};
      }
    }
    return payload;
  }

  final sources = versions.map(read).toList();
  final draft = read(base);
  for (final entry in choices.entries) {
    final path = entry.key.path!;
    final source = _parentOf(sources[entry.value], path);
    final target = _parentOf(draft, path);
    if (source.containsKey(path.last)) {
      target[path.last] = source[path.last];
    } else {
      target.remove(path.last);
    }
  }

  String payload;
  if (canvas) {
    final document = draft['document'] as Map<String, dynamic>;
    for (final key in ['nodes', 'edges']) {
      final group = document[key] as Map<String, dynamic>;
      final entries = group['entries'] as Map<String, Map<String, dynamic>>;
      final order = (group['order'] as List).cast<String>();
      document[key] = [
        for (final id in {...order, ...entries.keys}) ?entries[id],
      ];
    }
    final nodeIds = _byId(document['nodes']).keys.toSet();
    final edges = _byId(document['edges']).values;
    if (edges.any(
      (edge) =>
          !nodeIds.contains(edge['fromNode']) ||
          !nodeIds.contains(edge['toNode']),
    )) {
      throw const LocalSyncException.forReason(
        LocalSyncFailure.missingLinkedCard,
      );
    }
    payload = SyncCanvasBoard(draft['sphereId'] as String, document).encode();
  } else {
    if (base.entityType == 'task') {
      // Optional keys have a fixed position in the canonical task codec.
      for (final key in [
        'parentTaskId',
        'predecessorTaskIds',
        'projectId',
        'spaceId',
        'tagIds',
      ]) {
        if (draft.containsKey(key)) {
          final value = draft.remove(key);
          if (key == 'predecessorTaskIds' &&
              value is List &&
              value.length == 1) {
            draft['predecessorTaskId'] = value.single;
          } else {
            draft[key] = value;
          }
        }
      }
    }
    payload = jsonEncode(draft);
  }
  if (SyncPayload.payloadId(base.entityType, payload) != base.entityId) {
    throw const LocalSyncException.forReason(LocalSyncFailure.recordIdChanged);
  }
  return payload;
}

Map<String, dynamic> _parentOf(Map<String, dynamic> root, List<String> path) {
  var node = root;
  for (final key in path.take(path.length - 1)) {
    node = node[key] as Map<String, dynamic>;
  }
  return node;
}

Map<String, dynamic>? _payload(SyncRevision revision) {
  if (revision.payload == null) return null;
  final payload = jsonDecode(revision.payload!) as Map<String, dynamic>;
  if (revision.entityType == 'task') {
    if (payload.remove('predecessorTaskId') case final String id) {
      payload['predecessorTaskIds'] = [id];
    }
  }
  return payload;
}

String? _caption(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  final first = value.trim().split('\n').first;
  return first.length <= 96 ? first : '${first.substring(0, 96)}…';
}

String? _entityName(Map<String, String> names, Object? id) {
  if (id is! String) return null;
  return [
    'task',
    'project',
    'goal',
    'sphere',
  ].map((type) => names[SyncPayload.key(type, id)]).nonNulls.firstOrNull;
}

String _fieldLabel(AppLocalizations l10n, String key) => switch (key) {
  'title' => l10n.name,
  'name' => l10n.name,
  'label' => l10n.syncFieldLabel,
  'description' => l10n.taskDescription,
  'text' => l10n.syncFieldText,
  'status' => l10n.taskStatus,
  'createdAt' => l10n.syncFieldCreated,
  'updatedAt' => l10n.syncFieldUpdated,
  'startsAt' => l10n.taskStartsAt,
  'endsAt' => l10n.syncFieldEnd,
  'dueDate' => l10n.syncFieldDeadline,
  'date' => l10n.syncFieldDate,
  'dateKey' => l10n.dayView,
  'startedAt' => l10n.syncFieldWorkStarted,
  'endedAt' => l10n.syncFieldWorkEnded,
  'completedAt' => l10n.syncFieldChecked,
  'priority' => l10n.priority,
  'space' => l10n.syncFieldSpace,
  'spaceId' => l10n.syncFieldSpaceId,
  'timerSeconds' => l10n.syncFieldTimer,
  'effortWeight' => l10n.syncFieldEffort,
  'tagIds' => l10n.syncFieldTags,
  'isArchived' => l10n.projectArchived,
  'taskId' => l10n.graphTask,
  'parentTaskId' => l10n.syncFieldParentTask,
  'predecessorTaskIds' => l10n.syncFieldPredecessors,
  'projectId' => l10n.graphProject,
  'parentProjectId' => l10n.syncFieldParentProject,
  'goalId' => l10n.graphGoal,
  'goalIds' => l10n.annualFocus,
  'sphereId' => l10n.graphSphere,
  'habitId' => l10n.syncHabit,
  'type' => l10n.syncFieldType,
  'time' => l10n.syncFieldTime,
  'days' => l10n.habitDaysOfWeek,
  'durationWeeks' => l10n.syncFieldDurationWeeks,
  'reminderTime' => l10n.habitReminder,
  'icon' => l10n.syncFieldIcon,
  'path' => l10n.syncFieldPath,
  'file' => l10n.syncFieldCardFile,
  'subpath' => l10n.syncFieldFileSection,
  'markdownPath' => l10n.syncFieldMarkdown,
  'url' => l10n.syncFieldUrl,
  'color' => l10n.habitColor,
  'colorHex' => l10n.habitColor,
  'x' => l10n.syncFieldX,
  'y' => l10n.syncFieldY,
  'width' => l10n.syncFieldWidth,
  'height' => l10n.syncFieldHeight,
  'fromNode' => l10n.syncFieldFromNode,
  'toNode' => l10n.syncFieldToNode,
  'fromSide' => l10n.syncFieldFromSide,
  'toSide' => l10n.syncFieldToSide,
  'fromEnd' => l10n.syncFieldFromEnd,
  'toEnd' => l10n.syncFieldToEnd,
  'background' => l10n.syncFieldBackground,
  'backgroundStyle' => l10n.syncFieldBackgroundStyle,
  'pulse' => l10n.syncFieldPulse,
  _ => key,
};

const _relations = {
  'taskId': 'task',
  'parentTaskId': 'task',
  'projectId': 'project',
  'parentProjectId': 'project',
  'goalId': 'goal',
  'sphereId': 'sphere',
  'habitId': 'habit',
};
String? _statusLabel(AppLocalizations l10n, Object? value) => switch (value) {
  0 => l10n.syncStatusOpen,
  1 => l10n.syncStatusDone,
  'open' => l10n.syncStatusOpen,
  'notStarted' => l10n.syncStatusNotStarted,
  'inProgress' => l10n.syncInProgress,
  'done' => l10n.syncStatusDone,
  'completed' => l10n.graphTaskDone,
  'pending' => l10n.syncStatusPending,
  'skipped' => l10n.syncStatusSkipped,
  _ => null,
};
String? _typeLabel(AppLocalizations l10n, Object? value) => switch (value) {
  'morning' => l10n.syncTypeMorning,
  'lunch' => l10n.syncTypeAfternoon,
  'evening' => l10n.syncTypeEvening,
  'time' => l10n.syncTypeTimed,
  'anytime' => l10n.habitAnytime,
  'text' => l10n.syncFieldText,
  'file' => l10n.syncTypeFile,
  'link' => l10n.syncTypeLink,
  'group' => l10n.syncTypeGroup,
  _ => null,
};
const _textFields = {'text', 'description', 'title', 'name', 'label'};
const _timestamps = {'createdAt', 'updatedAt'};
const _dateFields = {
  ..._timestamps,
  'date',
  'dueDate',
  'startsAt',
  'endsAt',
  'startedAt',
  'endedAt',
  'completedAt',
};
String _dateLocale(AppLocalizations l10n) =>
    DateFormat.localeExists(l10n.localeName) ? l10n.localeName : 'en';

final _isoDate = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}:\d{2}:\d{2})(?:\.\d+)?(Z|[+-]\d{2}:\d{2})?$',
);

List<SyncFieldDifference> _fields(
  AppLocalizations l10n,
  List<Map<String, dynamic>?> maps,
  Map<String, String> names, {
  Set<String> omit = const {'id'},
  Map<String, String> nodeNames = const {},
  String? prefix,
  bool includeUnchanged = false,
  List<String>? path = const [],
}) {
  final keys = {for (final map in maps.nonNulls) ...map.keys}.difference(omit);
  final fields = <SyncFieldDifference>[];
  final timestamps = <SyncFieldDifference>[];
  for (final key in keys) {
    final values = [for (final map in maps) map?[key]];
    final changed = !_same(values);
    if (!changed && (!includeUnchanged || values.first == null)) continue;
    final label = [?prefix, _fieldLabel(l10n, key)].join(' · ');
    final fieldPath = path == null ? null : [...path, key];
    if (values.every((value) => value is Map<String, dynamic>)) {
      final nested = _fields(
        l10n,
        values.cast<Map<String, dynamic>?>(),
        names,
        omit: const {},
        nodeNames: nodeNames,
        prefix: label,
        includeUnchanged: includeUnchanged,
        path: fieldPath,
      );
      if (nested.isNotEmpty) {
        fields.addAll(nested);
        continue;
      }
    }
    final rendered = values
        .map((value) => _display(l10n, key, value, names, nodeNames))
        .toList();
    final field = (
      label: label,
      values: changed && _same(rendered)
          ? values.map((value) => _plain(l10n, value)).toList()
          : rendered,
      text: changed && _textFields.contains(key),
      changed: changed,
      path: fieldPath,
    );
    (_timestamps.contains(key) ? timestamps : fields).add(field);
  }
  return [...fields, ...timestamps];
}

bool _same(List<Object?> values) =>
    values.skip(1).every((value) => _equals.equals(value, values.first));

String? _display(
  AppLocalizations l10n,
  String key,
  Object? value,
  Map<String, String> names,
  Map<String, String> nodeNames,
) {
  if (value == null) return null;
  if (_dateFields.contains(key) && value is String) {
    final date = _isoDate.firstMatch(value);
    if (date != null) {
      final zone = date[5];
      final clock = date[4]!.split(':').map(int.parse).toList();
      final dateTime = DateTime.utc(
        int.parse(date[1]!),
        int.parse(date[2]!),
        int.parse(date[3]!),
        clock[0],
        clock[1],
        clock[2],
      );
      final locale = _dateLocale(l10n);
      return '${DateFormat.yMd(locale).format(dateTime)} · ${DateFormat.jms(locale).format(dateTime)}'
          '${zone == null
              ? ''
              : zone == 'Z'
              ? ' UTC'
              : ' $zone'}';
    }
  }
  final relation = _relations[key];
  if (relation != null && value is String && value.isNotEmpty) {
    return names[SyncPayload.key(relation, value)] ?? value;
  }
  if ((key == 'fromNode' || key == 'toNode') && value is String) {
    return nodeNames[value] ?? value;
  }
  if (key == 'tagIds' && value is List) {
    return value.map((id) => names['tag/$id'] ?? id).join(', ');
  }
  if (key == 'goalIds' && value is List) {
    return value.isEmpty
        ? l10n.noGoals
        : value.map((id) => names['goal/$id'] ?? id).join(' → ');
  }
  if (key == 'predecessorTaskIds' && value is List) {
    return value.map((id) => names[id] ?? id).join(', ');
  }
  if (key == 'days' && value is List) {
    return value
        .map(
          (day) => day is int && day >= 1 && day <= 7
              ? DateFormat.E(
                  _dateLocale(l10n),
                ).format(DateTime.utc(2024, 1, day))
              : day,
        )
        .join(', ');
  }
  if (key == 'status') return _statusLabel(l10n, value) ?? _plain(l10n, value);
  if (key == 'type') return _typeLabel(l10n, value) ?? _plain(l10n, value);
  return _plain(l10n, value);
}

String? _plain(AppLocalizations l10n, Object? value) => switch (value) {
  null => null,
  true => l10n.syncYes,
  false => l10n.syncNo,
  Map() || List() => const JsonEncoder.withIndent('  ').convert(value),
  _ => value.toString(),
};

Iterable<SyncDifferenceSection> _boards(
  AppLocalizations l10n,
  List<Map<String, dynamic>?> payloads,
  Map<String, String> names,
) sync* {
  final documents = [
    for (final payload in payloads)
      payload?['document'] as Map<String, dynamic>?,
  ];
  final boardFields = _fields(
    l10n,
    documents,
    names,
    omit: const {'nodes', 'edges'},
    path: const ['document'],
  );
  if (boardFields.isNotEmpty) {
    yield (title: l10n.syncBoardProperties, fields: boardFields);
  }

  final nodes = documents.map((document) => _byId(document?['nodes'])).toList();
  final nodeNames = <String, String>{};
  for (final map in nodes) {
    for (final entry in map.entries) {
      nodeNames.putIfAbsent(entry.key, () => _nodeTitle(entry.value, names));
    }
  }
  for (final group in ['nodes', 'edges']) {
    final entries = group == 'nodes'
        ? nodes
        : documents.map((document) => _byId(document?['edges'])).toList();
    final allIds = {for (final entry in entries) ...entry.keys};
    for (final id in allIds) {
      final values = [for (final entry in entries) entry[id]];
      if (_same(values)) continue;
      final path = ['document', group, 'entries', id];
      final presenceChanged = values.any((value) => value == null);
      final first = values.nonNulls.first;
      final title = group == 'nodes'
          ? l10n.syncCardTitle(nodeNames[id] ?? id)
          : l10n.syncEdgeTitle(
              nodeNames[first['fromNode']] ??
                  first['fromNode']?.toString() ??
                  id,
              nodeNames[first['toNode']] ?? first['toNode']?.toString() ?? id,
            );
      final fields = <SyncFieldDifference>[
        if (presenceChanged)
          (
            label: l10n.syncOnBoard,
            values: [
              for (final value in values)
                value == null ? l10n.syncAbsent : l10n.syncPresent,
            ],
            text: false,
            changed: true,
            path: path,
          ),
        ..._fields(
          l10n,
          values,
          names,
          nodeNames: nodeNames,
          path: presenceChanged ? null : path,
        ),
      ];
      if (fields.isNotEmpty) yield (title: title, fields: fields);
    }
    final common = allIds
        .where((id) => entries.every((entry) => entry.containsKey(id)))
        .toSet();
    final orders = [
      for (final entry in entries) entry.keys.where(common.contains).toList(),
    ];
    if (!_same(orders)) {
      yield (
        title: null,
        fields: [
          (
            label: group == 'nodes' ? l10n.syncCardOrder : l10n.syncEdgeOrder,
            values: [
              for (final order in orders)
                order.map((id) => nodeNames[id] ?? id).join('\n'),
            ],
            text: true,
            changed: true,
            path: ['document', group, 'order'],
          ),
        ],
      );
    }
  }
}

Map<String, Map<String, dynamic>> _byId(Object? entries) => {
  if (entries is List)
    for (final item in entries.whereType<Map<String, dynamic>>())
      if (item['id'] case final String id) id: item,
};

String _nodeTitle(Map<String, dynamic> node, Map<String, String> names) {
  final metadata = node['pulse'];
  return (metadata is Map ? _entityName(names, metadata['entityId']) : null) ??
      _caption(node['label'] ?? node['file'] ?? node['text'] ?? node['url']) ??
      node['id'].toString();
}
