import 'canvas_placement_sync_codec.dart';
import 'canvas_board_sync_codec.dart';
import 'hierarchy_sync_codec.dart';
import 'habit_sync_codec.dart';
import 'markdown_sync_codec.dart';
import 'sticker_sync_codec.dart';
import 'task_sync_codec.dart';
import 'work_log_sync_codec.dart';
import 'resource_sync_codec.dart';
import 'link_sync_codec.dart';
import 'pulse_layout_sync_codec.dart';
import 'annual_focus_sync_codec.dart';

class SyncPayload {
  static const types = [
    'task',
    'workLog',
    'project',
    'goal',
    'sphere',
    'tag',
    'habit',
    'habitEntry',
    'note',
    'sticker',
    'canvasNode',
    'canvasBoard',
    'resourceFile',
    'resourceLink',
    'resourcePin',
    'linkNote',
    'pulseLayout',
    'annualFocus',
  ];
  static const schema5Types = {'habit', 'habitEntry', 'note'};
  static const externalNotes = {'note', 'sticker', 'linkNote'};
  static const preferenceTypes = {'pulseLayout', 'annualFocus'};
  static bool canRestoreDeleted(String type) =>
      externalNotes.contains(type) ||
      type == 'canvasBoard' ||
      type == 'resourceLink' ||
      type == 'resourcePin' ||
      type == 'resourceFile';
  static const externalEntities = {
    ...externalNotes,
    'canvasNode',
    'canvasBoard',
    'resourceFile',
    'resourceLink',
    'resourcePin',
    ...preferenceTypes,
  };
  static const canvasTypes = {'canvasNode', 'canvasBoard'};
  static String key(String type, String id) {
    if (!types.contains(type)) {
      throw const FormatException('Unsupported entity type.');
    }
    return type == 'task' ? id : '$type/$id';
  }

  static String typeOf(String key) {
    for (final type in types.skip(1)) {
      if (key.startsWith('$type/')) return type;
    }
    return 'task';
  }

  static String idOf(String key) =>
      typeOf(key) == 'task' ? key : key.substring(key.indexOf('/') + 1);
  static String payloadId(String type, String text) => switch (type) {
    'task' => TaskSyncCodec.decode(text).id,
    'workLog' => WorkLogSyncCodec.decode(text).id,
    'project' => HierarchySyncCodec.decodeProject(text).id,
    'goal' => HierarchySyncCodec.decodeGoal(text).id,
    'sphere' => HierarchySyncCodec.decodeSphere(text).id,
    'tag' => HierarchySyncCodec.decodeTag(text).syncId!,
    'habit' => HabitSyncCodec.decodeHabit(text).id,
    'habitEntry' => HabitSyncCodec.decodeEntry(text).id,
    'note' => MarkdownSyncNote.decode(text).id,
    'linkNote' => SyncLinkFile.decode(text).id,
    'pulseLayout' => _pulseLayoutId(text),
    'annualFocus' => SyncAnnualFocus.decode(text).id,
    'sticker' => SyncSticker.decode(text).id,
    'canvasNode' => SyncCanvasPlacement.decode(text).id,
    'canvasBoard' => SyncCanvasBoard.decode(text).id,
    'resourceFile' => SyncResourceFile.decode(text).id,
    'resourceLink' => SyncResourceLink.decode(text).id,
    'resourcePin' => SyncResourcePin.decode(text).id,
    _ => throw const FormatException('Unsupported entity type.'),
  };

  static String _pulseLayoutId(String text) {
    SyncPulseLayout.decode(text);
    return SyncPulseLayout.id;
  }

  static List<String> dependencies(String type, String text) {
    if (type == 'resourcePin') {
      return [key('project', SyncResourcePin.decode(text).projectId)];
    }
    if (type == 'resourceLink') {
      final link = SyncResourceLink.decode(text);
      return [
        key('resourceFile', link.fileId),
        key(link.entityType, link.entityId),
      ];
    }
    if (type == 'habitEntry') {
      return [key('habit', HabitSyncCodec.decodeEntry(text).habitId)];
    }
    if (type == 'task') {
      final t = TaskSyncCodec.decode(text);
      if (t.parentTaskId != null && typeOf(t.parentTaskId!) != 'task') {
        throw const FormatException('Task parent must be a task ID.');
      }
      final predecessors = t.predecessorTaskIds;
      if (predecessors.any((id) => typeOf(id) != 'task')) {
        throw const FormatException('Task predecessor must be a task ID.');
      }
      return [
        if (t.parentTaskId != null) t.parentTaskId!,
        ...predecessors,
        if (t.projectId != null) 'project/${t.projectId}',
        for (final tag in t.tags) 'tag/${tag.syncId}',
      ];
    }
    if (type == 'workLog') {
      final id = WorkLogSyncCodec.decode(text).taskId;
      if (typeOf(id) != 'task') {
        throw const FormatException('Work log owner must be a task ID.');
      }
      return [id];
    }
    if (type == 'project') {
      final p = HierarchySyncCodec.decodeProject(text);
      return [
        if (p.parentProejectId != null) 'project/${p.parentProejectId}',
        if (p.goalId != null) 'goal/${p.goalId}',
      ];
    }
    if (type == 'goal') {
      final g = HierarchySyncCodec.decodeGoal(text);
      return [if (g.sphereId.isNotEmpty) 'sphere/${g.sphereId}'];
    }
    return [];
  }

  static String? hierarchyParent(String type, String text) {
    if (type == 'task') return TaskSyncCodec.decode(text).parentTaskId;
    if (type == 'project') {
      final parent = HierarchySyncCodec.decodeProject(text).parentProejectId;
      return parent == null ? null : 'project/$parent';
    }
    return null;
  }
}
