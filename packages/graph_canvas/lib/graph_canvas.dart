/// GraphView — stream-driven graph canvas.
///
/// Data flows in through [GraphView.nodes] (a `Stream<List<GraphNode>>`),
/// user intent flows out through [GraphView.onAction] as [GraphAction]s.
/// The widget never owns your data: it renders snapshots, animates the
/// differences and reports gestures. Requires Dart 3 (sealed classes).
library;

import 'package:notes_api/notes_api.dart' show NoteReference;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'src/labels.dart';
export 'src/labels.dart';
import 'src/spatial_index.dart';
export 'src/spatial_index.dart';
import 'package:flutter/foundation.dart'
    show
        ChangeNotifier,
        ValueListenable,
        defaultTargetPlatform,
        kIsWeb,
        listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker;

part 'src/render_graph_scene.dart';
part 'src/scene_cards.dart';
part 'src/touch_navigation.dart';

// Leave trackpad pan and zoom gestures to InteractiveViewer.
const _objectDragDevices = {
  PointerDeviceKind.touch,
  PointerDeviceKind.mouse,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
  PointerDeviceKind.unknown,
};

// ════════════════════════════════════════════════════════════════════════════
// 1 · Theme & layout
// ════════════════════════════════════════════════════════════════════════════

class GraphViewTheme {
  final List<Color> depthRamp;
  final Color canvas;
  final Color ambientA;
  final Color ambientB;
  final Color gridMinor;
  final Color gridMajor;
  final double gridSpacing;
  final Color surface;
  final Color surfaceHover;
  final Color border;
  final Color text;
  final Color textDim;
  final Color shadow;
  final Color controlsBg;

  const GraphViewTheme({
    required this.depthRamp,
    required this.canvas,
    required this.ambientA,
    required this.ambientB,
    required this.gridMinor,
    required this.gridMajor,
    required this.gridSpacing,
    required this.surface,
    required this.surfaceHover,
    required this.border,
    required this.text,
    required this.textDim,
    required this.shadow,
    required this.controlsBg,
  });

  Color accentFor(int depth) => depthRamp[depth % depthRamp.length];

  Color foregroundOnAccent(Color accent) => canvas.computeLuminance() < .5
      ? const Color(0xFF08161B)
      : (accent.computeLuminance() > .179 ? Colors.black : Colors.white);

  static const deep = GraphViewTheme(
    depthRamp: [
      Color(0xFFFFB454),
      Color(0xFFFF6B5E),
      Color(0xFF34D3A6),
      Color(0xFF58A6FF),
    ],
    canvas: Color(0xFF0B1E24),
    ambientA: Color(0x14FFB454),
    ambientB: Color(0x1234D3A6),
    gridMinor: Color(0xFF1C313A),
    gridMajor: Color(0xFF24404B),
    gridSpacing: 42,
    surface: Color(0xFF152E36),
    surfaceHover: Color(0xFF1D3B45),
    border: Color(0xFF2A4854),
    text: Color(0xFFEAF4F4),
    textDim: Color(0xFF8FA9AD),
    shadow: Color(0x59000000),
    controlsBg: Color(0xCC152E36),
  );

  static const paper = GraphViewTheme(
    depthRamp: [
      Color(0xFFE08A00),
      Color(0xFFE4573D),
      Color(0xFF0FA37F),
      Color(0xFF2E7CD6),
    ],
    canvas: Color(0xFFEEF3F2),
    ambientA: Color(0x1AE08A00),
    ambientB: Color(0x1A0FA37F),
    gridMinor: Color(0xFFD9E3E1),
    gridMajor: Color(0xFFC7D5D2),
    gridSpacing: 42,
    surface: Color(0xFFFFFFFF),
    surfaceHover: Color(0xFFF4F9F8),
    border: Color(0xFFD3DEDB),
    text: Color(0xFF14333C),
    textDim: Color(0xFF6E868C),
    shadow: Color(0x2414333C),
    controlsBg: Color(0xCCFFFFFF),
  );
}

/// Geometry of the graph. Purely structural — colors live in [GraphViewTheme].
class GraphLayout {
  final Size nodeSize;
  final Size noteSize; // дефолтный размер заметки
  final double levelGap; // horizontal parent → child distance
  final double siblingGap; // vertical band step between siblings
  final Size worldSize; // pannable canvas extent

  const GraphLayout({
    this.nodeSize = const Size(176, 68),
    this.noteSize = const Size(212, 150),
    this.levelGap = 236,
    this.siblingGap = 112,
    this.worldSize = const Size(4200, 4200),
  });
}

// ════════════════════════════════════════════════════════════════════════════
// 2 · Data & actions
// ════════════════════════════════════════════════════════════════════════════

/// One node of the graph. The host owns instances; emit fresh objects
/// (see [clone]) so the internal diff can see changes.
class GraphNode {
  final List<String> predecessorIds;
  String? get predecessorId => predecessorIds.firstOrNull;
  final String id;
  final String label;
  final int index; // creation order — drives the boot stagger
  final int depth; // 0 for roots; drives the accent color
  final String? parentId;
  final Size size; // physical footprint of the node
  Offset position; // top-left, world coordinates

  GraphNode({
    required this.id,
    required this.label,
    required this.index,
    required this.depth,
    required this.parentId,
    String? predecessorId,
    Iterable<String>? predecessorIds,
    this.size = const Size(176, 68),
    required this.position,
  }) : predecessorIds = List.unmodifiable(predecessorIds ?? [?predecessorId]);

  GraphNode clone() => GraphNode(
    id: id,
    label: label,
    index: index,
    depth: depth,
    parentId: parentId,
    predecessorIds: predecessorIds,
    size: size,
    position: position,
  );
}

/// Стикеры-заметки на канвасе. Контракт как у [GraphNode]: хост владеет
/// инстансами и эмитит свежие объекты; виджет рендерит и сообщает жесты.
class GraphNote {
  final String id;
  final int index; // порядок создания — стаггер появления и лёгкий наклон
  Size size; // mutable, чтобы поддерживать локальный ресайз
  String text; // содержимое; меняется только через NoteTextChangedAction
  Offset position; // top-left, мировые координаты
  NoteReference? source;
  final bool isReadOnly;

  GraphNote({
    required this.id,
    required this.index,
    this.size = const Size(212, 150),
    this.text = '',
    required this.position,
    this.source,
    this.isReadOnly = false,
  });

  GraphNote clone() => GraphNote(
    id: id,
    index: index,
    size: size,
    text: text,
    position: position,
    source: source,
    isReadOnly: isReadOnly,
  );
}

/// A snapshot of selected canvas objects; node and note IDs are separate.
class GraphSelection {
  GraphSelection({
    Iterable<String> nodeIds = const [],
    Iterable<String> noteIds = const [],
  }) : nodeIds = Set.unmodifiable(nodeIds),
       noteIds = Set.unmodifiable(noteIds);
  final Set<String> nodeIds;
  final Set<String> noteIds;
  int get length => nodeIds.length + noteIds.length;
}

class GraphFrame {
  const GraphFrame({required this.id, required this.bounds, this.label = ''});

  final String id;
  final Rect bounds;
  final String label;

  GraphFrame copyWith({Rect? bounds, String? label}) => GraphFrame(
    id: id,
    bounds: bounds ?? this.bounds,
    label: label ?? this.label,
  );

  Rect resizedBounds(Alignment edge, Offset delta) {
    final (left, right) = _resizeRange(
      bounds.left,
      bounds.right,
      edge.x,
      delta.dx,
      96,
      double.infinity,
    );
    final (top, bottom) = _resizeRange(
      bounds.top,
      bounds.bottom,
      edge.y,
      delta.dy,
      64,
      double.infinity,
    );
    return Rect.fromLTRB(left, top, right, bottom);
  }
}

/// Reports the total displacement from the drag start in canvas coordinates.
typedef GraphFrameDrag = ({ValueChanged<Offset> move, VoidCallback end});

/// Everything the user can ask the host to do. Sealed, so the host handler
/// is an exhaustive `switch`. The widget fires these; it never applies them.
sealed class GraphAction {
  const GraphAction();

  factory GraphAction.createRoot({Offset? at, String? label}) =
      CreateRootAction;
  factory GraphAction.createChild({
    required String parentId,
    Offset? at,
    String? label,
  }) = CreateChildAction;
  factory GraphAction.move({required String id, required Offset to}) =
      MoveAction;
  factory GraphAction.moveEnd({required String id, required Offset to}) =
      MoveEndAction;
  factory GraphAction.remove({required String id}) = RemoveAction;
  factory GraphAction.select(String? id) = SelectAction;
  factory GraphAction.toggleCollapse({
    required String id,
    required bool collapsed,
  }) = ToggleCollapseAction;

  //Экшены заметок
  factory GraphAction.createNote({Offset? at, String? text}) = CreateNoteAction;
  factory GraphAction.noteText({required String id, required String text}) =
      NoteTextChangedAction;
  factory GraphAction.moveNote({required String id, required Offset to}) =
      MoveNoteAction;
  factory GraphAction.moveNoteEnd({required String id, required Offset to}) =
      MoveNoteEndAction;
  factory GraphAction.removeNote({required String id}) = RemoveNoteAction;
  factory GraphAction.selectNote(String? id) = SelectNoteAction;

  // Ресайз заметок
  factory GraphAction.resizeNote({
    required String id,
    required Size size,
    Offset? position,
  }) = ResizeNoteAction;
  factory GraphAction.resizeNoteEnd({
    required String id,
    required Size size,
    Offset? position,
  }) = ResizeNoteEndAction;
}

/// Double-tap on empty canvas. [at] is a suggested top-left position.
class CreateRootAction extends GraphAction {
  final Offset? at;
  final String? label;
  const CreateRootAction({this.at, this.label});
}

/// Tap on a node's plus button. [at] is where the widget drew its ghost.
class CreateChildAction extends GraphAction {
  final String parentId;
  final Offset? at;
  final String? label;
  const CreateChildAction({required this.parentId, this.at, this.label});
}

/// Continuous, high-frequency, safe to drop. Do NOT persist per event —
/// treat it as a live cursor and commit on [MoveEndAction].
class MoveAction extends GraphAction {
  final String id;
  final Offset to;
  const MoveAction({required this.id, required this.to});
}

/// Drag finished (or cancelled). This is the commit point.
class MoveEndAction extends GraphAction {
  final String id;
  final Offset to;
  const MoveEndAction({required this.id, required this.to});
}

/// Long-press / ✕ on a node. Subtree semantics are up to the host.
class RemoveAction extends GraphAction {
  final String id;
  const RemoveAction({required this.id});
}

/// Selection is view-local; this is informational (e.g. for a side panel).
class SelectAction extends GraphAction {
  final String? id;
  const SelectAction(this.id);
}

/// Нода свёрнута/развёрнута. View само прячет поддерево (с анимацией);
/// событие информационное — хост может персистить состояние и позже
/// восстановить его через [GraphView.initiallyCollapsed].
class ToggleCollapseAction extends GraphAction {
  final String id;
  final bool collapsed;
  const ToggleCollapseAction({required this.id, required this.collapsed});
}

/// Создание заметки. Летит из кнопки «стикер» во встроенной панели;
/// [at] — предложенный top-left (центр вьюпорта на момент нажатия).
class CreateNoteAction extends GraphAction {
  final Offset? at;
  final String? text;
  const CreateNoteAction({this.at, this.text});
}

/// Коммит текста заметки: один раз, когда редактирование закончилось
/// (Enter / потеря фокуса). Во время ввода текст — локальный драфт.
class NoteTextChangedAction extends GraphAction {
  final String id;
  final String text;
  const NoteTextChangedAction({required this.id, required this.text});
}

/// Живой драг заметки: высокочастотный, можно дропать.
/// Точка коммита — [MoveNoteEndAction].
class MoveNoteAction extends GraphAction {
  final String id;
  final Offset to;
  const MoveNoteAction({required this.id, required this.to});
}

class MoveNoteEndAction extends GraphAction {
  final String id;
  final Offset to;
  const MoveNoteEndAction({required this.id, required this.to});
}

class RemoveNoteAction extends GraphAction {
  final String id;
  const RemoveNoteAction({required this.id});
}

/// Выделение заметок — view-local; событие информационное.
class SelectNoteAction extends GraphAction {
  final String? id;
  const SelectNoteAction(this.id);
}

/// Живой ресайз заметки: высокочастотный, можно дропать.
class ResizeNoteAction extends GraphAction {
  final String id;
  final Size size;
  final Offset? position;
  const ResizeNoteAction({required this.id, required this.size, this.position});
}

/// Ресайз завершён. Точка коммита.
class ResizeNoteEndAction extends GraphAction {
  final String id;
  final Size size;
  final Offset? position;
  const ResizeNoteEndAction({
    required this.id,
    required this.size,
    this.position,
  });
}

/// What a custom node renderer receives.
class NodeState {
  final GraphNode node;
  final Size size;
  final bool selected;
  final bool canDelete;

  /// Есть ли у ноды дети (для показа шеврона сворачивания).
  final bool hasChildren;

  /// Свёрнута ли нода прямо сейчас.
  final bool collapsed;

  /// Сколько потомков скрыто под свёрнутой нодой (для бейджа «+N»).
  final int hiddenCount;

  final Color accent;
  final VoidCallback select;
  final VoidCallback addChild;
  final VoidCallback remove;

  /// Свернуть/развернуть поддерево этой ноды (с анимацией).
  final VoidCallback toggleCollapse;

  final GestureDragStartCallback dragStart;
  final GestureDragUpdateCallback dragUpdate;
  final GestureDragEndCallback dragEnd;
  final GestureMultiDragStartCallback? startConnection;

  const NodeState({
    required this.node,
    required this.size,
    required this.selected,
    required this.canDelete,
    required this.hasChildren,
    required this.collapsed,
    required this.hiddenCount,
    required this.accent,
    required this.select,
    required this.addChild,
    required this.remove,
    required this.toggleCollapse,
    required this.dragStart,
    required this.dragUpdate,
    required this.dragEnd,
    this.startConnection,
  });
}

typedef NodeWidgetBuilder =
    Widget Function(BuildContext context, NodeState state);

/// Что получает кастомный рендерер заметки.
class NoteState {
  final GraphNote note;
  final Size size;

  /// Актуальный текст: драфт во время редактирования, иначе коммитнутый.
  final String text;

  final bool selected;
  final bool editing;
  final int selectionCount;
  final ValueChanged<Offset>? onSelectionContextMenu;
  final bool canDelete;
  final Color accent;

  final VoidCallback select;
  final VoidCallback beginEdit;

  /// Закоммитить драфт и выйти из режима редактирования.
  final VoidCallback endEdit;

  /// Обновить драфт (view-local, в хост не летит до коммита).
  final ValueChanged<String> updateText;

  final VoidCallback remove;

  final GestureDragStartCallback dragStart;
  final GestureDragUpdateCallback dragUpdate;
  final GestureDragEndCallback dragEnd;

  /// Обновить размер заметки (при изменении через ручки изменения размера).
  final ValueChanged<Size>? onResize;

  /// Завершение изменения размера (коммит).
  final VoidCallback? onResizeEnd;

  /// Starts a resize from the specified edge or corner of the note.
  final Drag? Function(Alignment edge, Offset globalPosition)? startResize;

  const NoteState({
    required this.note,
    required this.size,
    required this.text,
    required this.selected,
    required this.editing,
    required this.canDelete,
    required this.accent,
    required this.select,
    required this.beginEdit,
    required this.endEdit,
    required this.updateText,
    required this.remove,
    required this.dragStart,
    required this.dragUpdate,
    required this.dragEnd,
    this.selectionCount = 1,
    this.onSelectionContextMenu,
    this.onResize,
    this.onResizeEnd,
    this.startResize,
  });
}

typedef NoteWidgetBuilder =
    Widget Function(BuildContext context, NoteState state);

// ════════════════════════════════════════════════════════════════════════════
// 3 · Camera — optional imperative handle
// ════════════════════════════════════════════════════════════════════════════

typedef GraphCameraViewport = ({Offset center, double scale});

abstract class _CameraDelegate {
  void restoreViewport(GraphCameraViewport viewport);
  void fitView({required bool animate});
  void zoomBy(double factor);
  void revealNodeById(String id);
  void editFrameLabel(String id);
  void focusCard(
    String id, {
    required bool note,
    required bool zoom,
    required double zoomScale,
  });
  void centerNodeIn(String id, Rect screenArea);
  Rect? screenBoundsOfNode(String id);
  Rect? get screenViewport;
  Offset? scenePoint(Offset screenPosition);
  Offset? get viewportCenter;
  void setSelectionMode(bool enabled);
  bool isCollapsed(String id);
  void toggleBranch(String id);
}

/// Imperative camera. Safe to call before attach — calls are no-ops.
class GraphViewCamera {
  _CameraDelegate? _delegate;
  final _scale = ValueNotifier<double>(1);
  ValueListenable<double> get scale => _scale;

