class CanvasFilterGroup {
  CanvasFilterGroup({
    required this.id,
    required this.name,
    required Set<String> nodeIds,
    required Set<String> noteIds,
    this.visible = true,
  }) : nodeIds = Set.unmodifiable(nodeIds),
       noteIds = Set.unmodifiable(noteIds);

  final String id, name;
  final Set<String> nodeIds, noteIds;
  final bool visible;

  int get length => nodeIds.length + noteIds.length;

  CanvasFilterGroup copyWith({
    String? name,
    Set<String>? nodeIds,
    Set<String>? noteIds,
    bool? visible,
  }) => CanvasFilterGroup(
    id: id,
    name: name ?? this.name,
    nodeIds: nodeIds ?? this.nodeIds,
    noteIds: noteIds ?? this.noteIds,
    visible: visible ?? this.visible,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'nodeIds': nodeIds.toList()..sort(),
    'noteIds': noteIds.toList()..sort(),
    'visible': visible,
  };

  static List<CanvasFilterGroup> read(Object? data) {
    if (data is! List) return const [];
    final ids = <String>{};
    return [
      for (final item in data)
        if (item is Map &&
            item['id'] is String &&
            (item['id'] as String).isNotEmpty &&
            item['name'] is String &&
            (item['name'] as String).trim().isNotEmpty &&
            ids.add(item['id'] as String))
          CanvasFilterGroup(
            id: item['id'] as String,
            name: item['name'] as String,
            nodeIds: _members(item['nodeIds']),
            noteIds: _members(item['noteIds']),
            visible: item['visible'] != false,
          ),
    ];
  }

  static Set<String> _members(Object? value) => value is List
      ? value.whereType<String>().where((id) => id.isNotEmpty).toSet()
      : const {};
}
