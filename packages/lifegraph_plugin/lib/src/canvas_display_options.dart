import 'canvas_filters.dart';

/// Display preferences and selected filters optionally embedded in a canvas.
class CanvasDisplayOptions {
  const CanvasDisplayOptions({
    this.nodeScale = 1,
    this.grid = true,
    this.straight = false,
    this.animations = true,
    this.labels = true,
    this.details = true,
    this.projectProgress = true,
    this.goalProgress = false,
    this.centerEditedTask = true,
    this.passiveCards = false,
    this.experimentalEngine = false,
    this.focusZoom = .85,
    this.filters = const CanvasFilters(),
  });

  final double nodeScale;
  final bool grid, straight, animations, labels, details;
  final bool projectProgress, goalProgress, centerEditedTask;
  final bool passiveCards;
  final bool experimentalEngine;
  final double focusZoom;
  final CanvasFilters filters;

  static CanvasDisplayOptions? read(Object? data) {
    if (data is! Map) return null;
    const defaults = CanvasDisplayOptions();
    bool flag(String key, bool fallback) =>
        data[key] is bool ? data[key] as bool : fallback;
    double number(String key, double fallback, double min, double max) {
      final value = data[key];
      return value is num && value.isFinite
          ? value.toDouble().clamp(min, max)
          : fallback;
    }

    return CanvasDisplayOptions(
      nodeScale: number('nodeScale', defaults.nodeScale, .8, 1.4),
      focusZoom: number('focusZoom', defaults.focusZoom, .5, 1.5),
      grid: flag('grid', defaults.grid),
      straight: flag('straight', defaults.straight),
      animations: flag('animations', defaults.animations),
      labels: flag('labels', defaults.labels),
      details: flag('details', defaults.details),
      projectProgress: flag('projectProgress', defaults.projectProgress),
      goalProgress: flag('goalProgress', defaults.goalProgress),
      centerEditedTask: flag('centerEditedTask', defaults.centerEditedTask),
      passiveCards: flag('passiveCards', defaults.passiveCards),
      experimentalEngine: flag(
        'experimentalEngine',
        defaults.experimentalEngine,
      ),
      filters: CanvasFilters.read(data['filters']),
    );
  }

  Map<String, Object?> toJson() => {
    'nodeScale': nodeScale,
    'focusZoom': focusZoom,
    'grid': grid,
    'straight': straight,
    'animations': animations,
    'labels': labels,
    'details': details,
    'projectProgress': projectProgress,
    'goalProgress': goalProgress,
    'centerEditedTask': centerEditedTask,
    'passiveCards': passiveCards,
    'experimentalEngine': experimentalEngine,
    'filters': filters.toJson(),
  };

  CanvasDisplayOptions copyWith({
    double? nodeScale,
    double? focusZoom,
    bool? grid,
    bool? straight,
    bool? animations,
    bool? labels,
    bool? details,
    bool? projectProgress,
    bool? goalProgress,
    bool? centerEditedTask,
    bool? passiveCards,
    bool? experimentalEngine,
    CanvasFilters? filters,
  }) => CanvasDisplayOptions(
    nodeScale: nodeScale ?? this.nodeScale,
    focusZoom: focusZoom ?? this.focusZoom,
    grid: grid ?? this.grid,
    straight: straight ?? this.straight,
    animations: animations ?? this.animations,
    labels: labels ?? this.labels,
    details: details ?? this.details,
    projectProgress: projectProgress ?? this.projectProgress,
    goalProgress: goalProgress ?? this.goalProgress,
    centerEditedTask: centerEditedTask ?? this.centerEditedTask,
    passiveCards: passiveCards ?? this.passiveCards,
    experimentalEngine: experimentalEngine ?? this.experimentalEngine,
    filters: filters ?? this.filters,
  );
}