  bool get isAttached => _delegate != null;

  /// Restores a world-space center and zoom without an animation.
  void restoreViewport(GraphCameraViewport viewport) =>
      _delegate?.restoreViewport(viewport);

  /// Frames all nodes with padding.
  void fitView({bool animate = true}) => _delegate?.fitView(animate: animate);

  /// Zoom around the viewport center.
  void zoomBy(double factor) => _delegate?.zoomBy(factor);

  /// Pans (animated) so the node is inside the viewport.
  void revealNode(String id) => _delegate?.revealNodeById(id);
  void editFrameLabel(String id) => _delegate?.editFrameLabel(id);

  /// Unfolds ancestor branches and centers the card in the viewport.
  /// With [zoom], fits the card at up to [zoomScale] within the viewport.
  void focusCard(
    String id, {
    bool note = false,
    bool zoom = false,
    double zoomScale = 1,
  }) {
    assert(zoomScale.isFinite && zoomScale > 0);
    _delegate?.focusCard(id, note: note, zoom: zoom, zoomScale: zoomScale);
  }

  /// Centers the node within a screen region, zooming out if it needs room.
  void centerNodeIn(String id, Rect screenArea) =>
      _delegate?.centerNodeIn(id, screenArea);

  Rect? screenBoundsOfNode(String id) => _delegate?.screenBoundsOfNode(id);
  Rect? get screenViewport => _delegate?.screenViewport;
  Offset? scenePoint(Offset screenPosition) =>
      _delegate?.scenePoint(screenPosition);
  Offset? get viewportCenter => _delegate?.viewportCenter;
  void setSelectionMode(bool enabled) => _delegate?.setSelectionMode(enabled);
  bool isCollapsed(String id) => _delegate?.isCollapsed(id) ?? false;
  void toggleBranch(String id) => _delegate?.toggleBranch(id);
}

// ════════════════════════════════════════════════════════════════════════════
// 4 · GraphView
// ════════════════════════════════════════════════════════════════════════════

class GraphView extends StatefulWidget {
  /// Source of truth. Must emit the FULL node list on every event and
  /// deliver the current state on listen (drift `.watch()` and rxdart
  /// `BehaviorSubject` both behave this way).
  ///
  /// ВАЖНО для сворачивания: стрим должен продолжать отдавать и скрытые
  /// ветки — view прячет их сам, а при разворачивании данные нужны на месте.
  final Stream<List<GraphNode>> nodes;

  /// Опциональный поток заметок — тот же контракт, что у [nodes].
  final Stream<List<GraphNote>>? notes;
  final NoteWidgetBuilder? noteBuilder;
  final ValueListenable<List<GraphFrame>>? frames;
  final GraphFrameDrag? Function(String id)? startFrameDrag;
  final GraphFrameDrag? Function(String id, Alignment edge)? startFrameResize;
  final void Function(GraphFrame frame, Offset globalPosition)?
  onFrameContextMenu;
  final void Function(String id, String label)? onFrameLabelSubmitted;

  /// User intent. Wire it to your store/bloc/repository.
  final ValueChanged<GraphAction>? onAction;
  final void Function(GraphSelection selection, Offset position)?
  onSelectionContextMenu;
  final void Function(Offset globalPosition, Offset canvasPosition)?
  onBackgroundContextMenu;

  /// The host opts nodes in and decides which drops request a connection.
  final bool Function(String sourceId)? canStartConnection;
  final bool Function(String sourceId, String targetId)? canConnect;
  final void Function(String sourceId, String targetId)? onConnect;

  final GraphViewTheme theme;
  final GraphLayout layout;
  final GraphViewCamera? camera;
  final GraphCameraViewport? initialViewport;
  final ValueChanged<GraphCameraViewport>? onViewportChanged;
  final NodeWidgetBuilder? nodeBuilder;
  final CustomPainter? Function(BuildContext, NodeState)? nodePainterBuilder;

  /// Opts supported presentations into the shared interactive drawing layer.
  final GraphSceneCard? Function(CustomPainter)? sceneCardAdapter;
  final Object? Function(String id)? nodeContentRevision;
  final Object? noteContentRevision;
  final bool showControls;
  final bool showGrid;
  final bool straightEdges;

  /// Controls card and branch transitions. Camera movement follows the
  /// platform's reduced-motion preference independently.
  final bool animateTransitions;

  /// Allows the camera and cards to move past the bounds of [layout].
  final bool unbounded;

  /// Lets the camera receive drags that start over cards and notes.
  final bool panTool;
  final bool doubleTapCreatesRoot;
  final bool longPressDeletes;

  /// Кнопка удаления (×) на заметках и long-press удаление заметок.
  /// Отдельный флаг: [longPressDeletes] управляет только нодами.
  final bool notesDeletable;
  final double minScale;
  final double maxScale;

  /// Ноды, которые стартуют свёрнутыми (поддеревья скрыты сразу).
  /// Используйте, чтобы восстановить сохранённое состояние.
  final Set<String> initiallyCollapsed;

  /// How long an optimistic ghost waits for the real node before fading out.
  final Duration ghostTimeout;

  const GraphView({
    super.key,
    required this.nodes,
    this.onAction,
    this.onSelectionContextMenu,
    this.onBackgroundContextMenu,
    this.canStartConnection,
    this.canConnect,
    this.onConnect,
    this.theme = GraphViewTheme.deep,
    this.layout = const GraphLayout(),
    this.camera,
    this.initialViewport,
    this.onViewportChanged,
    this.nodeBuilder,
    this.nodePainterBuilder,
    this.sceneCardAdapter,
    this.nodeContentRevision,
    this.noteContentRevision,
    this.showControls = true,
    this.showGrid = true,
    this.straightEdges = false,
    this.animateTransitions = true,
    this.unbounded = false,
    this.panTool = false,
    this.doubleTapCreatesRoot = true,
    this.longPressDeletes = true,
    this.notesDeletable = true,
    this.minScale = 0.25,
    this.maxScale = 2.5,
    this.initiallyCollapsed = const {},
    this.ghostTimeout = const Duration(milliseconds: 2500),
    this.notes,
    this.noteBuilder,
    this.frames,
    this.startFrameDrag,
    this.startFrameResize,
    this.onFrameContextMenu,
    this.onFrameLabelSubmitted,
  });

  @override
  State<GraphView> createState() => _GraphViewState();
}

class _CanvasTransformationController extends TransformationController {
  bool _ignorePreviewWheel = false;

  void ignorePreviewWheel() {
    // InteractiveViewer also handles wheel events consumed by nested scrollables.
    // Keep its matrix unchanged for this dispatch; trackpad gestures stay active.
    _ignorePreviewWheel = true;
    scheduleMicrotask(() => _ignorePreviewWheel = false);
  }

  ({Offset viewport, Offset scene})? _pinchAnchor;

  void anchorPinch(Offset viewport) {
    _pinchAnchor ??= (viewport: viewport, scene: toScene(viewport));
  }

  void clearPinchAnchor() => _pinchAnchor = null;

  @override
  set value(Matrix4 matrix) {
    if (_ignorePreviewWheel) {
      return;
    }
    final anchor = _pinchAnchor;
    if (anchor != null) {
      // Keep the anchor during updates and InteractiveViewer's zoom inertia.
      final delta =
          anchor.viewport - MatrixUtils.transformPoint(matrix, anchor.scene);
      matrix = Matrix4.translationValues(delta.dx, delta.dy, 0)
        ..multiply(matrix);
    }
    super.value = matrix;
  }
}

