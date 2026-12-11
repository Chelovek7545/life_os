/// World coordinates at the viewport's center and its zoom factor.
class CanvasCameraState {
  const CanvasCameraState({
    required this.centerX,
    required this.centerY,
    required this.zoom,
  });

  final double centerX, centerY, zoom;

  static CanvasCameraState? read(Object? data) {
    if (data is! Map) return null;
    final x = data['centerX'];
    final y = data['centerY'];
    final scale = data['zoom'];
    if (x is! num ||
        y is! num ||
        scale is! num ||
        !x.isFinite ||
        !y.isFinite ||
        !scale.isFinite ||
        scale <= 0 ||
        !(1 / scale).isFinite) {
      return null;
    }
    return CanvasCameraState(
      centerX: x.toDouble(),
      centerY: y.toDouble(),
      zoom: scale.toDouble(),
    );
  }

  Map<String, Object?> toJson() => {
    'centerX': centerX,
    'centerY': centerY,
    'zoom': zoom,
  };

  bool isCloseTo(CanvasCameraState other) =>
      (centerX - other.centerX).abs() < .0001 &&
      (centerY - other.centerY).abs() < .0001 &&
      (zoom - other.zoom).abs() < 1e-9;

  @override
  bool operator ==(Object other) =>
      other is CanvasCameraState &&
      centerX == other.centerX &&
      centerY == other.centerY &&
      zoom == other.zoom;

  @override
  int get hashCode => Object.hash(centerX, centerY, zoom);
}