class _GraphViewState extends State<GraphView>
    with TickerProviderStateMixin
    implements _CameraDelegate {
  final _CanvasTransformationController _ctrl =
      _CanvasTransformationController();
  final GlobalKey _viewerKey = GlobalKey();
  bool _touchCameraActive = false;
  final _zoom = ValueNotifier<double>(1);
  final _motion = ValueNotifier<int>(0);
  final _tooltipsVisible = ValueNotifier(true);
  Timer? _tooltipIdle;
  double _canvasMinScale = .01;
  double get _minScale => widget.unbounded
      ? math.min(widget.minScale, _canvasMinScale)
      : widget.minScale;
  final Map<String, GraphNode> _nodes = {};
  final Map<String, Widget> _nodeContents = {};
  final Map<String, Object> _nodeContentKeys = {};
  final Map<String, _Visual> _nodeVisuals = {};
  final _nodeIndex = GraphSpatialIndex<String>();
  final _noteIndex = GraphSpatialIndex<String>();
  final _frameIndex = GraphSpatialIndex<String>();
  final _edgeIndex = GraphSpatialIndex<(String, String, bool)>();
  Map<(String, String, bool), _EdgeSpec>? _edgeSpecs;
  final _incidentEdges = <String, Set<(String, String, bool)>>{};
  final _dirtyEdgeNodes = <String>{};
  final _revealEdgeKeys = <String, Set<(String, String, bool)>>{};
  final _hiddenCounts = <String, int>{};
  List<GraphFrame>? _indexedFrames;
  final _framesById = <String, GraphFrame>{};
  Rect? _renderWindow;
  double? _renderWindowScale;
  Widget? _worldContent;
  Object? _worldKey;
  String? _selectedId;
  final _paintedConnectionDrags = <String, Drag>{};
  final _paintedNodes = <String, (Object, CustomPainter?, GraphSceneCard?)>{};
  final Set<String> _selectedNodes = {};
  final Set<String> _selectedNotes = {};
  final Map<(bool, String), bool> _tapModifiers = {};
  final Map<String, Offset> _groupNodes = {};
  final Map<String, Offset> _groupNotes = {};
  final FocusNode _selectionFocus = FocusNode();
  bool _selectionMode = false;
  bool _selectionModifier = false;
  Offset? _selectionAnchor;
  Offset? _selectionPoint;
  _ConnectionDrag? _connection;
  Set<String> _frameNodes = {};
  Set<String> _frameNotes = {};
  Offset _groupStart = Offset.zero;
  ({String id, Offset start, GraphFrameDrag drag})? _frameDrag;
  List<GraphFrame> get _frames => widget.frames?.value ?? const [];
  final _frameLabelController = TextEditingController();
  final _frameLabelFocus = FocusNode();
  String? _editingFrameId;

  StreamSubscription<List<GraphNode>>? _sub;

  final List<_Ghost> _ghosts = [];
  int _ghostSeq = 0;

  late final AnimationController _revealCtrl;
  late final CurvedAnimation _revealCurved;
  final Map<String, double> _reveals = {};

  late final AnimationController _flyCtrl;
  Animation<Matrix4>? _flyAnim;

  bool _booted = false;
  bool _firstEmit = false;

  // ── Notes ────────────────────────────────────────────────────────────────
  final Map<String, GraphNote> _notes = {};
  final Map<String, Widget> _noteContents = {};
  final Map<String, Object> _noteContentKeys = {};
  StreamSubscription<List<GraphNote>>? _subNotes;
  String? _selectedNoteId;
  String? _resizingNoteId;
  String? _editingNoteId;
  final Map<String, String> _noteDrafts = {}; // noteId -> драфт текста
  bool _firstNotesEmit = false;
  bool _bootStarted = false;
  bool _cameraReady = false;
  Size? _viewportSize;

  // ── Collapse / fold state ────────────────────────────────────────────────
  final Set<String> _collapsed = {}; // id свёрнутых нод
  final Map<String, double> _suck = {}; // прогресс сворачивания 0..1
  final Map<String, double> _suckFrom = {}; // откуда стартовала анимация
  final Map<String, double> _suckTo = {}; // куда идёт
  final Map<String, Offset> _suckOrigin = {}; // точка «всасывания» (центр ноды)
  Map<String, List<String>> _childrenIdx = {}; // parentId -> [childId]
  late final AnimationController _foldCtrl;
  late final CurvedAnimation _foldCurved;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nodeContents.clear();
    _nodeContentKeys.clear();
    _noteContents.clear();
    _noteContentKeys.clear();
  }

  @override
  void initState() {
    super.initState();
    widget.camera?._delegate = this;
    _frameLabelFocus.addListener(() {
      if (!_frameLabelFocus.hasFocus) _finishFrameLabel();
    });

    _collapsed.addAll(widget.initiallyCollapsed);

    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _revealCurved = CurvedAnimation(
      parent: _revealCtrl,
      curve: Curves.easeOutCubic,
    );
    _revealCtrl.addListener(_onRevealTick);

    _foldCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _foldCurved = CurvedAnimation(
      parent: _foldCtrl,
      curve: Curves.easeInOutCubic,
    );
    _foldCtrl.addListener(_onFoldTick);

    _flyCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _ctrl.addListener(_publishScale);

    _subscribe(widget.nodes);
    _subscribeNotes(widget.notes);
  }

  @override
  void didUpdateWidget(covariant GraphView old) {
    super.didUpdateWidget(old);
    if (old.theme != widget.theme ||
        old.straightEdges != widget.straightEdges ||
        old.unbounded != widget.unbounded) {
      _edgeSpecs = null;
    }
    if (old.unbounded && !widget.unbounded) _ctrl.clearPinchAnchor();
    if (widget.panTool && !old.panTool) {
      _selectionAnchor = null;
      _selectionPoint = null;
      _connection = null;
      if (_editingNoteId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.panTool) _commitNoteEdit();
        });
      }
    }
    if (old.camera != widget.camera) {
      old.camera?._delegate = null;
      widget.camera?._delegate = this;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _publishScale();
      });
    }
    if (old.animateTransitions && !widget.animateTransitions) {
      if (_foldCtrl.isAnimating) _foldCtrl.value = 1;
      _reveals.clear();
      _booted = true;
    }
    if (old.nodes != widget.nodes) {
      for (final entry in _paintedNodes.values) {
        if (entry.$2 case final ChangeNotifier painter) {
          painter.dispose();
        }
      }
      _paintedNodes.clear();
      _paintedConnectionDrags.clear();
      _tapModifiers.clear();
      _selectedNodes.clear();
      _selectedNotes.clear();
      _selectionAnchor = null;
      _selectionPoint = null;
      _connection = null;
      _groupNodes.clear();
      _groupNotes.clear();
      _nodes.clear();
      _nodeContents.clear();
      _nodeContentKeys.clear();
      _nodeVisuals.clear();
      _nodeIndex.clear();
      _edgeSpecs = null;
      _reveals.clear();
      _ghosts.clear();
      _selectedId = null;
      _firstEmit = false;
      _booted = false;
      _bootStarted = false;
      _cameraReady = false;
      _collapsed
        ..clear()
        ..addAll(widget.initiallyCollapsed);
      _suck.clear();
      _suckFrom.clear();
      _suckTo.clear();
      _suckOrigin.clear();
      _childrenIdx = {};
      _subscribe(widget.nodes);
    }
    if (old.notes != widget.notes) {
      _selectedNotes.clear();
      _groupNotes.clear();
      _notes.clear();
      _noteContents.clear();
      _noteContentKeys.clear();
      _noteIndex.clear();
      _noteDrafts.clear();
      _selectedNoteId = null;
      _editingNoteId = null;
      _resizingNoteId = null;
      _firstNotesEmit = false;
      _subscribeNotes(widget.notes);
      _restoreCardTooltipsWhenIdle();
    }
  }

  void _publishScale() {
    _hideCardTooltips();
    _restoreCardTooltipsWhenIdle();
    final scale = _ctrl.value.getMaxScaleOnAxis();
    _zoom.value = scale;
    widget.camera?._scale.value = scale;
    if (_cameraReady && widget.onViewportChanged != null) {
      final center = viewportCenter;
      if (center != null) {
        widget.onViewportChanged!((
          center: center,
          scale: _ctrl.value.getMaxScaleOnAxis(),
        ));
      }
    }
  }

  bool get _movingCards =>
      _groupNodes.isNotEmpty ||
      _groupNotes.isNotEmpty ||
      _frameDrag != null ||
      _resizingNoteId != null;

  void _hideCardTooltips() {
    _tooltipIdle?.cancel();
    _tooltipsVisible.value = false;
  }

  void _restoreCardTooltipsWhenIdle() {
    _tooltipIdle?.cancel();
    _tooltipIdle = Timer(const Duration(milliseconds: 150), () {
      if (mounted && !_movingCards) _tooltipsVisible.value = true;
    });
  }

  @override
  void dispose() {
    widget.camera?._delegate = null;
    _editingFrameId = null;
    _frameLabelFocus.dispose();
    _frameLabelController.dispose();
    _selectionFocus.dispose();
    _sub?.cancel();
    for (final entry in _paintedNodes.values) {
      if (entry.$2 case final ChangeNotifier painter) painter.dispose();
    }
    _paintedNodes.clear();
    _revealCtrl.dispose();
    _foldCtrl.dispose();
    _flyCtrl.dispose();
    _ctrl.dispose();
    _zoom.dispose();
    _motion.dispose();
    _tooltipIdle?.cancel();
    _tooltipsVisible.dispose();
    _subNotes?.cancel();
    super.dispose();
  }

  void _subscribe(Stream<List<GraphNode>> stream) {
    _sub?.cancel();
    _sub = stream.listen(
      _onEmit,
      onError: (Object e) => debugPrint('GraphView: stream error: $e'),
    );
  }

  void _bootOnce() {
    if (_bootStarted) return;
    _bootStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialViewport case final viewport?) {
        restoreViewport(viewport);
      } else if (_nodes.isNotEmpty || _notes.isNotEmpty) {
        fitView(animate: false);
      }
      _cameraReady = true;
      _publishScale();
      if (!widget.animateTransitions) {
        setState(() => _booted = true);
        return;
      }
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        _revealCtrl.forward();
        setState(() => _booted = true);
      });
    });
  }

  void _subscribeNotes(Stream<List<GraphNote>>? stream) {
    _subNotes?.cancel();
    _subNotes = null;
    if (stream == null) return;
    _subNotes = stream.listen(
      _onNotesEmit,
      onError: (Object e) => debugPrint('GraphView: notes stream error: $e'),
    );
  }

  void _onNotesEmit(List<GraphNote> incoming) {
    if (!mounted) return;
    final byId = {for (final n in incoming) n.id: n};
    var changed = false;

    for (final id
        in _notes.keys.where((id) => !byId.containsKey(id)).toList()) {
      _notes.remove(id);
      _noteIndex.remove(id);
      _noteContents.remove(id);
      _noteContentKeys.remove(id);
      _noteDrafts.remove(id);
      if (_editingNoteId == id) _editingNoteId = null;
      if (_resizingNoteId == id) {
        _resizingNoteId = null;
        _restoreCardTooltipsWhenIdle();
      }
      changed = true;
    }

    for (final fresh in byId.values) {
      final existing = _notes[fresh.id];
      final resizing = fresh.id == _resizingNoteId;
      final moving = _groupNotes.containsKey(fresh.id) || resizing;
      if (existing == null) {
        _notes[fresh.id] = fresh;
        changed = true;
      } else if (existing.text != fresh.text ||
          existing.source?.sourceId != fresh.source?.sourceId ||
          existing.source?.path != fresh.source?.path ||
          existing.isReadOnly != fresh.isReadOnly ||
          existing.index != fresh.index ||
          (existing.size != fresh.size && !resizing)) {
        _notes[fresh.id] = fresh;
        // Пока идёт редактирование, текст из хоста не перекрывает драфт.
        if (fresh.id == _editingNoteId) fresh.text = existing.text;
        if (moving) fresh.position = existing.position;
        if (resizing) fresh.size = existing.size;
        changed = true;
      } else if (existing.position != fresh.position && !moving) {
        existing.position = fresh.position;
        changed = true;
      }
    }

    _selectedNotes.removeWhere((id) => !_notes.containsKey(id));
    if (_selectedNoteId != null && !_notes.containsKey(_selectedNoteId)) {
      _selectedNoteId = null;
    }

    if (!_firstNotesEmit) {
      _firstNotesEmit = true;
      _bootOnce();
    }

    if (changed) {
      for (final note in _notes.values) {
        _noteIndex.update(note.id, note.position & note.size);
      }
      setState(() {});
    }
  }

  // ── Diff engine ────────────────────────────────────────────────────────────

  void _onEmit(List<GraphNode> incoming) {
    if (!mounted) return;
    final byId = {for (final n in incoming) n.id: n};
    var changed = false;
    var topologyChanged = false;
    final moved = <String>{};

    for (final id
        in _nodes.keys.where((id) => !byId.containsKey(id)).toList()) {
      _nodes.remove(id);
      _nodeIndex.remove(id);
      _nodeVisuals.remove(id);
      _nodeContents.remove(id);
      _nodeContentKeys.remove(id);
      topologyChanged = true;
      if (_connection?.sourceId == id) _connection = null;
      changed = true;
    }

    for (final fresh in byId.values) {
      final existing = _nodes[fresh.id];
      if (existing == null) {
        _nodes[fresh.id] = fresh;
        topologyChanged = true;
        changed = true;
      } else if (existing.label != fresh.label ||
          existing.size != fresh.size ||
          existing.parentId != fresh.parentId ||
          !listEquals(existing.predecessorIds, fresh.predecessorIds) ||
          existing.depth != fresh.depth ||
          existing.index != fresh.index) {
        _nodes[fresh.id] = fresh;
        topologyChanged |=
            existing.parentId != fresh.parentId ||
            !listEquals(existing.predecessorIds, fresh.predecessorIds);
        moved.add(fresh.id);
        if (_groupNodes.containsKey(fresh.id))
          fresh.position = existing.position;
        changed = true;
      } else if (existing.position != fresh.position &&
          !_groupNodes.containsKey(fresh.id)) {
        existing.position = fresh.position;
        moved.add(fresh.id);
        changed = true;
      }
    }

    _tapModifiers.removeWhere(
      (key, _) =>
          key.$1 ? !_notes.containsKey(key.$2) : !_nodes.containsKey(key.$2),
    );
    _selectedNodes.removeWhere((id) => !_nodes.containsKey(id));
    if (_selectedId != null && !_nodes.containsKey(_selectedId))
      _selectedId = null;

    // Fold bookkeeping: чистим состояние удалённых нод, строим индекс детей.
    _collapsed.removeWhere((id) => !_nodes.containsKey(id));
    _suck.removeWhere((id, _) => !_nodes.containsKey(id));
    _suckFrom.removeWhere((id, _) => !_nodes.containsKey(id));
    _suckTo.removeWhere((id, _) => !_nodes.containsKey(id));
    _suckOrigin.removeWhere((id, _) => !_nodes.containsKey(id));
    if (topologyChanged) {
      _rebuildChildrenIndex();
      _resetGeometry();
    } else {
      for (final id in moved) {
        _invalidateGeometry(id);
      }
    }

    _retireGhosts(byId.values);
    _syncReveals();

    if (!_firstEmit) {
      _firstEmit = true;
      _bootOnce();
    }

    if (changed) setState(() {});
  }

  void _syncReveals() {
    if (!widget.animateTransitions) return;
    final keys = <String>{};
    for (final n in _nodes.values) {
      if (n.parentId != null) keys.add('${n.parentId}>${n.id}');
    }
    final fresh = keys.difference(_reveals.keys.toSet());
    if (fresh.isNotEmpty) {
      for (final k in fresh) {
        _reveals[k] = 0;
      }
      if (_booted) _revealCtrl.forward(from: 0);
    }
    _reveals.removeWhere((k, _) => !keys.contains(k));
  }

  void _onRevealTick() {
    final v = _revealCurved.value;
    var dirty = false;
    for (final k in _reveals.keys) {
      if (_reveals[k]! < 1) {
        _reveals[k] = v;
        for (final edge
            in _revealEdgeKeys[k] ?? const <(String, String, bool)>{}) {
          _refreshEdge(edge);
        }
        dirty = true;
      }
    }
    if (dirty) setState(() {});
  }

  // ── Collapse / expand ──────────────────────────────────────────────────────

  void _rebuildChildrenIndex() {
    _childrenIdx = {};
    _hiddenCounts.clear();
    for (final n in _nodes.values) {
      final p = n.parentId;
      if (p != null) (_childrenIdx[p] ??= <String>[]).add(n.id);
    }
  }

  void _invalidateGeometry(String id) {
    final node = _nodes[id];
    if (node == null) return;
    final visual = _visualOf(node);
    _nodeVisuals[id] = visual;
    _nodeIndex.update(id, visual.rect);
    if (_edgeSpecs != null) _dirtyEdgeNodes.add(id);
  }

  void _resetGeometry() {
    _nodeVisuals.clear();
    _nodeIndex.clear();
    _edgeSpecs = null;
    _dirtyEdgeNodes.clear();
    for (final id in _nodes.keys) {
      _invalidateGeometry(id);
    }
  }

  Offset _centerOf(GraphNode n) =>
      n.position + Offset(n.size.width / 2, n.size.height / 2);

  /// Все потомки ноды (любой глубины). Защита от циклов через [seen].
  List<GraphNode> _descendantsOf(String id) {
    final out = <GraphNode>[];
    final seen = <String>{id};
    final stack = List<String>.of(_childrenIdx[id] ?? const []);
    while (stack.isNotEmpty) {
      final cid = stack.removeLast();
      if (!seen.add(cid)) continue;
      final c = _nodes[cid];
      if (c == null) continue;
      out.add(c);
      final more = _childrenIdx[cid];
      if (more != null) stack.addAll(more);
    }
    return out;
  }

  /// Ближайший свёрнутый предок (null, если нода видима).
  String? _collapsedAncestorOf(GraphNode n) {
    var pid = n.parentId;
    var guard = 0;
    while (pid != null && guard++ < 100000) {
      if (_collapsed.contains(pid)) return pid;
      pid = _nodes[pid]?.parentId;
    }
    return null;
  }

  void _toggleCollapse(GraphNode n) {
    if (_tapModifiers[(false, n.id)] ?? _additive) {
      _selectObject(n.id);
      return;
    }
    _setCollapsed(n, !_collapsed.contains(n.id));
  }

  void _setCollapsed(
    GraphNode n,
    bool collapsing, {
    bool notify = true,
    bool haptic = true,
  }) {
    if (haptic) HapticFeedback.selectionClick();
    if (collapsing) {
      final hidden = _descendantsOf(n.id).map((node) => node.id).toSet();
      _setSelection(_selectedNodes.difference(hidden), {..._selectedNotes});
    }

    final starts = <String, double>{};
    final targets = <String, double>{};

    if (collapsing) {
      final into = _centerOf(n);
      for (final d in _descendantsOf(n.id)) {
        if (_collapsedAncestorOf(d) != null) continue; // уже скрыта глубже
        starts[d.id] = _suck[d.id] ?? 0;
        targets[d.id] = 1;
        _suckOrigin[d.id] = into;
      }
      _collapsed.add(n.id);
    } else {
      _collapsed.remove(n.id);
      for (final d in _descendantsOf(n.id)) {
        if (_collapsedAncestorOf(d) != null)
          continue; // остаётся скрытой другой нодой
        starts[d.id] = _suck[d.id] ?? 1;
        targets[d.id] = 0;
      }
    }

    if (notify) {
      _act(GraphAction.toggleCollapse(id: n.id, collapsed: collapsing));
    }
    if (targets.isEmpty) {
      setState(() {});
      return;
    }

    _suckFrom.addAll(starts);
    _suckTo.addAll(targets);
    starts.forEach((id, v) => _suck.putIfAbsent(id, () => v));
    for (final id in starts.keys) {
      _invalidateGeometry(id);
    }
    if (widget.animateTransitions) {
      _foldCtrl.forward(from: 0);
    } else {
      _foldCtrl.value = 1;
      _onFoldTick();
    }
    setState(() {});
  }

  void _onFoldTick() {
    final t = _foldCurved.value;
    if (_suckTo.isEmpty) return;
    final done = t >= 1.0;
    for (final id in _suckTo.keys.toList()) {
      final from = _suckFrom[id] ?? 0;
      final to = _suckTo[id]!;
      _suck[id] = from + (to - from) * t;
      if (done) {
        if (to <= 0) {
          _suck.remove(id);
          _suckOrigin.remove(id);
        }
        _suckFrom.remove(id);
        _suckTo.remove(id);
      }
      _invalidateGeometry(id);
    }
    if (mounted) setState(() {});
  }

  /// Где и с какой прозрачностью/масштабом рисовать ноду прямо сейчас.
  /// vis == 0 ⇒ нода полностью свёрнута под предка (рисуется невидимой,
  /// чтобы сохранить элемент в дереве и не перезапускать boot-анимации).
  _Visual _visualOf(GraphNode n) {
    final foldedUnder = _collapsedAncestorOf(n);
    final double p = (_suck[n.id] ?? (foldedUnder != null ? 1.0 : 0.0)).clamp(
      0.0,
      1.0,
    );
    if (p >= 1) return _Visual(n.position & n.size, 0);
    if (p <= 0) return _Visual(n.position & n.size, 1);

    Offset? into = _suckOrigin[n.id];
    if (into == null && foldedUnder != null) {
      final host = _nodes[foldedUnder];
      if (host != null) into = _centerOf(host);
    }
    if (into == null) {
      final parent = n.parentId == null ? null : _nodes[n.parentId!];
      if (parent != null) into = _centerOf(parent);
    }
    if (into == null) return _Visual(n.position & n.size, 1 - p);

    final target = Offset(
      into.dx - n.size.width / 2,
      into.dy - n.size.height / 2,
    );
    return _Visual(Offset.lerp(n.position, target, p)! & n.size, 1 - p);
  }

  // ── Ghosts — optimistic placeholders while the host round-trips ────────────

  void _spawnGhost({
    required String? parentId,
    required Offset at,
    required Color accent,
  }) {
    _ghosts.add(
      _Ghost(
        id: 'g${_ghostSeq++}',
        parentId: parentId,
        position: _clamp(at),
        accent: accent,
      ),
    );
    setState(() {});
  }

  void _retireGhosts(Iterable<GraphNode> incoming) {
    if (_ghosts.isEmpty) return;
    final matched = <_Ghost>{};
    for (final g in _ghosts) {
      for (final n in incoming) {
        if (n.parentId == g.parentId &&
            (n.position - g.position).distance < 48) {
          matched.add(g);
          break;
        }
      }
    }
    if (matched.isNotEmpty) {
      _ghosts.removeWhere(matched.contains);
      setState(() {});
    }
  }

  void _ghostGone(_Ghost g) {
    if (_ghosts.remove(g)) setState(() {});
  }

  // ── Actions out ────────────────────────────────────────────────────────────

  void _act(GraphAction a) => widget.onAction?.call(a);

  void _requestChild(GraphNode parent) {
    HapticFeedback.selectionClick();
    // Добавление ребёнка в свёрнутую ноду автоматически разворачивает её.
    if (_collapsed.contains(parent.id)) {
      _setCollapsed(parent, false, notify: false, haptic: false);
    }
    final pos = _childSpot(parent);
    _spawnGhost(
      parentId: parent.id,
      at: pos,
      accent: widget.theme.accentFor(parent.depth + 1),
    );
    _act(GraphAction.createChild(parentId: parent.id, at: pos));
  }

  void _requestRoot(Offset scenePoint) {
    HapticFeedback.selectionClick();
    final ns = widget.layout.nodeSize;
    final at = scenePoint - Offset(ns.width / 2, ns.height / 2);
    _spawnGhost(parentId: null, at: at, accent: widget.theme.accentFor(0));
    _act(GraphAction.createRoot(at: at));
  }

  Offset _childSpot(GraphNode parent) {
    final l = widget.layout;
    final siblings = _nodes.values.where((n) => n.parentId == parent.id).length;
    final band = (siblings + 1) ~/ 2;
    final dy = siblings == 0
        ? 0.0
        : band * l.siblingGap * (siblings.isOdd ? 1 : -1);
    return _clamp(
      Offset(
        parent.position.dx + parent.size.width + l.levelGap,
        parent.position.dy + dy,
      ),
    );
  }

  // ── Dragging: optimistic locally, committed via MoveEndAction ──────────────

  GraphSelection get _selection =>
      GraphSelection(nodeIds: _selectedNodes, noteIds: _selectedNotes);
  bool get _hasSelection =>
      _selectedNodes.isNotEmpty || _selectedNotes.isNotEmpty;
  bool get _additive =>
      HardwareKeyboard.instance.isShiftPressed ||
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;

  void _clearSelection() => _setSelection({}, {});

  void _tapBackground(TapUpDetails details) {
    final position = details.globalPosition;
    if (!_hasSelection && _openFrameAt(_sceneFromGlobal(position), position)) {
      return;
    }
    _clearBackgroundSelection();
  }

  void _tapHandBackground(TapUpDetails details) {
    final point = _sceneFromGlobal(details.globalPosition);
    if (_nodes.values.any((node) {
          final visual = _visualOf(node);
          return visual.vis >= 1 && visual.rect.contains(point);
        }) ||
        _notes.values.any(
          (note) => (note.position & note.size).contains(point),
        )) {
      return;
    }
    _clearBackgroundSelection();
  }

  void _clearBackgroundSelection() {
    _commitNoteEdit();
    _clearSelection();
    setState(() {});
  }

  void _setSelection(Set<String> nodes, Set<String> notes) {
    _selectedNodes
      ..clear()
      ..addAll(nodes);
    _selectedNotes
      ..clear()
      ..addAll(notes);
    _selectedId = _selectedNodes.firstOrNull;
    _selectedNoteId = _selectedNotes.firstOrNull;
    _act(GraphAction.select(_selectedId));
    _act(GraphAction.selectNote(_selectedNoteId));
  }

  void _selectObject(
    String id, {
    bool note = false,
    bool preserveGroup = false,
  }) {
    _commitNoteEdit();
    _selectionFocus.requestFocus();
    final target = note ? _selectedNotes : _selectedNodes;
    final additive = _tapModifiers.remove((note, id)) ?? _additive;
    if (preserveGroup && target.contains(id)) return;
    final nodes = additive ? {..._selectedNodes} : <String>{};
    final notes = additive ? {..._selectedNotes} : <String>{};
    final ids = note ? notes : nodes;
    if (additive && target.contains(id) && !preserveGroup) {
      ids.remove(id);
    } else {
      ids.add(id);
    }
    _setSelection(nodes, notes);
    setState(() {});
  }

  void _contextSelection(Offset position, {String? node, String? note}) {
    if (node != null && !_selectedNodes.contains(node)) {
      _setSelection({node}, {});
    }
    if (note != null && !_selectedNotes.contains(note)) {
      _setSelection({}, {note});
    }
    _commitNoteEdit();
    setState(() {});
    if (_selection.length > 0) {
      widget.onSelectionContextMenu?.call(_selection, position);
    }
  }

  void _contextBackground(Offset globalPosition) {
    final point = _sceneFromGlobal(globalPosition);
    if (widget.frames != null && _selectionBounds()?.contains(point) == true) {
      _contextSelection(globalPosition);
      return;
    }
    if (_openFrameAt(point, globalPosition)) return;
    final menu = widget.onBackgroundContextMenu;
    if (menu == null) {
      _contextSelection(globalPosition);
      return;
    }
    _commitNoteEdit();
    menu(globalPosition, point);
  }

  bool _openFrameAt(Offset point, Offset globalPosition) {
    final menu = widget.onFrameContextMenu;
    if (menu == null) return false;
    for (final frame in _frames.reversed) {
      if (!frame.bounds.contains(point)) continue;
      menu(frame, globalPosition);
      return true;
    }
    return false;
  }

  Rect? _selectionBounds() {
    if (_selectedNodes.length + _selectedNotes.length < 2) return null;
    Rect? bounds;
    for (final rect in [
      for (final id in _selectedNodes)
        if (_nodes[id] case final node?) _visualOf(node).rect,
      for (final id in _selectedNotes)
        if (_notes[id] case final note?) note.position & note.size,
    ]) {
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return bounds;
  }

  bool _canStartConnection(String id) =>
      widget.onConnect != null &&
      widget.canConnect != null &&
      widget.canStartConnection?.call(id) == true;

  Drag? _startConnection(String sourceId, Offset globalPosition) {
    if (_touchCameraActive) return null;
    if (_connection != null || _selectionAnchor != null) return null;
    _commitNoteEdit();
    _selectionFocus.requestFocus();
    final connection = _ConnectionDrag(this, sourceId, globalPosition);
    setState(() => _connection = connection);
    return connection;
  }

  GraphNode? _connectionTarget(String sourceId, Offset globalPosition) {
    if (!_canStartConnection(sourceId)) return null;
    final source = _nodes[sourceId];
    if (source == null || _visualOf(source).vis < 1) return null;
    final viewer = _viewerBox;
    if (viewer == null) return null;
    final local = viewer.globalToLocal(globalPosition);
    if (!(Offset.zero & viewer.size).contains(local)) return null;
    final point = _ctrl.toScene(local);
    final area = Rect.fromCircle(center: point, radius: 1);
    for (final id in _noteIndex.query(area)) {
      final note = _notes[id]!;
      if ((note.position & note.size).contains(point)) return null;
    }
    for (final id in _nodeIndex.query(area).reversed) {
      final node = _nodes[id]!;
      final visual = _nodeVisuals[id]!;
      if (visual.vis < 1 || !visual.rect.contains(point)) continue;
      return sourceId != node.id && widget.canConnect!(sourceId, node.id)
          ? node
          : null;
    }
    return null;
  }

  void _updateConnection(_ConnectionDrag connection, Offset delta) {
    if (!mounted || !identical(_connection, connection)) return;
    setState(() => connection.globalPosition += delta);
  }

  void _finishConnection(_ConnectionDrag connection, {required bool dropped}) {
    if (!mounted || !identical(_connection, connection)) return;
    final target = dropped
        ? _connectionTarget(connection.sourceId, connection.globalPosition)
        : null;
    setState(() => _connection = null);
    if (target != null) widget.onConnect?.call(connection.sourceId, target.id);
  }

  KeyEventResult _selectionKey(FocusNode focus, KeyEvent event) {
    if (!_selectionFocus.hasPrimaryFocus) return KeyEventResult.ignored;
    final modifier = _additive;
    if (modifier != _selectionModifier) {
      setState(() => _selectionModifier = modifier);
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _clearSelection();
      _connection = null;
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _frameStart(DragStartDetails details) {
    _commitNoteEdit();
    _selectionFocus.requestFocus();
    _selectionAnchor = _sceneFromGlobal(details.globalPosition);
    _selectionPoint = _selectionAnchor;
    _frameNodes = _additive ? {..._selectedNodes} : {};
    _frameNotes = _additive ? {..._selectedNotes} : {};
    _setSelection({..._frameNodes}, {..._frameNotes});
    setState(() {});
  }

  void _frameUpdate(DragUpdateDetails details) {
    if (_selectionAnchor == null) return;
    _selectionPoint = _sceneFromGlobal(details.globalPosition);
    final rect = Rect.fromPoints(_selectionAnchor!, _selectionPoint!);
    _setSelection(
      {
        ..._frameNodes,
        for (final id in _nodeIndex.query(rect))
          if (_nodeVisuals[id]!.vis >= 1) id,
      },
      {..._frameNotes, ..._noteIndex.query(rect)},
    );
    setState(() {});
  }

  void _frameEnd() {
    if (_selectionAnchor == null && _selectionPoint == null) return;
    _selectionAnchor = null;
    _selectionPoint = null;
    setState(() {});
  }

  void _startFrameDrag(
    String id,
    DragStartDetails details, {
    Alignment? resizeEdge,
  }) {
    if (_frameDrag != null) return;
    final drag = resizeEdge == null
        ? widget.startFrameDrag?.call(id)
        : widget.startFrameResize?.call(id, resizeEdge);
    if (drag == null) return;
    _commitNoteEdit();
    _selectionFocus.requestFocus();
    _frameDrag = (
      id: id,
      start: _sceneFromGlobal(details.globalPosition),
      drag: drag,
    );
    _hideCardTooltips();
  }

  void _updateFrameDrag(DragUpdateDetails details) {
    final active = _frameDrag;
    if (active == null) return;
    active.drag.move(_sceneFromGlobal(details.globalPosition) - active.start);
  }

  void _endFrameDrag() {
    final active = _frameDrag;
    _frameDrag = null;
    active?.drag.end();
    if (active != null) _restoreCardTooltipsWhenIdle();
  }

  @override
  void editFrameLabel(String id) {
    if (widget.onFrameLabelSubmitted == null) return;
    final frame = _frames.where((frame) => frame.id == id).firstOrNull;
    if (frame == null) return;
    _commitNoteEdit();
    _finishFrameLabel();
    final label = frame.label.isEmpty
        ? GraphCanvasLabel.group.text(context)
        : frame.label;
    _frameLabelController.value = TextEditingValue(
      text: label,
      selection: TextSelection(baseOffset: 0, extentOffset: label.length),
    );
    _ensureVisible(frame.bounds.topLeft + const Offset(24, 20));
    setState(() => _editingFrameId = id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingFrameId == id) _frameLabelFocus.requestFocus();
    });
  }

  void _finishFrameLabel({bool save = true}) {
    final id = _editingFrameId;
    if (!mounted || id == null) return;
    final label = _frameLabelController.text.trim();
    setState(() => _editingFrameId = null);
    _frameLabelFocus.unfocus();
    if (save && label.isNotEmpty) widget.onFrameLabelSubmitted?.call(id, label);
  }

  void _startGroup(String id, DragStartDetails details, {bool note = false}) {
    if (_touchCameraActive) return;
    _selectObject(id, note: note, preserveGroup: true);
    _groupStart = _sceneFromGlobal(details.globalPosition);
    _groupNodes
      ..clear()
      ..addEntries(
        _selectedNodes
            .where(_nodes.containsKey)
            .map((id) => MapEntry(id, _nodes[id]!.position)),
      );
    _groupNotes
      ..clear()
      ..addEntries(
        _selectedNotes
            .where(_notes.containsKey)
            .map((id) => MapEntry(id, _notes[id]!.position)),
      );
    _hideCardTooltips();
    // Pin the dragged objects and bind their live positions for this gesture.
    setState(() {});
  }

  void _updateGroup(DragUpdateDetails details) {
    if (_touchCameraActive) return;
    if (_groupNodes.isEmpty && _groupNotes.isEmpty) return;
    final requested = _sceneFromGlobal(details.globalPosition) - _groupStart;
    final delta = widget.unbounded ? requested : _boundedDrag(requested);
    for (final entry in _groupNodes.entries.toList()) {
      final n = _nodes[entry.key];
      if (n == null) continue;
      n.position = entry.value + delta;
      _invalidateGeometry(n.id);
      _act(GraphAction.move(id: n.id, to: n.position));
    }
    for (final entry in _groupNotes.entries.toList()) {
      final n = _notes[entry.key];
      if (n == null) continue;
      n.position = entry.value + delta;
      _noteIndex.update(n.id, n.position & n.size);
      _act(GraphAction.moveNote(id: n.id, to: n.position));
    }
    _motion.value++;
  }

  Offset _boundedDrag(Offset delta) {
    var minX = double.negativeInfinity, minY = double.negativeInfinity;
    var maxX = double.infinity, maxY = double.infinity;
    void constrain(Offset position, Size size) {
      minX = math.max(minX, 24 - position.dx);
      minY = math.max(minY, 24 - position.dy);
      maxX = math.min(
        maxX,
        widget.layout.worldSize.width - size.width - 24 - position.dx,
      );
      maxY = math.min(
        maxY,
        widget.layout.worldSize.height - size.height - 24 - position.dy,
      );
    }

    for (final entry in _groupNodes.entries) {
      final n = _nodes[entry.key];
      if (n != null) constrain(entry.value, n.size);
    }
    for (final entry in _groupNotes.entries) {
      final n = _notes[entry.key];
      if (n != null) constrain(entry.value, n.size);
    }
    return Offset(delta.dx.clamp(minX, maxX), delta.dy.clamp(minY, maxY));
  }

  void _endGroup() {
    final nodes = _groupNodes.keys.toList(), notes = _groupNotes.keys.toList();
    _groupNodes.clear();
    _groupNotes.clear();
    for (final id in nodes) {
      final n = _nodes[id];
      if (n != null) _act(GraphAction.moveEnd(id: id, to: n.position));
    }
    for (final id in notes) {
      final n = _notes[id];
      if (n != null) _act(GraphAction.moveNoteEnd(id: id, to: n.position));
    }
    _restoreCardTooltipsWhenIdle();
    if (mounted) setState(() {});
  }

  void _dragStart(GraphNode n, DragStartDetails d) => _startGroup(n.id, d);
  void _dragUpdate(GraphNode n, DragUpdateDetails d) => _updateGroup(d);
  void _dragEnd(GraphNode n) => _endGroup();

  Offset _clamp(Offset pos, [Size? size]) {
    if (widget.unbounded) return pos;
    final w = widget.layout.worldSize;
    final ns = size ?? widget.layout.nodeSize;
    return Offset(
      pos.dx.clamp(24, w.width - ns.width - 24),
      pos.dy.clamp(24, w.height - ns.height - 24),
    );
  }

  // ── Notes: создание, редактирование, драг, ресайз ──────────────────────────

  void _requestNote() {
    HapticFeedback.selectionClick();
    final box = _viewerBox;
    if (box == null) return;
    final ns = widget.layout.noteSize;
    final center = _ctrl.toScene(box.size.center(Offset.zero));
    final at = _clamp(center - Offset(ns.width / 2, ns.height / 2), ns);
    _act(GraphAction.createNote(at: at));
  }

  /// Закоммитить драфт (если идёт редактирование) и выйти из него.
  void _commitNoteEdit() {
    final id = _editingNoteId;
    if (id == null) return;
    final note = _notes[id];
    final draft = _noteDrafts.remove(id) ?? note?.text ?? '';
    _editingNoteId = null;
    if (note != null && draft != note.text) {
      _act(GraphAction.noteText(id: id, text: draft));
    }
    setState(() {});
  }

  void _beginNoteEdit(GraphNote n) {
    if (_tapModifiers[(true, n.id)] ?? _additive) {
      _selectObject(n.id, note: true);
      return;
    }
    if (n.isReadOnly) return;
    if (_editingNoteId == n.id) return;
    _commitNoteEdit();
    _editingNoteId = n.id;
    _noteDrafts[n.id] = n.text;
    _setSelection({}, {n.id});
    setState(() {});
  }

  void _updateNoteDraft(GraphNote n, String text) {
    _noteDrafts[n.id] = text;
    setState(() {});
  }

  void _noteSelect(GraphNote n) => _selectObject(n.id, note: true);
  void _noteDragStart(GraphNote n, DragStartDetails d) =>
      _startGroup(n.id, d, note: true);
  void _noteDragUpdate(GraphNote n, DragUpdateDetails d) => _updateGroup(d);
  void _noteDragEnd(GraphNote n) => _endGroup();

  Drag? _startNoteResize(String id, Alignment edge, Offset globalPosition) {
    final note = _notes[id];
    if (note == null || _resizingNoteId != null) return null;
    _resizingNoteId = id;
    _hideCardTooltips();
    _selectObject(id, note: true, preserveGroup: true);
    return _NoteResizeDrag(
      this,
      id,
      edge,
      note.position & note.size,
      _sceneFromGlobal(globalPosition),
    );
  }

  void _noteResizeUpdate(GraphNote n, Size size, {Offset? position}) {
    _hideCardTooltips();
    _resizingNoteId = n.id;
    n.size = size;
    if (position != null) n.position = position;
    _noteIndex.update(n.id, n.position & n.size);
    _act(GraphAction.resizeNote(id: n.id, size: size, position: position));
    setState(() {});
  }

  void _noteResizeEnd(GraphNote n, {Offset? position}) {
    if (_resizingNoteId == n.id) _resizingNoteId = null;
    _act(GraphAction.resizeNoteEnd(id: n.id, size: n.size, position: position));
    _restoreCardTooltipsWhenIdle();
  }

  // ── Camera math ────────────────────────────────────────────────────────────

  RenderBox? get _viewerBox =>
      _viewerKey.currentContext?.findRenderObject() as RenderBox?;

  Offset _sceneFromGlobal(Offset global) {
    final box = _viewerBox;
    if (box == null) return Offset.zero;
    return _ctrl.toScene(box.globalToLocal(global));
  }

  @override
  Offset? scenePoint(Offset screenPosition) =>
      _viewerBox == null ? null : _sceneFromGlobal(screenPosition);

  void _flyTo(Matrix4 target) {
    _ctrl.clearPinchAnchor();
    _flyAnim?.removeListener(_applyFly);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _flyCtrl.stop();
      _ctrl.value = target;
      return;
    }
    _flyAnim = Matrix4Tween(begin: _ctrl.value.clone(), end: target).animate(
      CurvedAnimation(parent: _flyCtrl, curve: Curves.easeInOutCubic),
    )..addListener(_applyFly);
    _flyCtrl.forward(from: 0);
  }

  void _applyFly() => _ctrl.value = _flyAnim!.value;

  @override
  void restoreViewport(GraphCameraViewport viewport) {
    final box = _viewerBox;
    if (box == null ||
        !box.hasSize ||
        box.size.isEmpty ||
        !viewport.center.dx.isFinite ||
        !viewport.center.dy.isFinite ||
        !viewport.scale.isFinite ||
        viewport.scale <= 0) {
      return;
    }
    if (widget.unbounded && viewport.scale < _minScale) {
      setState(() => _canvasMinScale = viewport.scale);
    }
    final scale = viewport.scale.clamp(_minScale, widget.maxScale);
    final translation = box.size.center(Offset.zero) - viewport.center * scale;
    if (!translation.dx.isFinite || !translation.dy.isFinite) return;
    _ctrl.clearPinchAnchor();
    _flyCtrl.stop();
    _ctrl.value = Matrix4.identity()
      ..translateByDouble(translation.dx, translation.dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  @override
  void fitView({required bool animate}) {
    final box = _viewerBox;
    if (box == null ||
        !box.hasSize ||
        box.size.isEmpty ||
        (_nodes.isEmpty && _notes.isEmpty && _frames.isEmpty)) {
      return;
    }

    Rect? rect;
    for (final n in _nodes.values) {
      final r = n.position & n.size;
      rect = rect == null ? r : rect.expandToInclude(r);
    }
    for (final n in _notes.values) {
      final r = n.position & n.size;
      rect = rect == null ? r : rect.expandToInclude(r);
    }
    for (final frame in _frames) {
      rect = rect == null ? frame.bounds : rect.expandToInclude(frame.bounds);
    }
    rect = rect!.inflate(150);

    final vp = box.size;
    final padding = widget.unbounded
        ? math.min(48.0, vp.shortestSide / 10)
        : 0.0;
    final fit = math.min(
      (vp.width - 2 * padding) / rect.width,
      (vp.height - 2 * padding) / rect.height,
    );
    if (!fit.isFinite || fit <= 0) return;
    if (widget.unbounded && fit < _minScale) {
      setState(() => _canvasMinScale = fit);
    }
    final s = fit.clamp(_minScale, 1.1);
    final m = Matrix4.identity()
      ..scaleByDouble(s, s, s, 1)
      ..translateByDouble(
        (vp.width / 2 - s * rect.center.dx) / s,
        (vp.height / 2 - s * rect.center.dy) / s,
        0,
        1,
      );
    if (animate) {
      _flyTo(m);
    } else {
      _ctrl.clearPinchAnchor();
      _flyCtrl.stop();
      _ctrl.value = m;
    }
  }

  @override
  void zoomBy(double f) {
    final box = _viewerBox;
    if (box == null) return;
    final s0 = _ctrl.value.getMaxScaleOnAxis();
    final s1 = (s0 * f).clamp(_minScale, widget.maxScale);
    f = s1 / s0;
    final c = _ctrl.toScene(box.size.center(Offset.zero));
    final around = Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(f, f, f, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
    _flyTo(_ctrl.value.clone()..multiply(around));
  }

  void _ensureVisible(Offset scenePoint) {
    final box = _viewerBox;
    if (box == null) return;
    final vp = box.size;
    final screen = MatrixUtils.transformPoint(_ctrl.value, scenePoint);
    const m = 110.0;
    double dx = 0, dy = 0;
    if (screen.dx < m) dx = m - screen.dx;
    if (screen.dx > vp.width - m) dx = vp.width - m - screen.dx;
    if (screen.dy < m) dy = m - screen.dy;
    if (screen.dy > vp.height - m) dy = vp.height - m - screen.dy;
    if (dx == 0 && dy == 0) return;
    _flyTo(Matrix4.translationValues(dx, dy, 0)..multiply(_ctrl.value));
  }

  @override
  void revealNodeById(String id) {
    final n = _nodes[id];
    if (n == null) return;
    _ensureVisible(n.position + Offset(n.size.width / 2, n.size.height / 2));
  }

  @override
  void focusCard(
    String id, {
    required bool note,
    required bool zoom,
    required double zoomScale,
  }) {
    final box = _viewerBox;
    if (box == null) return;
    final Offset point;
    final Size cardSize;
    if (note) {
      final card = _notes[id];
      if (card == null) return;
      point = (card.position & card.size).center;
      cardSize = card.size;
      _setSelection({}, {id});
    } else {
      final card = _nodes[id];
      if (card == null) return;
      final visited = {id};
      var parent = card.parentId;
      while (parent != null && visited.add(parent)) {
        final branch = _nodes[parent];
        if (branch == null) break;
        if (_collapsed.contains(parent)) {
          _setCollapsed(branch, false, haptic: false);
        }
        parent = branch.parentId;
      }
      point = (card.position & card.size).center;
      cardSize = card.size;
      _setSelection({id}, {});
    }
    setState(() {});
    final scale = _ctrl.value.getMaxScaleOnAxis();
    final fit = math.min(
      box.size.width * .65 / cardSize.width,
      box.size.height * .65 / cardSize.height,
    );
    final targetScale = math
        .min(fit, zoomScale)
        .clamp(_minScale, widget.maxScale);
    _centerCamera(
      point,
      box.size.center(Offset.zero),
      factor: zoom ? targetScale / scale : 1,
    );
  }

  @override
  void centerNodeIn(String id, Rect screenArea) {
    final node = _nodes[id];
    final box = _viewerBox;
    final viewport = screenViewport;
    if (node == null || box == null || viewport == null) return;
    final area = screenArea.intersect(viewport);
    if (area.isEmpty) return;

    final scale = _ctrl.value.getMaxScaleOnAxis();
    final fit = math.min(
      area.width / node.size.width,
      area.height / node.size.height,
    );
    final factor = fit.clamp(math.min(_minScale, scale), scale) / scale;
    _centerCamera(
      (node.position & node.size).center,
      box.globalToLocal(area.center),
      factor: factor,
    );
  }

  void _centerCamera(Offset scene, Offset target, {double factor = 1}) {
    final current = MatrixUtils.transformPoint(_ctrl.value, scene);
    _flyTo(
      Matrix4.translationValues(target.dx, target.dy, 0)
        ..scaleByDouble(factor, factor, factor, 1)
        ..translateByDouble(-current.dx, -current.dy, 0, 1)
        ..multiply(_ctrl.value),
    );
  }

  @override
  Rect? get screenViewport {
    final box = _viewerBox;
    if (box == null || !box.hasSize) return null;
    return Rect.fromPoints(
      box.localToGlobal(Offset.zero),
      box.localToGlobal(box.size.bottomRight(Offset.zero)),
    );
  }

  @override
  Rect? screenBoundsOfNode(String id) {
    final node = _nodes[id];
    final box = _viewerBox;
    if (node == null || box == null) return null;
    final local = MatrixUtils.transformRect(_ctrl.value, _visualOf(node).rect);
    return Rect.fromPoints(
      box.localToGlobal(local.topLeft),
      box.localToGlobal(local.bottomRight),
    );
  }

  @override
  Offset? get viewportCenter {
    final box = _viewerBox;
    return box == null ? null : _ctrl.toScene(box.size.center(Offset.zero));
  }

  @override
  void setSelectionMode(bool enabled) {
    if (_selectionMode != enabled) setState(() => _selectionMode = enabled);
  }

  @override
  bool isCollapsed(String id) => _collapsed.contains(id);

  @override
  void toggleBranch(String id) {
    final node = _nodes[id];
    if (node != null) _setCollapsed(node, !_collapsed.contains(id));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  Widget _worldGestures({required Size size, required Widget child}) =>
      MouseRegion(
        cursor: widget.panTool ? SystemMouseCursors.grab : MouseCursor.defer,
        child: ExcludeFocus(
          excluding: widget.panTool,
          child: GestureDetector(
            onTapUp: widget.panTool && _hasSelection
                ? _tapHandBackground
                : null,
            child: AbsorbPointer(
              absorbing: widget.panTool,
              child: SizedBox.fromSize(size: size, child: child),
            ),
          ),
        ),
      );

  List<_EdgeSpec> _buildEdges(GraphViewTheme theme, Rect? window) {
    if (_edgeSpecs == null) _createEdges(theme);
    for (final id in _dirtyEdgeNodes) {
      for (final edge
          in _incidentEdges[id] ?? const <(String, String, bool)>{}) {
        _refreshEdge(edge);
      }
    }
    _dirtyEdgeNodes.clear();
    return [
      for (final key in _edgeIndex.query(window))
        if (_edgeSpecs![key] case final edge?)
          if (edge.alpha > .01) edge,
    ];
  }

  void _refreshEdge((String, String, bool) key) {
    final from = _nodes[key.$1];
    final to = _nodes[key.$2];
    if (from == null || to == null || _edgeSpecs == null) return;
    final vf = _nodeVisuals[from.id] ?? _visualOf(from);
    final vt = _nodeVisuals[to.id] ?? _visualOf(to);
    final edge = _EdgeSpec(
      from,
      to,
      widget.theme.accentFor(from.depth),
      widget.theme.accentFor(to.depth),
      _reveals['${from.id}>${to.id}'] ?? 1,
      math.min(vf.vis, vt.vis),
      vf.rect,
      vt.rect,
      key.$3,
    );
    _edgeSpecs![key] = edge;
    _edgeIndex.update(
      key,
      edge.rectFrom.expandToInclude(edge.rectTo).inflate(80),
    );
  }

  void _createEdges(GraphViewTheme theme) {
    _edgeSpecs = {};
    _edgeIndex.clear();
    _incidentEdges.clear();
    _revealEdgeKeys.clear();
    for (final n in _nodes.values) {
      for (final (id, sequence) in [
        (n.parentId, false),
        for (final predecessor in n.predecessorIds) (predecessor, true),
      ]) {
        final from = _nodes[id];
        if (from == null) continue;
        final key = (from.id, n.id, sequence);
        (_incidentEdges[from.id] ??= {}).add(key);
        (_incidentEdges[n.id] ??= {}).add(key);
        (_revealEdgeKeys['${from.id}>${n.id}'] ??= {}).add(key);
        _refreshEdge(key);
      }
    }
  }

  Widget _buildViewer(BuildContext context, bool frameEnabled) =>
      _CanvasTouchNavigation(
        view: this,
        child: _buildInteractiveViewer(context, frameEnabled),
      );

  Widget _buildInteractiveViewer(BuildContext context, bool frameEnabled) {
    final connection = _connection;
    final panEnabled =
        _editingNoteId == null && !frameEnabled && connection == null;
    final scaleEnabled = _selectionAnchor == null && connection == null;
    final source = _nodes[connection?.sourceId];
    GraphNode? target;
    (Offset, Offset, Color)? preview;
    if (connection != null && source != null) {
      target = _connectionTarget(source.id, connection.globalPosition);
      preview = (
        _edgeStart(_visualOf(source).rect),
        target == null
            ? _sceneFromGlobal(connection.globalPosition)
            : _edgeEnd(_visualOf(target).rect),
        widget.theme.accentFor(source.depth),
      );
    }
    if (!widget.unbounded) {
      return InteractiveViewer(
        key: _viewerKey,
        panEnabled: panEnabled,
        transformationController: _ctrl,
        constrained: false,
        scaleEnabled: scaleEnabled,
        minScale: _minScale,
        maxScale: widget.maxScale,
        child: _buildWorld(
          context,
          frameEnabled: frameEnabled,
          target: target,
          preview: preview,
        ),
      );
    }

    final viewer = InteractiveViewer.builder(
      key: _viewerKey,
      boundaryMargin: const EdgeInsets.all(double.infinity),
      panEnabled: panEnabled,
      transformationController: _ctrl,
      scaleEnabled: scaleEnabled,
      minScale: _minScale,
      maxScale: widget.maxScale,
      onInteractionStart: (details) {
        _flyCtrl.stop();
        if (details.kind != PointerDeviceKind.trackpad) {
          _ctrl.clearPinchAnchor();
        }
      },
      builder: (context, viewport) {
        final scale = _ctrl.value.getMaxScaleOnAxis();
        // Move the render window with the camera without moving stored cards.
        final viewportBounds = Rect.fromLTRB(
          viewport.point0.x,
          viewport.point0.y,
          viewport.point2.x,
          viewport.point2.y,
        );
        final needed = viewportBounds.inflate(64 / scale);
        var window = _renderWindow;
        // Keep the buffered world during small zoom steps. On a substantial
        // zoom-in, shrink it so distant cards do not stay mounted indefinitely.
        if (window == null ||
            scale > _renderWindowScale! * 1.25 ||
            window.left > needed.left ||
            window.top > needed.top ||
            window.right < needed.right ||
            window.bottom < needed.bottom) {
          window = viewportBounds.inflate(128 / scale);
          _renderWindow = window;
          _renderWindowScale = scale;
        }
        return Transform.translate(
          offset: window.topLeft,
          child: _buildWorld(
            context,
            frameEnabled: frameEnabled,
            target: target,
            preview: preview,
            window: window,
          ),
        );
      },
    );
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows)
      return viewer;
    return Listener(
      onPointerPanZoomStart: (_) => _ctrl.clearPinchAnchor(),
      onPointerPanZoomUpdate: (event) {
        // Windows includes the native zoom's translation in pan. The event
        // position itself stays at the cursor where the gesture started.
        if (scaleEnabled && event.scale != 1) {
          _flyCtrl.stop();
          _ctrl.anchorPinch(event.localPosition);
        }
      },
      child: viewer,
    );
  }

  Widget _buildWorld(
    BuildContext context, {
    required bool frameEnabled,
    required GraphNode? target,
    required (Offset, Offset, Color)? preview,
    Rect? window,
  }) {
    final key = (window, frameEnabled, target?.id, preview, _frames);
    if (_worldContent != null && _worldKey == key) return _worldContent!;
    _worldKey = key;
    return _worldContent = ValueListenableBuilder<bool>(
      valueListenable: _tooltipsVisible,
      child: _composeWorld(
        context,
        frameEnabled: frameEnabled,
        target: target,
        preview: preview,
        window: window,
      ),
      builder: (context, visible, child) =>
          TooltipVisibility(visible: visible, child: child!),
    );
  }

  Widget _nodeContent(GraphNode node, bool collapsed, Widget Function() build) {
    final key = (
      node,
      node.position,
      node.size,
      _selectedNodes.contains(node.id),
      collapsed,
      _childrenIdx[node.id]?.isNotEmpty ?? false,
      collapsed
          ? _hiddenCounts.putIfAbsent(
              node.id,
              () => _descendantsOf(node.id).length,
            )
          : 0,
      widget.theme,
      widget.nodeBuilder,
      widget.longPressDeletes,
      _canStartConnection(node.id),
      widget.nodeContentRevision?.call(node.id),
    );
    if (_nodeContentKeys[node.id] != key) {
      _nodeContentKeys[node.id] = key;
      _nodeContents[node.id] = Semantics(
        container: true,
        explicitChildNodes: true,
        child: build(),
      );
    }
    return _nodeContents[node.id]!;
  }

  Widget _noteContent(GraphNote note, Widget Function() build) {
    final key = (
      note,
      note.position,
      note.size,
      _noteDrafts[note.id] ?? note.text,
      _selectedNotes.contains(note.id),
      _editingNoteId == note.id,
      _selectedNodes.length + _selectedNotes.length,
      widget.notesDeletable,
      widget.theme,
      widget.noteBuilder,
      widget.noteContentRevision,
    );
    if (_noteContentKeys[note.id] != key) {
      _noteContentKeys[note.id] = key;
      _noteContents[note.id] = Semantics(
        container: true,
        explicitChildNodes: true,
        child: build(),
      );
    }
    return _noteContents[note.id]!;
  }

  List<GraphFrame> _visibleFrames(Rect? window) {
    final frames = _frames;
    if (!identical(_indexedFrames, frames)) {
      _indexedFrames = frames;
      _frameIndex.clear();
      _framesById.clear();
      for (final frame in frames) {
        _framesById[frame.id] = frame;
        _frameIndex.update(frame.id, frame.bounds);
      }
    }
    return [
      for (final id in _frameIndex.query(
        window,
        pinned: [?_frameDrag?.id, ?_editingFrameId],
      ))
        _framesById[id]!,
    ];
  }

  Widget _composeWorld(
    BuildContext context, {
    required bool frameEnabled,
    required GraphNode? target,
    required (Offset, Offset, Color)? preview,
    Rect? window,
  }) {
    final theme = widget.theme;
    final ns = widget.layout.nodeSize;
    final origin = window?.topLeft ?? Offset.zero;
    _noteContents.removeWhere((id, _) {
      final note = _notes[id];
      final remove =
          note == null ||
          (window != null &&
              !window.overlaps(note.position & note.size) &&
              !_groupNotes.containsKey(id) &&
              _editingNoteId != id &&
              _resizingNoteId != id);
      if (remove) _noteContentKeys.remove(id);
      return remove;
    });
    final frames = _visibleFrames(window);

    // Слой нод с учётом сворачивания: лерп позиции к центру свёрнутой ноды,
    // масштаб и прозрачность по прогрессу.
    final nodeLayer = <Widget>[];
    final sceneCards = <String, _SceneCardEntry>{};
    final builder = widget.nodePainterBuilder;
    final adapter = widget.sceneCardAdapter;
    final paintStyle = builder == null
        ? null
        : (
            widget.theme,
            Theme.of(context),
            DefaultTextStyle.of(context).style,
            MediaQuery.boldTextOf(context),
            MediaQuery.textScalerOf(context),
            Localizations.maybeLocaleOf(context),
            Directionality.of(context),
            builder,
            adapter,
          );
    final visibleNodes = <String>{};
    for (final id in _nodeIndex.query(window, pinned: _groupNodes.keys)) {
      final n = _nodes[id]!;
      final v = _nodeVisuals.putIfAbsent(n.id, () => _visualOf(n));
      if (window != null &&
          !window.overlaps(v.rect) &&
          !_groupNodes.containsKey(n.id)) {
        continue;
      }
      final isCollapsed = _collapsed.contains(n.id);
      visibleNodes.add(n.id);
      final state = NodeState(
        node: n,
        size: n.size,
        selected: _selectedNodes.contains(n.id),
        canDelete: widget.longPressDeletes,
        hasChildren: _childrenIdx[n.id]?.isNotEmpty ?? false,
        collapsed: isCollapsed,
        hiddenCount: isCollapsed
            ? _hiddenCounts.putIfAbsent(n.id, () => _descendantsOf(n.id).length)
            : 0,
        accent: theme.accentFor(n.depth),
        select: () => _selectObject(n.id),
        addChild: () => _requestChild(n),
        remove: () {
          HapticFeedback.mediumImpact();
          _act(GraphAction.remove(id: n.id));
        },
        toggleCollapse: () => _toggleCollapse(n),
        dragStart: (d) => _dragStart(n, d),
        dragUpdate: (d) => _dragUpdate(n, d),
        dragEnd: (_) => _dragEnd(n),
        startConnection: _canStartConnection(n.id)
            ? (d) => _startConnection(n.id, d)
            : null,
      );
      final CustomPainter? painter;
      if (builder != null) {
        final key = (
          paintStyle,
          n.label,
          n.size,
          n.depth,
          n.parentId,
          isCollapsed,
          state.hasChildren,
          state.hiddenCount,
          state.startConnection != null,
          adapter != null && state.selected,
          widget.nodeContentRevision?.call(n.id),
        );
        var entry = _paintedNodes[n.id];
        if (entry == null || entry.$1 != key) {
          if (entry?.$2 case final ChangeNotifier painter) painter.dispose();
          final drawing = builder(context, state);
          entry = (
            key,
            drawing,
            drawing == null ? null : adapter?.call(drawing),
          );
          _paintedNodes[n.id] = entry;
        }
        if (entry.$3 case final card?) {
          sceneCards[id] = (state: state, card: card);
          continue;
        }
        painter =
            adapter == null &&
                v.vis == 1 &&
                (_paintedConnectionDrags.containsKey(id) ||
                    ((_connection?.sourceId != id) &&
                        (!_selectedNodes.contains(id) ||
                            _groupNodes.containsKey(id))))
            ? entry.$2
            : null;
      } else {
        painter = null;
      }
      final regions =
          painter?.semanticsBuilder?.call(n.size) ??
          const <CustomPainterSemantics>[];
      nodeLayer.add(
        _SceneSlot(
          key: ValueKey(n.id),
          painter: painter,
          position: v.rect.topLeft - origin,
          extent: n.size,
          visibility: v.vis,
          dragPosition: _groupNodes.containsKey(id)
              ? () => (_nodeVisuals[id]?.rect.topLeft ?? n.position) - origin
              : null,
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: painter != null
                ? Listener(
                    onPointerDown: (event) {
                      _tapModifiers[(false, id)] = _additive;
                    },
                    child: Semantics(
                      key: ValueKey('painted-node:$id'),
                      label: n.label,
                      onTap: state.select,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        supportedDevices: _objectDragDevices,
                        onTapUp: (details) {
                          for (final region in regions.reversed) {
                            if (region.rect.contains(details.localPosition) &&
                                region.properties.onTap != null) {
                              region.properties.onTap!();
                              return;
                            }
                          }
                          state.select();
                        },
                        onDoubleTap: state.hasChildren || state.collapsed
                            ? state.toggleCollapse
                            : null,
                        onLongPress: () {
                          final edit =
                              regions.firstOrNull?.properties.onLongPress;
                          if (edit != null) {
                            edit();
                          } else {
                            state.select();
                          }
                        },
                        dragStartBehavior: DragStartBehavior.down,
                        onPanStart: (details) {
                          if (details.localPosition.dx >= n.size.width - 23 &&
                              (details.localPosition.dy - n.size.height / 2)
                                      .abs() <=
                                  16 &&
                              state.startConnection != null) {
                            final drag = state.startConnection!(
                              details.globalPosition,
                            );
                            if (drag != null) {
                              _paintedConnectionDrags[id] = drag;
                            }
                          } else {
                            state.dragStart(details);
                          }
                        },
                        onPanUpdate: (details) {
                          final drag = _paintedConnectionDrags[id];
                          if (drag is _ConnectionDrag) {
                            drag.globalPosition = details.globalPosition;
                            _updateConnection(drag, Offset.zero);
                          } else if (drag != null) {
                            drag.update(details);
                          } else {
                            state.dragUpdate(details);
                          }
                        },
                        onPanEnd: (details) {
                          final drag = _paintedConnectionDrags.remove(id);
                          if (drag != null) {
                            drag.end(details);
                          } else {
                            state.dragEnd(details);
                          }
                        },
                        onPanCancel: () {
                          final drag = _paintedConnectionDrags.remove(id);
                          if (drag != null) {
                            drag.cancel();
                          } else {
                            state.dragEnd(DragEndDetails());
                          }
                        },
                        onSecondaryTapDown:
                            widget.onSelectionContextMenu == null
                            ? null
                            : (d) =>
                                  _contextSelection(d.globalPosition, node: id),
                        child: Stack(
                          children: [
                            const SizedBox.expand(),
                            for (final region in regions)
                              if (region.properties.label != n.label ||
                                  region.properties.checked != null)
                                Positioned.fromRect(
                                  rect: region.rect,
                                  child: Semantics.fromProperties(
                                    key:
                                        state.startConnection != null &&
                                            region.properties.button == true &&
                                            region.rect.right >= n.size.width
                                        ? ValueKey('graph-connect:$id')
                                        : null,
                                    properties: region.properties,
                                    child: GestureDetector(
                                      behavior: region.properties.onTap == null
                                          ? HitTestBehavior.deferToChild
                                          : HitTestBehavior.opaque,
                                      onTap: region.properties.onTap,
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  )
                : _PopIn(
                    enabled: widget.animateTransitions,
                    delayMs: _booted ? 0 : math.min(n.index * 120, 600),
                    child: Listener(
                      onPointerDown: (event) {
                        if (event.buttons & kPrimaryMouseButton != 0) {
                          _tapModifiers[(false, n.id)] = _additive;
                        }
                      },
                      child: GestureDetector(
                        onSecondaryTapDown:
                            widget.onSelectionContextMenu == null
                            ? null
                            : (d) => _contextSelection(
                                d.globalPosition,
                                node: n.id,
                              ),
                        onLongPressStart:
                            widget.frames != null &&
                                _selectedNodes.contains(n.id) &&
                                _selectedNodes.length + _selectedNotes.length >
                                    1
                            ? (d) => _contextSelection(
                                d.globalPosition,
                                node: n.id,
                              )
                            : null,
                        child: _nodeContent(
                          n,
                          isCollapsed,
                          () => _NodeContent(
                            builder: widget.nodeBuilder ?? _defaultBuilder,
                            state: state,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    }
    for (final id
        in _paintedNodes.keys
            .where((id) => builder == null || !visibleNodes.contains(id))
            .toList()) {
      final removed = _paintedNodes.remove(id)?.$2;
      if (removed is ChangeNotifier) (removed as ChangeNotifier).dispose();
    }
    _nodeContents.removeWhere((id, _) {
      final remove = !visibleNodes.contains(id) || sceneCards.containsKey(id);
      if (remove) _nodeContentKeys.remove(id);
      return remove;
    });

    final extent = window?.size ?? widget.layout.worldSize;
    return _worldGestures(
      size: extent,
      child: _GraphScene(
        painter: _ScenePainter(
          motion: _motion,
          frames: frames,
          grid: widget.showGrid
              ? _GridPainter(
                  theme,
                  origin: window?.topLeft,
                  zoom: window == null ? null : _zoom,
                )
              : null,
          buildEdges: () => _EdgesPainter(
            _buildEdges(theme, window),
            theme,
            preview,
            origin: origin,
            straight: widget.straightEdges,
            limitDashes: window != null,
          ),
        ),
        children: [
          _SceneSlot(
            extent: extent,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _selectionFocus.requestFocus(),
              onTapUp: _tapBackground,
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: frameEnabled ? _frameStart : null,
              onPanUpdate: frameEnabled ? _frameUpdate : null,
              onPanEnd: frameEnabled ? (_) => _frameEnd() : null,
              onPanCancel: frameEnabled ? _frameEnd : null,
              onSecondaryTapUp:
                  widget.onBackgroundContextMenu == null &&
                      widget.onSelectionContextMenu == null &&
                      widget.onFrameContextMenu == null
                  ? null
                  : (details) => _contextBackground(details.globalPosition),
              onLongPressStart: widget.frames == null
                  ? null
                  : (details) => _contextBackground(details.globalPosition),
              onDoubleTapDown: widget.doubleTapCreatesRoot
                  ? (d) => _requestRoot(_sceneFromGlobal(d.globalPosition))
                  : null,
            ),
          ),
          if (widget.startFrameResize != null && frames.isNotEmpty)
            _SceneSlot(
              extent: extent,
              child: ValueListenableBuilder<double>(
                valueListenable: _zoom,
                builder: (context, scale, _) => Stack(
                  children: [
                    for (final frame in frames)
                      if (!frameEnabled || frame.id == _frameDrag?.id)
                        ..._buildFrameResizeHandles(
                          frame,
                          origin,
                          window == null ? 1 : scale,
                        ),
                  ],
                ),
              ),
            ),
          for (final frame in frames)
            _buildFrameHeader(frame, origin, frameEnabled),
          // Ghosts sit under real nodes.
          for (final g in _ghosts)
            _SceneSlot(
              key: ValueKey(g.id),
              position: g.position - origin,
              extent: ns,
              child: _GhostNode(
                ghost: g,
                size: ns,
                theme: theme,
                timeout: widget.ghostTimeout,
                onGone: () => _ghostGone(g),
              ),
            ),
          if (sceneCards.isNotEmpty)
            _SceneSlot(
              key: const ValueKey('graph-scene-cards'),
              extent: extent,
              child: _SceneCards(
                view: this,
                cards: sceneCards,
                origin: origin,
                animate:
                    widget.animateTransitions &&
                    !MediaQuery.disableAnimationsOf(context),
              ),
            ),
          ...nodeLayer,
          // Заметки рисуются поверх нод и первыми получают нажатие.
          for (final id in _noteIndex.query(
            window,
            pinned: [..._groupNotes.keys, ?_editingNoteId, ?_resizingNoteId],
          ))
            if (_notes[id] case final nt?)
              if (window == null ||
                  window.overlaps(nt.position & nt.size) ||
                  _groupNotes.containsKey(nt.id) ||
                  _editingNoteId == nt.id ||
                  _resizingNoteId == nt.id)
                _SceneSlot(
                  key: ValueKey('note:${nt.id}'),
                  position: nt.position - origin,
                  extent: nt.size,
                  dragPosition: _groupNotes.containsKey(id)
                      ? () => nt.position - origin
                      : null,
                  child: Listener(
                    onPointerDown: (event) {
                      if (event.buttons & kPrimaryMouseButton != 0) {
                        _tapModifiers[(true, nt.id)] = _additive;
                      }
                    },
                    child: _PopIn(
                      enabled: widget.animateTransitions,
                      delayMs: _booted ? 0 : math.min(nt.index * 90, 600),
                      child: _noteContent(
                        nt,
                        () => RepaintBoundary(
                          child: _NoteContent(
                            builder: widget.noteBuilder ?? _defaultNoteBuilder,
                            state: NoteState(
                              note: nt,
                              size: nt.size,
                              text: _noteDrafts[nt.id] ?? nt.text,
                              selected: _selectedNotes.contains(nt.id),
                              selectionCount:
                                  _selectedNodes.length + _selectedNotes.length,
                              onSelectionContextMenu:
                                  widget.onSelectionContextMenu == null
                                  ? null
                                  : (position) => _contextSelection(
                                      position,
                                      note: nt.id,
                                    ),
                              editing: _editingNoteId == nt.id,
                              canDelete: widget.notesDeletable,
                              accent: theme.accentFor(nt.index),
                              select: () => _noteSelect(nt),
                              beginEdit: () => _beginNoteEdit(nt),
                              endEdit: _commitNoteEdit,
                              updateText: (t) => _updateNoteDraft(nt, t),
                              remove: () {
                                HapticFeedback.mediumImpact();
                                _act(GraphAction.removeNote(id: nt.id));
                              },
                              dragStart: (d) => _noteDragStart(nt, d),
                              dragUpdate: (d) => _noteDragUpdate(nt, d),
                              dragEnd: (_) => _noteDragEnd(nt),
                              onResize: (size) => _noteResizeUpdate(nt, size),
                              onResizeEnd: () => _noteResizeEnd(nt),
                              startResize: (edge, position) =>
                                  _startNoteResize(nt.id, edge, position),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          if (target != null)
            _outline(
              _visualOf(target).rect.inflate(3).shift(-origin),
              theme.accentFor(target.depth),
            ),
          if (_selectionAnchor != null && _selectionPoint != null)
            _outline(
              Rect.fromPoints(
                _selectionAnchor! - origin,
                _selectionPoint! - origin,
              ),
              theme.accentFor(0),
              selection: true,
            ),
        ],
      ),
    );
  }

  Widget _outline(Rect rect, Color color, {bool selection = false}) =>
      _SceneSlot(
        position: rect.topLeft,
        extent: rect.size,
        child: IgnorePointer(
          child: CustomPaint(
            key: selection ? const ValueKey('graph-selection-rectangle') : null,
            painter: _SceneOutline(color, selection: selection),
          ),
        ),
      );

  Iterable<Widget> _buildFrameResizeHandles(
    GraphFrame frame,
    Offset origin,
    double scale,
  ) sync* {
    if (widget.startFrameResize == null) return;
    final rect = frame.bounds.shift(-origin);
    final extent = math.min(6 / scale, rect.shortestSide / 4);
    final outer = rect.inflate(extent / 2);
    final xs = [
      outer.left,
      rect.left + extent,
      rect.right - extent,
      outer.right,
    ];
    final ys = [
      outer.top,
      rect.top + extent,
      rect.bottom - extent,
      outer.bottom,
    ];
    final menu = widget.onFrameContextMenu;
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        if (row == 1 && col == 1) continue;
        final edge = Alignment((col - 1).toDouble(), (row - 1).toDouble());
        yield Positioned.fromRect(
          key: ValueKey((frame.id, edge)),
          rect: Rect.fromLTRB(xs[col], ys[row], xs[col + 1], ys[row + 1]),
          child: MouseRegion(
            cursor: _resizeCursor(edge),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              supportedDevices: _objectDragDevices,
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: (details) =>
                  _startFrameDrag(frame.id, details, resizeEdge: edge),
              onPanUpdate: _updateFrameDrag,
              onPanEnd: (_) => _endFrameDrag(),
              onPanCancel: _endFrameDrag,
              onTapUp: menu == null
                  ? null
                  : (details) => menu(frame, details.globalPosition),
              onSecondaryTapUp: menu == null
                  ? null
                  : (details) => menu(frame, details.globalPosition),
            ),
          ),
        );
      }
    }
  }

  Widget _buildFrameHeader(GraphFrame frame, Offset origin, bool selecting) {
    final theme = widget.theme;
    final accent = theme.accentFor(0);
    final menu = widget.onFrameContextMenu;
    final editing = frame.id == _editingFrameId;
    final label = frame.label.isEmpty
        ? GraphCanvasLabel.group.text(context)
        : frame.label;
    final draggable = widget.startFrameDrag != null && !editing;
    final style = TextStyle(
      color: accent,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    return _SceneSlot(
      key: ValueKey('graph-frame:${frame.id}'),
      position: frame.bounds.topLeft - origin + const Offset(8, 8),
      child: IgnorePointer(
        ignoring: selecting && !editing,
        child: MouseRegion(
          cursor: editing
              ? SystemMouseCursors.text
              : draggable
              ? SystemMouseCursors.grab
              : MouseCursor.defer,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            supportedDevices: _objectDragDevices,
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: draggable
                ? (details) => _startFrameDrag(frame.id, details)
                : null,
            onPanUpdate: draggable ? _updateFrameDrag : null,
            onPanEnd: draggable ? (_) => _endFrameDrag() : null,
            onPanCancel: draggable ? _endFrameDrag : null,
            onTapUp: menu == null || editing
                ? null
                : (details) => menu(frame, details.globalPosition),
            onSecondaryTapUp: menu == null || editing
                ? null
                : (details) => menu(frame, details.globalPosition),
            onLongPressStart: menu == null || editing
                ? null
                : (details) => menu(frame, details.globalPosition),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: math.min(320, math.max(0, frame.bounds.width - 16)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: theme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: .32)),
              ),
              child: editing
                  ? Focus(
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.escape) {
                          _finishFrameLabel(save: false);
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: TextField(
                        key: ValueKey('frame-title-editor:${frame.id}'),
                        controller: _frameLabelController,
                        focusNode: _frameLabelFocus,
                        maxLines: 1,
                        style: style,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: GraphCanvasLabel.name.text(context),
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onSubmitted: (_) => _finishFrameLabel(),
                        onTapOutside: (_) => _finishFrameLabel(),
                      ),
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Camera updates only rebuild InteractiveViewer's viewport. Reuse its
    // content until graph data, selection, editing or widget inputs change.
    _worldContent = null;
    final theme = widget.theme;
    // Keep the recognizer until pointer-up/cancel even if a modifier is released.
    final frameEnabled =
        !widget.panTool &&
        (_selectionMode || _selectionModifier || _selectionAnchor != null);

    return Focus(
      focusNode: _selectionFocus,
      autofocus: true,
      onKeyEvent: _selectionKey,
      onFocusChange: (focused) {
        final modifier = focused && _additive;
        if (modifier != _selectionModifier ||
            (!focused && (_selectionAnchor != null || _connection != null))) {
          setState(() {
            _selectionModifier = modifier;
            if (!focused) {
              _selectionAnchor = null;
              _selectionPoint = null;
              _connection = null;
            }
          });
        }
      },
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.25, -0.35),
                    radius: 1.5,
                    colors: [
                      Color.lerp(theme.canvas, Colors.white, 0.07)!,
                      theme.canvas,
                      Color.lerp(theme.canvas, Colors.black, 0.28)!,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -160,
              top: -180,
              width: 560,
              height: 560,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [theme.ambientA, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -180,
              bottom: -220,
              width: 640,
              height: 640,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [theme.ambientB, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                if (_viewportSize != constraints.biggest) {
                  _viewportSize = constraints.biggest;
                  _renderWindow = null;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _publishScale();
                  });
                }
                final frames = widget.frames;
                return frames != null
                    ? ListenableBuilder(
                        listenable: frames,
                        builder: (context, _) =>
                            _buildViewer(context, frameEnabled),
                      )
                    : _buildViewer(context, frameEnabled);
              },
            ),
            if (widget.showControls)
              Positioned(
                right: 16,
                bottom: 16,
                child: _ZoomControls(
                  theme: theme,
                  ctrl: _ctrl,
                  selecting: _selectionMode,
                  selectionCount: _selection.length,
                  onSelection: () =>
                      setState(() => _selectionMode = !_selectionMode),
                  onZoomIn: () => zoomBy(1.25),
                  onZoomOut: () => zoomBy(0.8),
                  onFit: () => fitView(animate: true),
                  onAddNote: widget.notes != null ? _requestNote : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _defaultBuilder(BuildContext context, NodeState state) =>
      DefaultNodeCard(state: state, theme: widget.theme);

  Widget _defaultNoteBuilder(BuildContext context, NoteState state) =>
      DefaultNoteCard(
        state: state,
        theme: widget.theme,
        onContextMenu: widget.onSelectionContextMenu == null
            ? null
            : (position) => _contextSelection(position, note: state.note.id),
      );
}

// ════════════════════════════════════════════════════════════════════════════
// 5 · Default node card
// ════════════════════════════════════════════════════════════════════════════

class DefaultNodeCard extends StatefulWidget {
  final NodeState state;
  final GraphViewTheme theme;
  const DefaultNodeCard({super.key, required this.state, required this.theme});

  @override
  State<DefaultNodeCard> createState() => _DefaultNodeCardState();
}

class _DefaultNodeCardState extends State<DefaultNodeCard> {
  bool _hovered = false;
  bool _plusHovered = false;
  bool _plusPressed = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final t = widget.theme;
    final n = s.node;

    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            supportedDevices: _objectDragDevices,
            onTap: s.select,
            // Двойной тап по карточке — свернуть/развернуть ветку.
            onDoubleTap: (s.hasChildren || s.collapsed)
                ? s.toggleCollapse
                : null,
            onLongPress: s.canDelete ? s.remove : null,
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: s.dragStart,
            onPanUpdate: s.dragUpdate,
            onPanEnd: s.dragEnd,
            onPanCancel: () => s.dragEnd(DragEndDetails()),
            child: AnimatedScale(
              scale: _hovered ? 1.03 : 1,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              child: _CanvasPaper(
                theme: t,
                size: s.size,
                accent: s.accent,
                selected: s.selected,
                surface: _hovered ? t.surfaceHover : t.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(17, 10, 24, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'DEPTH ${n.depth} · #${n.index}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: t.textDim,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        n.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: t.text,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (s.canDelete)
            Positioned(
              top: -9,
              right: -9,
              child: IgnorePointer(
                ignoring: !_hovered,
                child: AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: GestureDetector(
                    onTap: s.remove,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.surfaceHover,
                          border: Border.all(color: t.border),
                        ),
                        child: Icon(Icons.close, size: 11, color: t.textDim),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: -15,
            top: s.size.height / 2 - 16,
            child: Tooltip(
              message: 'Grow a child node',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _plusHovered = true),
                onExit: (_) => setState(() {
                  _plusHovered = false;
                  _plusPressed = false;
                }),
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _plusPressed = true),
                  onTapCancel: () => setState(() => _plusPressed = false),
                  onTapUp: (_) {
                    setState(() => _plusPressed = false);
                    s.addChild();
                  },
                  child: AnimatedScale(
                    scale: _plusPressed ? 0.85 : (_plusHovered ? 1.14 : 1),
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutBack,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _plusHovered
                            ? Color.lerp(s.accent, Colors.white, 0.18)!
                            : s.accent,
                        border: Border.all(color: t.canvas, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: t.shadow,
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.add,
                        size: 17,
                        color: t.foregroundOnAccent(
                          _plusHovered
                              ? Color.lerp(s.accent, Colors.white, .18)!
                              : s.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Шеврон сворачивания — снизу по центру карточки.
          if (s.hasChildren || s.collapsed)
            Positioned(
              left: s.size.width / 2 - 11,
              bottom: -12,
              child: Tooltip(
                message: s.collapsed
                    ? GraphCanvasLabel.expand.text(context)
                    : GraphCanvasLabel.collapse.text(context),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: s.toggleCollapse,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.collapsed ? s.accent : t.surfaceHover,
                        border: Border.all(color: t.canvas, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: t.shadow,
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        s.collapsed ? Icons.chevron_right : Icons.expand_more,
                        size: 14,
                        color: s.collapsed
                            ? t.foregroundOnAccent(s.accent)
                            : t.textDim,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Бейдж «+N» — сколько потомков скрыто.
          if (s.collapsed && s.hiddenCount > 0)
            Positioned(
              left: s.size.width / 2 + 16,
              bottom: -9,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: s.accent.withOpacity(0.55)),
                    boxShadow: [
                      BoxShadow(
                        color: t.shadow,
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    '+${s.hiddenCount}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: s.accent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NodeContent extends StatelessWidget {
  const _NodeContent({required this.builder, required this.state});
  final NodeWidgetBuilder builder;
  final NodeState state;

  @override
  Widget build(BuildContext context) => builder(context, state);
}

class _NoteContent extends StatelessWidget {
  const _NoteContent({required this.builder, required this.state});
  final NoteWidgetBuilder builder;
  final NoteState state;

  @override
  Widget build(BuildContext context) => builder(context, state);
}

/// Дефолтная заметка-стикер: драг, выделение, инлайн-редактирование текста и ресайз.
/// Полностью заменяется через [GraphView.noteBuilder].
class DefaultNoteCard extends StatefulWidget {
  final NoteState state;
  final GraphViewTheme theme;
  final ValueChanged<Offset>? onContextMenu;
  final String? title;
  final Future<void> Function(String)? onTitleSubmitted;
  final VoidCallback? onOpen;

  /// Content shown while the note is not being edited.
  final Widget? preview;
  final bool interactivePreview;

  /// Whether a single tap opens the source text for editing.
  final bool editOnTap;
  const DefaultNoteCard({
    super.key,
    required this.state,
    required this.theme,
    this.onContextMenu,
    this.title,
    this.onTitleSubmitted,
    this.onOpen,
    this.preview,
    this.interactivePreview = false,
    this.editOnTap = false,
  });

  @override
  State<DefaultNoteCard> createState() => _DefaultNoteCardState();
}

class _DefaultNoteCardState extends State<DefaultNoteCard> {
  bool _hovered = false;
  bool _titleEditing = false;
  Alignment? _hoveredEdge;
  Drag? _resizeDrag;
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _textCtrl.text = widget.state.text;
    _focus.addListener(() {
      // Потеря фокуса = коммит драфта.
      if (!_focus.hasFocus && widget.state.editing) widget.state.endEdit();
    });
  }

  @override
  void didUpdateWidget(covariant DefaultNoteCard old) {
    super.didUpdateWidget(old);
    if (!old.state.editing && widget.state.editing) {
      _textCtrl.text = widget.state.text;
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Alignment? _edgeAt(Offset point) {
    final state = widget.state;
    if (state.startResize == null || state.editing || _titleEditing) {
      return null;
    }
    final box = context.findRenderObject()! as RenderBox;
    final scale =
        (box.localToGlobal(const Offset(1, 0)) - box.localToGlobal(Offset.zero))
            .distance;
    final extent = math.min(8 / scale, state.size.shortestSide / 4);
    final x = point.dx <= extent
        ? -1.0
        : point.dx >= state.size.width - extent
        ? 1.0
        : 0.0;
    final y = point.dy <= extent
        ? -1.0
        : point.dy >= state.size.height - extent
        ? 1.0
        : 0.0;
    return x == 0 && y == 0 ? null : Alignment(x, y);
  }

  void _hover(Offset position) {
    final edge = _edgeAt(position);
    if (_hovered && edge == _hoveredEdge) return;
    setState(() {
      _hovered = true;
      _hoveredEdge = edge;
    });
  }

  void _dragStart(DragStartDetails details) {
    final edge = _edgeAt(details.localPosition);
    if (edge == null) {
      widget.state.dragStart(details);
    } else {
      _resizeDrag = widget.state.startResize!(edge, details.globalPosition);
    }
  }

  void _dragUpdate(DragUpdateDetails details) {
    final resize = _resizeDrag;
    if (resize == null) {
      widget.state.dragUpdate(details);
    } else {
      resize.update(details);
    }
  }

  void _dragEnd(DragEndDetails details) {
    final resize = _resizeDrag;
    _resizeDrag = null;
    if (resize == null) {
      widget.state.dragEnd(details);
    } else {
      resize.end(details);
    }
  }

  void _dragCancel() {
    final resize = _resizeDrag;
    _resizeDrag = null;
    if (resize == null) {
      widget.state.dragEnd(DragEndDetails());
    } else {
      resize.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final t = widget.theme;
    final tilt = ((s.note.index % 5) - 2) * 0.008; // лёгкий наклон «от руки»

    return MouseRegion(
      cursor: (s.editing || _titleEditing)
          ? SystemMouseCursors.text
          : _resizeCursor(_hoveredEdge),
      onEnter: (event) => _hover(event.localPosition),
      onHover: (event) => _hover(event.localPosition),
      onExit: (_) => setState(() {
        _hovered = false;
        _hoveredEdge = null;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        supportedDevices: _objectDragDevices,
        onTap:
            widget.editOnTap &&
                !s.editing &&
                !_titleEditing &&
                !s.note.isReadOnly
            ? s.beginEdit
            : s.select,
        onDoubleTap:
            widget.onOpen ??
            (widget.editOnTap || s.editing || _titleEditing
                ? null
                : s.beginEdit),
        onSecondaryTapDown: widget.onContextMenu == null
            ? null
            : (details) => widget.onContextMenu!(details.globalPosition),
        onLongPress: widget.onContextMenu == null && s.canDelete
            ? s.remove
            : null,
        onLongPressStart: widget.onContextMenu == null
            ? null
            : (details) => widget.onContextMenu!(details.globalPosition),
        // Пока идёт редактирование, жесты отданы TextField.
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: s.editing || _titleEditing ? null : _dragStart,
        onPanUpdate: s.editing || _titleEditing ? null : _dragUpdate,
        onPanEnd: s.editing || _titleEditing ? null : _dragEnd,
        onPanCancel: s.editing || _titleEditing ? null : _dragCancel,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.rotate(
              angle: s.editing ? 0 : tilt,
              child: AnimatedScale(
                scale: _hovered && !s.editing && _hoveredEdge == null
                    ? 1.02
                    : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: _CanvasPaper(
                  theme: t,
                  size: s.size,
                  accent: s.accent,
                  selected: s.selected,
                  surface: Color.lerp(t.surface, s.accent, 0.16)!,
                  note: true,
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      if (widget.title case final title?)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: _EditableNoteTitle(
                            title: title,
                            theme: t,
                            enabled:
                                s.editing && widget.onTitleSubmitted != null,
                            onSubmitted: widget.onTitleSubmitted,
                            commitBody: s.endEdit,
                            onEditingChanged: (editing) =>
                                setState(() => _titleEditing = editing),
                          ),
                        ),
                      Expanded(
                        child: ClipRect(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                            child: s.editing
                                ? TextField(
                                    controller: _textCtrl,
                                    focusNode: _focus,
                                    autofocus: true,
                                    maxLines: null,
                                    expands: true,
                                    textAlignVertical: TextAlignVertical.top,
                                    onChanged: s.updateText,
                                    onSubmitted: (_) => s.endEdit(),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.35,
                                      color: t.text,
                                    ),
                                    decoration: InputDecoration(
                                      isCollapsed: true,
                                      border: InputBorder.none,
                                      hintText: GraphCanvasLabel.notePlaceholder
                                          .text(context),
                                      hintStyle: TextStyle(
                                        fontSize: 13.5,
                                        color: t.textDim.withOpacity(0.6),
                                      ),
                                    ),
                                  )
                                : widget.preview != null
                                ? IgnorePointer(
                                    ignoring: !widget.interactivePreview,
                                    child: Listener(
                                      onPointerSignal: widget.interactivePreview
                                          ? (event) {
                                              if (event is PointerScrollEvent &&
                                                  event.kind ==
                                                      PointerDeviceKind.mouse) {
                                                context
                                                    .findAncestorStateOfType<
                                                      _GraphViewState
                                                    >()
                                                    ?._ctrl
                                                    .ignorePreviewWheel();
                                              }
                                            }
                                          : null,
                                      child: widget.preview,
                                    ),
                                  )
                                : Align(
                                    alignment: Alignment.topLeft,
                                    child: s.text.isEmpty
                                        ? Text(
                                            GraphCanvasLabel.notePlaceholder
                                                .text(context),
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              color: t.textDim.withOpacity(0.7),
                                            ),
                                          )
                                        : Text(
                                            s.text,
                                            maxLines: null,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              height: 1.35,
                                              color: t.text,
                                            ),
                                          ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (s.canDelete)
              Positioned(
                top: -9,
                right: -9,
                child: IgnorePointer(
                  ignoring: !_hovered || s.editing,
                  child: AnimatedOpacity(
                    opacity: _hovered && !s.editing ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: GestureDetector(
                      onTap: s.remove,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.surfaceHover,
                            border: Border.all(color: t.border),
                          ),
                          child: Icon(Icons.close, size: 11, color: t.textDim),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Ручка изменения размера (Resize grip)
            Positioned(
              right: -8,
              bottom: -8,
              child: IgnorePointer(
                ignoring: s.startResize != null || !_hovered || s.editing,
                child: AnimatedOpacity(
                  opacity: _hovered && !s.editing ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeDownRight,
                    child: GestureDetector(
                      supportedDevices: _objectDragDevices,
                      onPanUpdate: (d) {
                        final w = (s.size.width + d.delta.dx).clamp(
                          120.0,
                          800.0,
                        );
                        final h = (s.size.height + d.delta.dy).clamp(
                          80.0,
                          800.0,
                        );
                        s.onResize?.call(Size(w, h));
                      },
                      onPanEnd: (_) => s.onResizeEnd?.call(),
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: t.surfaceHover,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: t.border),
                        ),
                        child: CustomPaint(
                          size: const Size(16, 16),
                          painter: _ResizeGripPainter(color: t.textDim),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PopIn extends StatefulWidget {
  final int delayMs;
  final Widget child;
  final bool enabled;
  const _PopIn({
    required this.delayMs,
    required this.child,
    required this.enabled,
  });

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut);
    _fade = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0, 0.25)));
    if (widget.enabled) {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted && widget.enabled) _ctrl.forward();
      });
    } else {
      _ctrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _PopIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _ctrl.value = 1;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        alignment: Alignment.centerLeft,
        child: widget.child,
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// 6 · Ghost — optimistic placeholder
// ════════════════════════════════════════════════════════════════════════════

class _Ghost {
  final String id;
  final String? parentId;
  final Offset position;
  final Color accent;
  const _Ghost({
    required this.id,
    required this.parentId,
    required this.position,
    required this.accent,
  });
}

/// Текущее визуальное состояние ноды с учётом анимации сворачивания.
class _Visual {
  final Rect rect;
  final double vis; // 1 = полностью видима, 0 = спрятана
  const _Visual(this.rect, this.vis);
}

class _GhostNode extends StatefulWidget {
  final _Ghost ghost;
  final Size size;
  final GraphViewTheme theme;
  final Duration timeout;
  final VoidCallback onGone;

  const _GhostNode({
    required this.ghost,
    required this.size,
    required this.theme,
    required this.timeout,
    required this.onGone,
  });

  @override
  State<_GhostNode> createState() => _GhostNodeState();
}

class _GhostNodeState extends State<_GhostNode>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final Timer _expiry;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _expiry = Timer(widget.timeout, () {
      if (!mounted) return;
      setState(() => _leaving = true);
      Future.delayed(const Duration(milliseconds: 240), widget.onGone);
    });
  }

  @override
  void dispose() {
    _expiry.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.ghost;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _leaving ? 0 : 1,
        duration: const Duration(milliseconds: 220),
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) {
            return Opacity(
              opacity: 0.55 + 0.4 * _pulse.value,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _DashedBorder(color: g.accent, radius: 13),
                  ),
                  Center(child: Icon(Icons.add, size: 16, color: g.accent)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedBorder({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final pm in path.computeMetrics()) {
      var dist = 0.0;
      const dash = 7.0, gap = 5.5;
      while (dist < pm.length) {
        final end = math.min(dist + dash, pm.length);
        canvas.drawPath(pm.extractPath(dist, end), paint);
        dist = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) => old.color != color;
}

class _ResizeGripPainter extends CustomPainter {
  final Color color;
  const _ResizeGripPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // Рисуем три точки в правом нижнем углу, как стандартный "грип" ресайза
    canvas.drawCircle(Offset(size.width - 3, size.height - 3), 1.5, paint);
    canvas.drawCircle(Offset(size.width - 3, size.height - 8), 1.5, paint);
    canvas.drawCircle(Offset(size.width - 8, size.height - 3), 1.5, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ════════════════════════════════════════════════════════════════════════════
// 7 · Painters
// ════════════════════════════════════════════════════════════════════════════

class _GridPainter extends CustomPainter {
  final GraphViewTheme theme;
  final Offset? origin;
  final ValueListenable<double>? zoom;
  _GridPainter(this.theme, {this.origin, this.zoom}) : super(repaint: zoom);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = zoom?.value ?? 1;
    var spacing = theme.gridSpacing;
    // Keep the visible grid sparse enough to draw when fitting a large canvas.
    if (origin != null) {
      while (spacing * scale < 8) {
        spacing *= 4;
      }
    }
    void dots(double step, double width, Color color) {
      final start = origin;
      final x0 = start == null ? step : (-start.dx) % step;
      final y0 = start == null ? step : (-start.dy) % step;
      final points = <Offset>[];
      for (var x = x0; x < size.width; x += step) {
        for (var y = y0; y < size.height; y += step) {
          points.add(Offset(x, y));
        }
      }
      canvas.drawPoints(
        ui.PointMode.points,
        points,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = spacing == theme.gridSpacing
              ? width
              : math.max(width, 0.8 / scale)
          ..color = color,
      );
    }

    dots(spacing, 1.7, theme.gridMinor);
    dots(spacing * 4, 3, theme.gridMajor);
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.theme != theme || old.origin != origin || old.zoom != zoom;
}

MouseCursor _resizeCursor(Alignment? edge) => switch (edge) {
  Alignment.topLeft ||
  Alignment.bottomRight => SystemMouseCursors.resizeUpLeftDownRight,
  Alignment.topRight ||
  Alignment.bottomLeft => SystemMouseCursors.resizeUpRightDownLeft,
  Alignment.topCenter ||
  Alignment.bottomCenter => SystemMouseCursors.resizeUpDown,
  Alignment.centerLeft ||
  Alignment.centerRight => SystemMouseCursors.resizeLeftRight,
  _ => SystemMouseCursors.grab,
};

(double, double) _resizeRange(
  double low,
  double high,
  double direction,
  double delta,
  double minSize,
  double maxSize,
) {
  if (direction == 0) return (low, high);
  final initialSize = high - low;
  final size = (initialSize + direction * delta).clamp(
    math.min(minSize, initialSize),
    maxSize,
  );
  return direction < 0 ? (high - size, high) : (low, low + size);
}

class _NoteResizeDrag extends Drag {
  _NoteResizeDrag(this.view, this.id, this.edge, this.initial, this.start);

  final _GraphViewState view;
  final String id;
  final Alignment edge;
  final Rect initial;
  final Offset start;
  bool _changed = false;

  @override
  void update(DragUpdateDetails details) {
    if (!view.mounted || view._resizingNoteId != id) return;
    final note = view._notes[id];
    if (note == null) return;
    final delta = view._sceneFromGlobal(details.globalPosition) - start;
    final world = view.widget.layout.worldSize;
    final (left, right) = _resizeAxis(
      initial.left,
      initial.right,
      edge.x,
      delta.dx,
      120,
      world.width,
    );
    final (top, bottom) = _resizeAxis(
      initial.top,
      initial.bottom,
      edge.y,
      delta.dy,
      80,
      world.height,
    );
    final bounds = Rect.fromLTRB(left, top, right, bottom);
    if (bounds == (note.position & note.size)) return;
    _changed = true;
    view._noteResizeUpdate(note, bounds.size, position: bounds.topLeft);
  }

  (double, double) _resizeAxis(
    double low,
    double high,
    double direction,
    double delta,
    double minSize,
    double worldExtent,
  ) {
    var maxSize = math.max(800.0, high - low);
    if (!view.widget.unbounded) {
      final available = direction < 0
          ? high - math.min(low, 24.0)
          : math.max(high, worldExtent - 24) - low;
      maxSize = math.min(maxSize, available);
    }
    return _resizeRange(low, high, direction, delta, minSize, maxSize);
  }

  @override
  void end(DragEndDetails details) => _finish();

  @override
  void cancel() => _finish();

  void _finish() {
    if (!view.mounted || view._resizingNoteId != id) return;
    final note = view._notes[id];
    if (note != null && _changed) {
      view._noteResizeEnd(note, position: note.position);
    } else {
      view._resizingNoteId = null;
      view._restoreCardTooltipsWhenIdle();
    }
  }
}

class _ConnectionDrag extends Drag {
  _ConnectionDrag(this.view, this.sourceId, this.globalPosition);

  final _GraphViewState view;
  final String sourceId;
  Offset globalPosition;

  @override
  void update(DragUpdateDetails details) =>
      view._updateConnection(this, details.delta);

  @override
  void end(DragEndDetails details) =>
      view._finishConnection(this, dropped: true);

  @override
  void cancel() => view._finishConnection(this, dropped: false);
}

Offset _edgeStart(Rect rect) => Offset(rect.right + 18, rect.center.dy);
Offset _edgeEnd(Rect rect) => Offset(rect.left - 8, rect.center.dy);

Path _edgePath(Offset start, Offset end, {required bool straight}) {
  if (straight)
    return Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
  final dx = math.max(56.0, (end.dx - start.dx) * 0.55);
  return Path()
    ..moveTo(start.dx, start.dy)
    ..cubicTo(start.dx + dx, start.dy, end.dx - dx, end.dy, end.dx, end.dy);
}

class _EdgeSpec {
  final GraphNode from;
  final GraphNode to;
  final Color cFrom;
  final Color cTo;
  final double reveal;
  final double alpha; // видимость с учётом сворачивания
  final Rect rectFrom;
  final Rect rectTo;
  final bool sequence;
  _EdgeSpec(
    this.from,
    this.to,
    this.cFrom,
    this.cTo,
    this.reveal,
    this.alpha,
    this.rectFrom,
    this.rectTo,
    this.sequence,
  );
  _EdgeDrawing? drawing;
}

class _EdgesPainter extends CustomPainter {
  final List<_EdgeSpec> edges;
  final GraphViewTheme theme;
  final (Offset, Offset, Color)? preview;
  final bool straight;
  final bool limitDashes;
  final Offset origin;
  const _EdgesPainter(
    this.edges,
    this.theme,
    this.preview, {
    required this.straight,
    required this.limitDashes,
    this.origin = Offset.zero,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(-origin.dx, -origin.dy);
    for (final e in edges) {
      final drawing = e.drawing ??= _EdgeDrawing(
        e,
        theme.text,
        straight: straight,
        limitDashes: limitDashes,
      );
      drawing.paint(canvas);
    }
    if (preview case (final start, final end, final color)) {
      canvas.drawPath(
        _edgePath(start, end, straight: straight),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.4
          ..color = color.withValues(alpha: 0.8),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EdgesPainter old) =>
      origin != old.origin ||
      !listEquals(edges, old.edges) ||
      preview != old.preview ||
      straight != old.straight ||
      limitDashes != old.limitDashes ||
      theme != old.theme;
}

class _EdgeDrawing {
  _EdgeDrawing(
    _EdgeSpec edge,
    Color text, {
    required bool straight,
    required bool limitDashes,
  }) {
    final a = _edgeStart(edge.rectFrom);
    final b = _edgeEnd(edge.rectTo);
    path = _edgePath(a, b, straight: straight);
    if (edge.sequence) {
      final metric = path.computeMetrics().firstOrNull;
      final dashes = Path();
      if (metric != null) {
        final step = limitDashes ? math.max(14.0, metric.length / 512) : 14.0;
        for (double offset = 0; offset < metric.length; offset += step) {
          dashes.addPath(
            metric.extractPath(offset, offset + step * (8 / 14)),
            Offset.zero,
          );
        }
        arrow = Path()
          ..moveTo(b.dx - 9, b.dy - 5)
          ..lineTo(b.dx, b.dy)
          ..lineTo(b.dx - 9, b.dy + 5);
      }
      path = dashes;
      line = Paint()
        ..color = edge.cTo.withValues(alpha: edge.alpha)
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke;
    } else {
      if (edge.reveal < 1) {
        final metric = path.computeMetrics().firstOrNull;
        if (metric != null) {
          path = metric.extractPath(0, metric.length * edge.reveal);
          tip =
              metric
                  .getTangentForOffset(metric.length * edge.reveal)
                  ?.position ??
              b;
          tipOuter = Paint()..color = text.withValues(alpha: .18 * edge.alpha);
          tipInner = Paint()..color = text.withValues(alpha: edge.alpha);
        }
      }
      glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8
        ..color = edge.cTo.withValues(alpha: .12 * edge.alpha);
      line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.4
        ..shader = ui.Gradient.linear(a, b, [
          edge.cFrom.withValues(alpha: .55 * edge.alpha),
          edge.cTo.withValues(alpha: edge.alpha),
        ]);
    }
  }
  late Path path;
  late final Paint line;
  Paint? glow;
  Path? arrow;
  Offset? tip;
  Paint? tipOuter;
  Paint? tipInner;

  void paint(Canvas canvas) {
    if (glow case final paint?) canvas.drawPath(path, paint);
    canvas.drawPath(path, line);
    if (arrow case final path?) canvas.drawPath(path, line);
    if (tip case final point?) {
      canvas.drawCircle(point, 7, tipOuter!);
      canvas.drawCircle(point, 3.2, tipInner!);
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// 8 · Built-in zoom controls
// ════════════════════════════════════════════════════════════════════════════

class _ZoomControls extends StatelessWidget {
  final GraphViewTheme theme;
  final TransformationController ctrl;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final VoidCallback? onAddNote;
  final VoidCallback onSelection;
  final bool selecting;
  final int selectionCount;

  const _ZoomControls({
    required this.theme,
    required this.ctrl,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    this.onAddNote,
    required this.onSelection,
    required this.selecting,
    required this.selectionCount,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<Matrix4>(
          valueListenable: ctrl,
          builder: (context, m, _) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: theme.controlsBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.border),
            ),
            child: Text(
              '${(m.getMaxScaleOnAxis() * 100).round()}%',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: theme.textDim,
              ),
            ),
          ),
        ),
        if (selectionCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              GraphCanvasLabel.selected.text(context, selectionCount),
              style: TextStyle(color: theme.text, fontSize: 11),
            ),
          ),
        ControlButton(
          theme: theme,
          icon: selecting ? Icons.pan_tool_outlined : Icons.select_all,
          tooltip: selecting
              ? GraphCanvasLabel.pan.text(context)
              : GraphCanvasLabel.select.text(context),
          onTap: onSelection,
        ),
        const SizedBox(height: 8),
        ControlButton(
          theme: theme,
          icon: Icons.add,
          tooltip: GraphCanvasLabel.zoomIn.text(context),
          onTap: onZoomIn,
        ),
        const SizedBox(height: 8),
        ControlButton(
          theme: theme,
          icon: Icons.remove,
          tooltip: GraphCanvasLabel.zoomOut.text(context),
          onTap: onZoomOut,
        ),
        const SizedBox(height: 8),
        ControlButton(
          theme: theme,
          icon: Icons.fit_screen,
          tooltip: GraphCanvasLabel.fit.text(context),
          onTap: onFit,
        ),
        if (onAddNote != null) ...[
          const SizedBox(height: 8),
          ControlButton(
            theme: theme,
            icon: Icons.sticky_note_2_outlined,
            tooltip: GraphCanvasLabel.addNote.text(context),
            onTap: onAddNote!,
          ),
        ],
      ],
    );
  }
}

/// Круглая кнопка-контрол в стиле графа: иконка, hover, тень.
class ControlButton extends StatefulWidget {
  final GraphViewTheme theme;
  final IconData icon;
  final Widget? iconWidget;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;

  const ControlButton({
    super.key,
    required this.theme,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconWidget,
    this.active = false,
    this.size = 38,
  });

  @override
  State<ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<ControlButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final enabled = widget.onTap != null;
    final highlighted = enabled && (_hovered || widget.active);
    // Keep sibling Tooltip/OverlayPortal traversal anchors separate. Flutter
    // 3.44 can otherwise publish orphan nodes to the native accessibility tree.
    return Semantics(
      container: true,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Semantics(
            selected: widget.active ? true : null,
            child: AnimatedScale(
              scale: enabled && _hovered ? 1.1 : 1,
              duration: const Duration(milliseconds: 140),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: highlighted ? t.surfaceHover : t.controlsBg,
                  border: Border.all(
                    color: widget.active
                        ? t.textDim.withValues(alpha: .38)
                        : t.border,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: t.shadow,
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: IconButton(
                    onPressed: widget.onTap,
                    icon: IconTheme.merge(
                      data: const IconThemeData(size: 17),
                      child: widget.iconWidget ?? Icon(widget.icon),
                    ),
                    style:
                        IconButton.styleFrom(
                          foregroundColor: highlighted ? t.text : t.textDim,
                          disabledForegroundColor: t.textDim.withValues(
                            alpha: .38,
                          ),
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ).copyWith(
                          overlayColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.focused)
                                ? t.textDim.withValues(alpha: .16)
                                : Colors.transparent,
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditableNoteTitle extends StatefulWidget {
  const _EditableNoteTitle({
    required this.title,
    required this.theme,
    required this.enabled,
    required this.onSubmitted,
    required this.commitBody,
    required this.onEditingChanged,
  });
  final String title;
  final GraphViewTheme theme;
  final bool enabled;
  final Future<void> Function(String)? onSubmitted;
  final VoidCallback commitBody;
  final ValueChanged<bool> onEditingChanged;

  @override
  State<_EditableNoteTitle> createState() => _EditableNoteTitleState();
}

class _EditableNoteTitleState extends State<_EditableNoteTitle> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing && !_saving) unawaited(_submit());
    });
  }

  void _begin() {
    if (!widget.enabled || _saving) return;
    _controller.text = widget.title;
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    setState(() {
      _editing = true;
      _error = null;
    });
    widget.onEditingChanged(true);
    widget.commitBody();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _focus.requestFocus();
    });
  }

  void _finish() {
    setState(() {
      _editing = false;
      _error = null;
    });
    widget.onEditingChanged(false);
    _focus.unfocus();
  }

  Future<void> _submit() async {
    if (!_editing || _saving) return;
    final title = _controller.text.trim();
    if (title.isEmpty) {
      setState(() => _error = GraphCanvasLabel.nameRequired.text(context));
      return;
    }
    if (title == widget.title) {
      _finish();
      return;
    }
    final submit = widget.onSubmitted;
    if (submit == null) {
      _finish();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await submit(title);
      if (mounted) _finish();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final style = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: t.text,
    );
    return TextFieldTapRegion(
      child: Focus(
        onKeyEvent: (_, event) {
          if (_editing &&
              event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            if (!_saving) _finish();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (_saving)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: t.textDim,
                    ),
                  )
                else
                  Icon(Icons.description_outlined, size: 14, color: t.textDim),
                const SizedBox(width: 6),
                Expanded(
                  child: _editing
                      ? TextField(
                          key: const ValueKey('note-title-editor'),
                          controller: _controller,
                          focusNode: _focus,
                          readOnly: _saving,
                          maxLines: 1,
                          style: style,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 2,
                            ),
                            hintText: GraphCanvasLabel.name.text(context),
                            border: UnderlineInputBorder(
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          onEditingComplete: () {},
                          onTapOutside: (_) => _focus.unfocus(),
                          onSubmitted: (_) => unawaited(_submit()),
                        )
                      : Tooltip(
                          message: widget.title,
                          child: MouseRegion(
                            cursor: widget.enabled
                                ? SystemMouseCursors.click
                                : MouseCursor.defer,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: widget.enabled ? _begin : null,
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
            if (_error case final error?)
              Tooltip(
                message: error,
                child: Text(
                  error,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
