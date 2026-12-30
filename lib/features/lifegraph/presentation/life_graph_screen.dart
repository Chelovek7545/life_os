import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/features/resources/presentation/resource_file_opener.dart';
import 'package:graph_api/graph_api.dart'
    show GraphLinkType, GraphNodeData, GraphNodeDraft, graphPredecessorIds;
import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:graph_components/graph_components.dart';
import 'package:file_selector/file_selector.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:rxdart/rxdart.dart';
import 'package:path/path.dart' as p;
import 'package:life_os/core/ui/hierarchy/build_note_hierarchy.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show
        CanvasSummary,
        CanvasFilterGroup,
        CanvasDisplayOptions,
        CanvasFilters,
        CanvasCameraState,
        canvasTaskKind,
        LifeGraphViewModel,
        GraphSaveStatus,
        GraphDisconnection;
import 'package:life_os/features/lifegraph/presentation/widgets/graph_node_sizes.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_theme.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:life_os/core/ui/hierarchy/heirarchy_view.dart';
import 'package:notes_api/notes_api.dart';
import 'package:goals_plugin/goals_logic.dart' show GoalsGraphContributor;
import 'package:projects_plugin/projects_logic.dart'
    show ProjectsGraphContributor;
import 'package:tasks_plugin/tasks_logic.dart' show TasksGraphContributor;
import 'package:tasks_api/tasks_api.dart' show wouldCreateSequenceCycle;
import 'widgets/markdown_note_dialog.dart';
import 'widgets/graph_note_creation_dialog.dart';
import 'widgets/graph_note_context_menu.dart';
import 'widgets/graph_directory_picker.dart';
import 'widgets/canvas_add_dialog.dart';
import 'widgets/canvas_context_menu.dart';
import 'widgets/canvas_switch_menu.dart';
import 'widgets/canvas_visuals.dart';
import 'widgets/canvas_note_preview.dart';
import 'widgets/canvas_editor_chrome.dart';
import 'widgets/canvas_display_menu.dart';
import 'widgets/canvas_filters_menu.dart';
import 'widgets/canvas_filter_group_dialog.dart';
import 'widgets/canvas_filter_group_membership.dart';
import 'widgets/canvas_search.dart';
import 'widgets/canvas_child_draft.dart';
import 'widgets/canvas_entity_editor.dart';
import 'canvas_export.dart';

/// Экран графа жизни: сфера -> цель -> проект -> задача.
///
/// Граф — это проекция данных из БД. [graph.GraphView] получает список
/// view-нод стримом из [LifeGraphViewModel] и сам рисует рёбра, анимации,
/// пан/зум и драг; правка/добавление/удаление идут через [graph.GraphAction]
/// и диалоги. Позиции нод авто-сохраняются в репозитории через ViewModel.
class LifeGraphScreen extends StatefulWidget {
  final LifeGraphViewModel viewModel;

  const LifeGraphScreen({
    super.key,
    required this.viewModel,
    this.pickDirectory = pickGraphDirectory,
    this.canvasChoices = const [],
    this.pickAttachments,
    this.initialFocusId,
  });
  final Future<String?> Function() pickDirectory;
  final List<CanvasSummary> canvasChoices;
  final Future<List<XFile>> Function(CanvasAttachmentKind)? pickAttachments;
  final String? initialFocusId;

  @override
  State<LifeGraphScreen> createState() => _LifeGraphScreenState();
}

enum _SelectionMenuAction {
  group,
  filterGroup,
  addToFilterGroup,
  disconnect,
  delete,
}

enum _BackgroundMenuAction { placeTask, placeEntity, createFrame }

enum _FrameMenuAction { rename, remove }

enum _CanvasMoreAction {
  focus,
  branch,
  disconnect,
  copyTitle,
  addToFilterGroup,
}

enum _CanvasFileMenuAction { open, delete, addToFilterGroup }

enum _CanvasTool { pointer, hand, frame }

enum _InsertionPanel { add, note }

class _PendingCanvasNode {
  _PendingCanvasNode({
    this.parentId,
    required this.kind,
    required this.position,
    required this.size,
    this.actions,
  });
  final String id = 'draft:${DateTime.now().microsecondsSinceEpoch}';
  final String? parentId;
  final String kind;
  final Offset position;
  final Size size;
  final GraphNodeActionContext? actions;
  GraphNodeDraft? data;
  bool saving = false;
  String title = '';
}

class _LifeGraphScreenState extends State<LifeGraphScreen> {
  static const _canvasClipboard = MethodChannel('pulse/canvas_clipboard');
  static const _pasteShortcut = SingleActivator(
    LogicalKeyboardKey.keyV,
    control: true,
    includeRepeats: false,
  );

  final graph.GraphViewCamera _camera = graph.GraphViewCamera();
  final _attachmentCache = CanvasAttachmentCache();
  final MenuController _canvasSwitchMenu = MenuController();
  late final _displayMenu = MenuController();
  late final _filterMenu = MenuController();
  late ({Set<String> kinds, Map<String, String> projects, Set<String> tags})
  _filterChoices = (
    kinds: <String>{},
    projects: <String, String>{},
    tags: <String>{},
  );
  late Future<void> _focusZoomWrites = Future.value();
  bool _writingFocusZoom = false;
  late final _canvasSearch = CanvasSearchController();
  final _editorBoundsKey = GlobalKey();
  final _toolsBoundsKey = GlobalKey();
  final _insertionTapGroup = Object();
  final _insertionFocus = FocusNode(debugLabel: 'Canvas insertion panel');
  _InsertionPanel? _insertionPanel;
  String? _syncedSphereId;
  late String? _pendingInitialFocusId = widget.initialFocusId;
  bool _allowPop = false;
  bool _closing = false;
  bool _exporting = false;
  bool _fileDropHover = false;
  bool _arranging = false;
  _CanvasTool _canvasTool = _CanvasTool.pointer;
  ({String id, GraphPresentedForm form})? _entityEditor;
  CanvasDisplayOptions _display = CanvasDisplayOptions(
    focusZoom: SettingsService.canvasFocusZoom.value,
  );
  final _filters = BehaviorSubject.seeded(const CanvasFilters());
  final _nodeScale = BehaviorSubject.seeded(1.0);
  late final _childDraft = BehaviorSubject<_PendingCanvasNode?>.seeded(null);

  late final _visibleNodes = Rx.combineLatest4(
    widget.viewModel.graphStream,
    _filters.stream,
    _nodeScale.stream,
    widget.viewModel.canvasFilterGroupsStream,
    (nodes, filters, scale, groups) => [
      for (final node in nodes)
        if (_includesNode(filters, node.id))
          if (scale == 1)
            node
          else
            graph.GraphNode(
              id: node.id,
              label: node.label,
              index: node.index,
              depth: node.depth,
              parentId: node.parentId,
              predecessorIds: node.predecessorIds,
              size: node.size * scale,
              position: node.position,
            ),
    ],
  ).shareReplay(maxSize: 1);

  late final _canvasNodes = Rx.combineLatest2(
    _visibleNodes,
    _childDraft.stream,
    (nodes, draft) => [
      ...nodes,
      if (draft != null)
        graph.GraphNode(
          id: draft.id,
          label: draft.data?.title ?? '',
          index: 0,
          depth: draft.parentId == null
              ? 0
              : (nodes
                            .where((node) => node.id == draft.parentId)
                            .firstOrNull
                            ?.depth ??
                        0) +
                    1,
          parentId: draft.parentId,
          size: draft.size,
          position: draft.position,
        ),
    ],
  ).shareReplay(maxSize: 1);

  late final _visibleNotes = Rx.combineLatest3(
    widget.viewModel.notesStream,
    _filters.stream,
    widget.viewModel.canvasFilterGroupsStream,
    (notes, filters, groups) => [
      if (filters.includesKind('note'))
        for (final note in notes)
          if (widget.viewModel.isCanvasNoteVisible(note.id)) note,
    ],
  ).shareReplay(maxSize: 1);

  late final _cardCount = Rx.combineLatest2(
    _visibleNodes,
    _visibleNotes,
    (nodes, notes) => nodes.length + notes.length,
  ).distinct().shareReplay(maxSize: 1);

  bool _includesNode(CanvasFilters filters, String id) {
    if (!widget.viewModel.isCanvasNodeVisible(id)) return false;
    if (!filters.active) return true;
    final node = widget.viewModel.canvasEntityData(id);
    return node != null &&
        filters.includesCard(
          node,
          filters.projects.isEmpty
              ? null
              : widget.viewModel.canvasProjectFor(id)?.id,
        );
  }

  Future<void> _arrangeNodes() async {
    if (_arranging) return;
    setState(() => _arranging = true);
    try {
      await widget.viewModel.arrangeNodes();
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _camera.fitView();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.graphArrangeError)));
    } finally {
      if (mounted) setState(() => _arranging = false);
    }
  }

  Future<void> _resetNodeSizes() async {
    try {
      await widget.viewModel.resetNodeSizes();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.graphResetSizesError)),
      );
    }
  }

  Future<void> _reloadCanvas() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.reloadCanvasTitle),
        content: Text(context.l10n.reloadCanvasBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.reload),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      _attachmentCache.clear();
      await widget.viewModel.reloadCanvasBoard();
      if (mounted) {
        setState(() => _syncedSphereId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.canvasLoaded(
                AndroidGraphFiles.displayPath(
                  widget.viewModel.canvasBoardPath!,
                ),
              ),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _exportCanvas() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final path = await widget.viewModel.exportCanvas();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.canvasExported(AndroidGraphFiles.displayPath(path)),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.canvasExportError(error.toString())),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _restoreDisplayOptions();
    widget.viewModel.canvasDisplayOptions.addListener(_onSavedDisplayChanged);
    widget.viewModel.canvasCameraRestoration.addListener(_restoreSavedCamera);
    SettingsService.canvasFocusZoom.addListener(_onDefaultFocusZoomChanged);
    // При каждом заходе в граф подтягиваем заметки из хранилища и Obsidian.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.viewModel.refreshNotes());
    });
  }

  //TODO
  @override
  void didUpdateWidget(LifeGraphScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.canvasDisplayOptions.removeListener(
        _onSavedDisplayChanged,
      );
      oldWidget.viewModel.canvasCameraRestoration.removeListener(
        _restoreSavedCamera,
      );
      _attachmentCache.clear();
      _restoreDisplayOptions();
      widget.viewModel.canvasDisplayOptions.addListener(_onSavedDisplayChanged);
      widget.viewModel.canvasCameraRestoration.addListener(_restoreSavedCamera);
    }
  }

  @override
  void dispose() {
    _insertionFocus.dispose();
    _saveCurrentCamera();
    widget.viewModel.canvasDisplayOptions.removeListener(
      _onSavedDisplayChanged,
    );
    widget.viewModel.canvasCameraRestoration.removeListener(
      _restoreSavedCamera,
    );
    SettingsService.canvasFocusZoom.removeListener(_onDefaultFocusZoomChanged);
    _canvasSearch.dispose();
    _attachmentCache.dispose();
    super.dispose();
    unawaited(_filters.close());
    unawaited(_nodeScale.close());
    unawaited(_childDraft.close());
    unawaited(
      widget.viewModel.dispose().catchError((Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return UpdateBlocker(
      blocked: false,
      canInstall: () => _childDraft.value == null && _entityEditor == null,
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    return PopScope<CanvasSummary>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _closing) return;
        final deleted = widget.viewModel.canvasDeleted.value;
        if (!deleted && result == null && _childDraft.value != null) {
          _cancelChildDraft();
          return;
        }
        if (!deleted && result == null && _canvasSearch.isExpanded) {
          _canvasSearch.close();
          return;
        }
        if (!deleted && result == null && _canvasSwitchMenu.isOpen) {
          _canvasSwitchMenu.close();
          return;
        }
        if (!deleted && result == null && _displayMenu.isOpen) {
          _displayMenu.close();
          return;
        }
        if (!deleted && result == null && _filterMenu.isOpen) {
          _filterMenu.close();
          return;
        }
        if (!deleted && result == null && _entityEditor != null) {
          setState(() => _entityEditor = null);
          return;
        }
        _saveCurrentCamera();
        _closing = true;
        try {
          if (!widget.viewModel.isClosing) await widget.viewModel.flush();
          if (!mounted) return;
          setState(() => _allowPop = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).pop(result);
          });
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.graphExitSaveError)),
            );
          }
        } finally {
          _closing = false;
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.surfaceDim,
        body: SafeArea(
          child: CallbackShortcuts(
            bindings: widget.viewModel.isIndependentCanvas
                ? {
                    const SingleActivator(
                      LogicalKeyboardKey.keyF,
                      control: true,
                    ): _searchCanvas,
                    const SingleActivator(LogicalKeyboardKey.keyF, meta: true):
                        _searchCanvas,
                  }
                : const {},
            child: Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    onPointerSignal: (_) => _closeCanvasMenus(),
                    onPointerPanZoomStart: (_) => _closeCanvasMenus(),
                    child: ValueListenableBuilder<bool>(
                      valueListenable: widget.viewModel.canvasDeleted,
                      builder: (context, deleted, _) => deleted
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(context.l10n.canvasDeletedDuringSync),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.maybePop(context),
                                    child: Text(context.l10n.goBack),
                                  ),
                                ],
                              ),
                            )
                          : _buildContent(context),
                    ),
                  ),
                ),
                if (!widget.viewModel.isIndependentCanvas)
                  Positioned(
                    top: 16,
                    left: 16,
                    child: graph.ControlButton(
                      theme: AppGraphThemes.of(context),
                      icon: Icons.arrow_back_rounded,
                      tooltip: context.l10n.back,
                      onTap: () => Navigator.maybePop(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return StreamBuilder<List<graph.GraphNode>>(
      stream: widget.viewModel.graphStream,
      builder: (context, snapshot) {
        final nodes = snapshot.data ?? const <graph.GraphNode>[];
        final sphereId = widget.viewModel.currentGraphId;
        if (sphereId == null) {
          _syncedSphereId = null;
          return const _EmptyState();
        }

        final independent = widget.viewModel.isIndependentCanvas;
        final ready =
            independent ||
            nodes.any((n) => n.parentId == null && n.id == sphereId);
        if (ready) _maybeFit(sphereId);
        final stale = _syncedSphereId != sphereId;
        final editor = _entityEditor;

        return Stack(
          children: [
            Positioned.fill(
              child: _canvasDropTarget(
                graph.GraphView(
                  key: ValueKey(sphereId),
                  onSelectionContextMenu: _showSelectionMenu,
                  onBackgroundContextMenu: ready ? _showCreationMenu : null,
                  frames: independent ? widget.viewModel.canvasFrames : null,
                  startFrameDrag: independent
                      ? widget.viewModel.startCanvasFrameDrag
                      : null,
                  startFrameResize: independent
                      ? (id, edge) => widget.viewModel.startCanvasFrameDrag(
                          id,
                          resizeEdge: edge,
                        )
                      : null,
                  onFrameContextMenu: independent ? _showFrameMenu : null,
                  onFrameLabelSubmitted: independent
                      ? (id, label) => unawaited(
                          _changeBoardPlacement(
                            () => widget.viewModel.renameCanvasFrame(id, label),
                          ),
                        )
                      : null,
                  canStartConnection: _canStartConnection,
                  canConnect: _canConnect,
                  onConnect: _connectNodes,
                  nodes: independent
                      ? _canvasNodes
                      : widget.viewModel.graphStream,
                  notes: independent
                      ? _visibleNotes
                      : widget.viewModel.notesStream,
                  onAction: _onAction,
                  camera: _camera,
                  initialViewport: _cameraViewport(
                    widget.viewModel.canvasCamera,
                  ),
                  onViewportChanged: independent
                      ? _onCanvasViewportChanged
                      : null,
                  theme: AppGraphThemes.of(context),
                  showControls: !independent,
                  showGrid: !independent || _display.grid,
                  straightEdges: independent && _display.straight,
                  unbounded: independent,
                  panTool: independent && _canvasTool == _CanvasTool.hand,
                  animateTransitions:
                      !independent ||
                      (_display.animations &&
                          !MediaQuery.disableAnimationsOf(context)),
                  layout: appGraphLayout(
                    worldSize: widget.viewModel.canvasWorldSize,
                  ),
                  nodeBuilder: _nodeBuilder,
                  nodePainterBuilder:
                      _display.experimentalEngine || _display.passiveCards
                      ? _nodePainter
                      : null,
                  sceneCardAdapter: _display.experimentalEngine
                      ? _sceneCard
                      : null,
                  noteBuilder: _noteBuilder,
                  noteContentRevision: (
                    _canvasTool,
                    _attachmentCache.generation,
                  ),
                  nodeContentRevision: _nodeContentRevision,
                  doubleTapCreatesRoot: false,
                  longPressDeletes: false,
                  notesDeletable: true,
                ),
                enabled: independent,
              ),
            ),
            if (stale)
              Positioned.fill(
                child: Center(
                  child: CircularProgressIndicator(
                    color: context.colors.primary,
                  ),
                ),
              ),
            if (independent) ...[
              Positioned.fill(child: _editorChrome()),
              Positioned.fill(
                child: CanvasEntityEditorPanel(
                  form: editor?.form,
                  boundsKey: _editorBoundsKey,
                  creating:
                      _childDraft.value?.parentId == null &&
                      _childDraft.value != null,
                  onDraftChanged: (data) {
                    final draft = _childDraft.value;
                    if (draft == null ||
                        draft.parentId != null ||
                        draft.saving) {
                      return;
                    }
                    setState(() {
                      draft.data = data;
                      _childDraft.add(draft);
                    });
                  },
                  onClose: () {
                    if (mounted &&
                        identical(_entityEditor?.form, editor?.form)) {
                      _closeEntityEditor();
                    }
                  },
                ),
              ),
            ] else ...[
              Positioned(
                left: 18,
                bottom: 18,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StatsChip(count: nodes.length),
                    if (ready && nodes.length > 1)
                      IconButton(
                        tooltip: context.l10n.arrangeBranches,
                        icon: const Icon(Icons.account_tree_outlined),
                        onPressed: _arranging ? null : _arrangeNodes,
                      ),
                    if (ready && widget.viewModel.hasCustomNodeSizes)
                      IconButton(
                        tooltip: context.l10n.resetNodeSizes,
                        icon: const Icon(Icons.aspect_ratio_rounded),
                        onPressed: _resetNodeSizes,
                      ),
                  ],
                ),
              ),
              Positioned(
                right: 18,
                top: 18,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _SphereDropdown(viewModel: widget.viewModel),
                    const SizedBox(width: 10),
                    _SaveBadge(viewModel: widget.viewModel),
                    if (widget.viewModel.canExportCanvas)
                      IconButton(
                        tooltip: context.l10n.exportCanvas,
                        onPressed: _exporting ? null : _exportCanvas,
                        icon: const Icon(Icons.file_upload_outlined),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _canvasDropTarget(Widget child, {required bool enabled}) => DropTarget(
    key: const ValueKey('canvas-file-drop'),
    enable: enabled && !_closing && (ModalRoute.of(context)?.isCurrent ?? true),
    onDragEntered: (_) => setState(() => _fileDropHover = true),
    onDragExited: (_) => setState(() => _fileDropHover = false),
    onDragDone: (details) async {
      setState(() => _fileDropHover = false);
      if (widget.viewModel.isClosing ||
          !(ModalRoute.of(context)?.isCurrent ?? true)) {
        return;
      }
      final point = _camera.scenePoint(details.globalPosition);
      final panel = _editorBoundsKey.currentContext?.findRenderObject();
      if (point == null ||
          (_entityEditor != null &&
              panel is RenderBox &&
              (panel.localToGlobal(Offset.zero) & panel.size).contains(
                details.globalPosition,
              ))) {
        return;
      }
      await _changeBoardPlacement(
        () => _addCanvasFiles(details.files.whereType<DropItemFile>(), point),
      );
    },
    child: Stack(
      fit: StackFit.expand,
      children: [
        Focus(
          canRequestFocus: false,
          onKeyEvent: _handleCanvasPaste,
          child: child,
        ),
        if (_fileDropHover)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: .05),
                border: Border.all(color: context.colors.primary, width: 2),
              ),
              child: Center(
                child: CanvasToolSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(context.l10n.dropFilesOnCanvas),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  KeyEventResult _handleCanvasPaste(FocusNode _, KeyEvent event) {
    final model = widget.viewModel;
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.windows ||
        !_pasteShortcut.accepts(event, HardwareKeyboard.instance) ||
        !model.isIndependentCanvas ||
        _closing ||
        model.isClosing ||
        !(ModalRoute.of(context)?.isCurrent ?? true) ||
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<EditableText>() !=
            null) {
      return KeyEventResult.ignored;
    }
    final point = _camera.viewportCenter;
    if (point == null) return KeyEventResult.ignored;
    unawaited(_pasteCanvasFiles(model, point));
    return KeyEventResult.handled;
  }

  Future<void> _pasteCanvasFiles(LifeGraphViewModel model, Offset point) =>
      _changeBoardPlacement(() async {
        final Object? content;
        try {
          content = await _canvasClipboard.invokeMethod<Object>('read');
        } on MissingPluginException {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.canvasClipboardRestart)),
            );
          }
          return;
        }
        if (!mounted || widget.viewModel != model || model.isClosing) return;

        if (content is Uint8List) {
          const name = 'Clipboard.png';
          if (!await canPreviewCanvasAttachment(name, content)) {
            throw const FormatException('Invalid clipboard image');
          }
          if (!mounted || widget.viewModel != model || model.isClosing) return;
          await model.addAttachment(name, content, point);
        } else if (content is List) {
          final files = <XFile>[
            for (final path in content.whereType<String>())
              if (await File(path).exists()) XFile(path),
          ];
          if (!mounted || widget.viewModel != model || model.isClosing) return;
          await _addCanvasFiles(files, point);
        }
      });

  Widget _editorChrome() => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 660;
      final short = constraints.maxHeight < 450;
      final horizontalZoom = short || (!wide && _entityEditor != null);
      const toolSize = 38.0;
      const gap = 7.0;
      final toolInset = math.min(
        14 + toolSize + gap,
        constraints.maxHeight / 4,
      );
      Widget tool(
        IconData icon,
        String title,
        VoidCallback? action, {
        bool active = false,
      }) => graph.ControlButton(
        theme: AppGraphThemes.of(context),
        icon: icon,
        tooltip: title,
        onTap: action,
        active: active,
        size: toolSize,
      );
      final status = _SaveBadge(viewModel: widget.viewModel, compact: !wide);
      final actions = <Widget>[
        Flexible(
          child: ListenableBuilder(
            listenable: _canvasSearch,
            builder: (_, _) => StreamBuilder<List<graph.GraphNote>>(
              stream: widget.viewModel.notesStream,
              builder: (_, _) => CanvasSearchControl(
                controller: _canvasSearch,
                cards: _canvasSearch.isExpanded
                    ? _canvasSearchCards()
                    : const [],
                onSelected: (result) => unawaited(_selectSearchResult(result)),
              ),
            ),
          ),
        ),
        StreamBuilder<List<CanvasFilterGroup>>(
          stream: widget.viewModel.canvasFilterGroupsStream,
          initialData: widget.viewModel.canvasFilterGroups,
          builder: (_, snapshot) => CanvasFiltersMenu(
            controller: _filterMenu,
            value: _filters.value,
            availableKinds: _filterChoices.kinds,
            availableProjects: _filterChoices.projects,
            availableTags: _filterChoices.tags,
            groups: snapshot.data ?? const [],
            onGroupVisibilityChanged: (id, visible) => unawaited(
              _changeBoardPlacement(
                () => widget.viewModel.updateCanvasFilterGroup(
                  id,
                  visible: visible,
                ),
              ),
            ),
            onRenameGroup: (group) => unawaited(_editFilterGroup(group: group)),
            onRemoveGroup: (group) => unawaited(
              _changeBoardPlacement(
                () => widget.viewModel.removeCanvasFilterGroup(group.id),
              ),
            ),
            onResetGroups: () => unawaited(
              _changeBoardPlacement(
                () => widget.viewModel.showCanvasFilterGroups(),
              ),
            ),
            onChanged: _applyFilters,
            onOpen: _prepareCanvasFilters,
          ),
        ),
        CanvasDisplayMenu(
          controller: _displayMenu,
          value: _display,
          onChanged: _applyDisplay,
          onOpen: _closeCanvasMenus,
          canResetSizes: widget.viewModel.hasCustomNodeSizes,
          resetSizes: _resetNodeSizes,
          saveInCanvas: widget.viewModel.canvasDisplayOptions.value != null,
          onSaveInCanvasChanged: widget.viewModel.isIndependentCanvas
              ? _setSaveDisplayInCanvas
              : null,
        ),
        if (wide) status,
        tool(
          Icons.ios_share_rounded,
          context.l10n.exportCanvas,
          _exporting ? null : _chooseCanvasExport,
        ),
      ];

      final zoom = <Widget>[
        SizedBox.square(
          key: const ValueKey('canvas-zoom-indicator'),
          //dimension: toolSize,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainer.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.colors.borderGlass),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ValueListenableBuilder<double>(
                  valueListenable: _camera.scale,
                  builder: (context, value, _) => Text(
                    '${(value * 100).round()}%',
                    style: TextStyle(
                      color: context.colors.onSurfaceVariant,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        tool(Icons.add, context.l10n.zoomIn, () => _camera.zoomBy(1.25)),
        tool(Icons.remove, context.l10n.zoomOut, () => _camera.zoomBy(.8)),
        tool(Icons.fit_screen, context.l10n.fitCanvas, () => _camera.fitView()),
      ];
      List<Widget> spaced(List<Widget> children, Axis axis) => [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0)
            axis == Axis.horizontal
                ? const SizedBox(width: gap)
                : const SizedBox(height: gap),
          children[index],
        ],
      ];
      final actionRow = ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(160, constraints.maxWidth - (wide ? 185 : 28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: spaced(actions, Axis.horizontal),
        ),
      );
      return Stack(
        children: [
          Positioned(
            top: 14,
            left: 14,
            right: 14,
            child: Row(
              children: [
                tool(
                  Icons.arrow_back_rounded,
                  context.l10n.back,
                  () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: gap),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: LayoutBuilder(
                        builder: (_, navigation) => CanvasSwitchMenu(
                          title: widget.viewModel.canvasTitle!,
                          compact: !wide || navigation.maxWidth < 240,
                          canvases: widget.canvasChoices,
                          currentId: widget.viewModel.currentCanvasId,
                          controller: _canvasSwitchMenu,
                          onSelected: _switchCanvas,
                        ),
                      ),
                    ),
                  ),
                ),
                if (wide) ...[const SizedBox(width: 12), actionRow],
                if (!wide) ...[const SizedBox(width: gap), status],
              ],
            ),
          ),
          if (!wide)
            Positioned(
              top: 14 + toolSize + gap,
              left: 14,
              right: 14,
              child: Align(alignment: Alignment.centerRight, child: actionRow),
            ),
          Positioned(
            top: toolInset,
            bottom: toolInset,
            left: 14,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TapRegion(
                groupId: _insertionTapGroup,
                child: Stack(
                  key: _toolsBoundsKey,
                  clipBehavior: Clip.none,
                  children: [
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: GlassPanel(child: SizedBox.expand()),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          key: const ValueKey('canvas-tools'),
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            tool(
                              Icons.find_in_page_outlined,
                              context.l10n.canvasNotes,
                              () => _searchCanvas(notesOnly: true),
                            ),
                            tool(
                              Icons.pan_tool_outlined,
                              context.l10n.handTool,
                              () => _toggleCanvasTool(_CanvasTool.hand),
                              active: _canvasTool == _CanvasTool.hand,
                            ),
                            tool(
                              Icons.select_all,
                              context.l10n.boxSelection,
                              () => _toggleCanvasTool(_CanvasTool.frame),
                              active: _canvasTool == _CanvasTool.frame,
                            ),
                            tool(
                              Icons.note_add_outlined,
                              context.l10n.addGraphNote,
                              () => _toggleInsertionPanel(_InsertionPanel.note),
                              active: _insertionPanel == _InsertionPanel.note,
                            ),
                            tool(
                              Icons.add,
                              context.l10n.addCard,
                              _showAddCanvasObjects,
                              active: _insertionPanel == _InsertionPanel.add,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14 + toolSize + 8 + 8,
            top: toolInset,
            bottom: toolInset,
            width: math.min(
              360,
              math.max(0, constraints.maxWidth - toolSize - 58),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TapRegion(
                groupId: _insertionTapGroup,
                onTapOutside: (_) => _closeInsertionPanel(),
                child: Focus(
                  focusNode: _insertionFocus,
                  canRequestFocus: _insertionPanel != null,
                  onKeyEvent: (_, event) {
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.escape) {
                      _closeInsertionPanel();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: AnimatedSwitcher(
                    key: const ValueKey('canvas-insertion-motion'),
                    duration:
                        _display.animations &&
                            !MediaQuery.disableAnimationsOf(context)
                        ? const Duration(milliseconds: 220)
                        : Duration.zero,
                    reverseDuration:
                        _display.animations &&
                            !MediaQuery.disableAnimationsOf(context)
                        ? const Duration(milliseconds: 160)
                        : Duration.zero,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      clipBehavior: Clip.none,
                      children: [...previous, ?current],
                    ),
                    transitionBuilder: (child, animation) {
                      final inactive = child.key != ValueKey(_insertionPanel);
                      return IgnorePointer(
                        ignoring: inactive,
                        child: ExcludeSemantics(
                          excluding: inactive,
                          child: FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(-.04, 0),
                                end: Offset.zero,
                              ).animate(animation),
                              child: ScaleTransition(
                                alignment: Alignment.centerLeft,
                                scale: Tween<double>(
                                  begin: .96,
                                  end: 1,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: _insertionPanel == null
                        ? null
                        : KeyedSubtree(
                            key: ValueKey(_insertionPanel),
                            child: BackdropGroup(
                              child: HeaderGlass(
                                child: Material(
                                  key: const ValueKey('canvas-insertion-panel'),
                                  color: context.colors.surfaceContainer
                                      .withValues(alpha: .94),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    side: BorderSide(
                                      color: context.colors.borderGlass,
                                    ),
                                  ),
                                  child: _insertionPanel == _InsertionPanel.note
                                      ? GraphNoteCreationOptions(
                                          twoColumnGrid: true,
                                          canCreateMarkdown: widget
                                              .viewModel
                                              .canCreateMarkdown,
                                          onClose: _closeInsertionPanel,
                                          onSelected: (choice) {
                                            _closeInsertionPanel();
                                            unawaited(
                                              _createNoteFromChoice(choice),
                                            );
                                          },
                                        )
                                      : CanvasAddPanel(
                                          editors: GraphNodeDialogs(
                                            registry:
                                                widget.viewModel.nodeEditors,
                                            commands: widget.viewModel.commands,
                                          ).standaloneEditors,
                                          onClose: _closeInsertionPanel,
                                          onSelected: (choice) {
                                            _closeInsertionPanel();
                                            unawaited(_selectCanvasAdd(choice));
                                          },
                                        ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (!short || wide)
            Positioned(
              bottom: 14,
              left: 14,
              right: wide ? null : (horizontalZoom ? 200 : 80),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: CanvasToolSurface(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(
                        80,
                        math.min(
                          wide ? 385 : 290,
                          constraints.maxWidth - (wide ? 334 : 94),
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: StreamBuilder<int>(
                        stream: _cardCount,
                        initialData:
                            widget.viewModel.graph.length +
                            widget.viewModel.notes.length,
                        builder: (_, snapshot) => Text(
                          wide
                              ? context.l10n.canvasCardCountWithHint(
                                  context.l10n.canvasCardCount(
                                    snapshot.data ?? 0,
                                  ),
                                )
                              : context.l10n.canvasCardCount(
                                  snapshot.data ?? 0,
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            bottom: 14,
            right: 14,
            child: horizontalZoom
                ? Row(children: spaced(zoom, Axis.horizontal))
                : Column(children: spaced(zoom, Axis.vertical)),
          ),
        ],
      );
    },
  );

  void _toggleCanvasTool(_CanvasTool tool) {
    setState(
      () => _canvasTool = _canvasTool == tool ? _CanvasTool.pointer : tool,
    );
    _camera.setSelectionMode(_canvasTool == _CanvasTool.frame);
  }

  void _closeCanvasMenus() {
    _closeInsertionPanel();
    if (_canvasSwitchMenu.isOpen) _canvasSwitchMenu.close();
    if (_displayMenu.isOpen) _displayMenu.close();
    if (_filterMenu.isOpen) _filterMenu.close();
    _canvasSearch.close();
  }

  Future<void> _switchCanvas(CanvasSummary next) async {
    if (!mounted || _closing || widget.viewModel.isClosing) return;
    await Navigator.of(context).maybePop(next);
  }

  void _searchCanvas({bool notesOnly = false}) {
    _closeInsertionPanel();
    if (_canvasSwitchMenu.isOpen) _canvasSwitchMenu.close();
    if (_displayMenu.isOpen) _displayMenu.close();
    if (_filterMenu.isOpen) _filterMenu.close();
    _canvasSearch.open(notesOnly: notesOnly);
  }

  List<CanvasSearchResult> _canvasSearchCards() {
    final model = widget.viewModel;
    return <CanvasSearchResult>[
      for (final view in model.graph)
        if (model.nodeById(view.id) case final node?)
          (
            id: node.id,
            kind: node.kind,
            title: node.title,
            details: node.subtitle,
          ),
      for (final note in model.notes)
        (
          id: note.id,
          kind: 'note',
          details: note.text,
          title: note.source != null
              ? p.basenameWithoutExtension(note.source!.path)
              : note.text
                        .split('\n')
                        .map((line) => line.trim())
                        .where((line) => line.isNotEmpty)
                        .firstOrNull ??
                    context.l10n.blankSticker,
        ),
    ];
  }

  Future<void> _selectSearchResult(CanvasSearchResult result) async {
    final model = widget.viewModel;
    if (!mounted || model.isClosing) return;
    final note = result.kind == 'note';
    final included = note
        ? _filters.value.includesKind('note') &&
              model.isCanvasNoteVisible(result.id)
        : _includesNode(_filters.value, result.id);
    if (!included) {
      final hiddenByGroup = note
          ? !model.isCanvasNoteVisible(result.id)
          : !model.isCanvasNodeVisible(result.id);
      if (hiddenByGroup) {
        await model.showCanvasFilterGroups(cardId: result.id, note: note);
        if (!mounted || widget.viewModel != model || model.isClosing) return;
      }
      _applyFilters(const CanvasFilters());
      await WidgetsBinding.instance.endOfFrame;
    }
    // Let the keyboard dismiss before calculating the viewport's center.
    final deadline = DateTime.now().add(const Duration(milliseconds: 600));
    while (mounted &&
        View.of(context).viewInsets.bottom > 0 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    if (mounted && !model.isClosing) {
      _focusCanvasCard(result.id, note: note);
    }
  }

  void _applyFilters(CanvasFilters filters) {
    if (widget.viewModel.isClosing) return;
    setState(() => _filters.add(filters));
    final saved = widget.viewModel.canvasDisplayOptions.value;
    if (saved != null) {
      widget.viewModel.setCanvasDisplayOptions(
        saved.copyWith(filters: filters),
      );
    }
  }

  void _prepareCanvasFilters() {
    _closeCanvasMenus();
    final model = widget.viewModel;
    final kinds = <String>{if (model.notes.isNotEmpty) 'note'};
    final projects = <String, String>{};
    final tags = <String>{};
    for (final view in model.graph) {
      final node = model.nodeById(view.id);
      if (node == null) continue;
      kinds.add(canvasTaskKind(node.kind));
      if (model.canvasProjectFor(node.id) case final project?) {
        projects[project.id] = project.title;
      }
      if (node.attributes['tagNames'] case final Iterable names) {
        tags.addAll(names.whereType<String>());
      }
    }
    setState(
      () => _filterChoices = (kinds: kinds, projects: projects, tags: tags),
    );
  }

  void _restoreDisplayOptions() {
    _display =
        widget.viewModel.canvasDisplayOptions.value ??
        CanvasDisplayOptions(focusZoom: SettingsService.canvasFocusZoom.value);
    if (_nodeScale.value != _display.nodeScale) {
      _nodeScale.add(_display.nodeScale);
    }
    if (_filters.value != _display.filters) {
      _filters.add(_display.filters);
    }
  }

  void _onSavedDisplayChanged() {
    if (!mounted) return;
    setState(() {
      // Disabling persistence keeps the current appearance for this session.
      if (widget.viewModel.canvasDisplayOptions.value != null) {
        _restoreDisplayOptions();
      }
    });
  }

  void _setSaveDisplayInCanvas(bool enabled) {
    if (widget.viewModel.isClosing) return;
    widget.viewModel.setCanvasDisplayOptions(
      enabled ? _display.copyWith(filters: _filters.value) : null,
      camera: enabled ? _currentCamera() : null,
    );
  }

  graph.GraphCameraViewport? _cameraViewport(CanvasCameraState? state) =>
      state == null
      ? null
      : (center: Offset(state.centerX, state.centerY), scale: state.zoom);

  CanvasCameraState? _currentCamera() {
    final center = _camera.viewportCenter;
    return center == null
        ? null
        : CanvasCameraState(
            centerX: center.dx,
            centerY: center.dy,
            zoom: _camera.scale.value,
          );
  }

  void _saveCurrentCamera() {
    if (widget.viewModel.isClosing) return;
    if (_currentCamera() case final state?) {
      widget.viewModel.updateCanvasCamera(state);
    }
  }

  void _onCanvasViewportChanged(graph.GraphCameraViewport viewport) {
    widget.viewModel.updateCanvasCamera(
      CanvasCameraState(
        centerX: viewport.center.dx,
        centerY: viewport.center.dy,
        zoom: viewport.scale,
      ),
    );
    final id = _pendingInitialFocusId;
    if (id == null) return;
    final node = widget.viewModel.nodeById(id);
    if (node == null) return;
    _pendingInitialFocusId = null;
    // The camera publishes its first viewport after restoring or fitting the
    // board. Focus only then, so the initial fit cannot override the selection.
    unawaited(
      Future<void>.microtask(
        () => _selectSearchResult((
          id: id,
          kind: node.kind,
          title: node.title,
          details: node.subtitle,
        )),
      ),
    );
  }

  void _restoreSavedCamera() {
    final model = widget.viewModel;
    final state = model.canvasCameraRestoration.value;
    if (state == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.viewModel == model && model.canvasCamera == state) {
        _camera.restoreViewport(_cameraViewport(state)!);
      }
    });
  }

  void _onDefaultFocusZoomChanged() {
    if (!mounted ||
        _writingFocusZoom ||
        widget.viewModel.canvasDisplayOptions.value != null) {
      return;
    }
    setState(() {
      _display = _display.copyWith(
        focusZoom: SettingsService.canvasFocusZoom.value,
      );
    });
  }

  void _applyDisplay(CanvasDisplayOptions result) {
    if (widget.viewModel.isClosing) return;
    // Resetting display preferences leaves the independently selected filters.
    result = result.copyWith(filters: _filters.value);
    final zoomChanged = _display.focusZoom != result.focusZoom;
    setState(() {
      if (_display.nodeScale != result.nodeScale) {
        _nodeScale.add(result.nodeScale);
      }
      _display = result;
    });
    if (widget.viewModel.canvasDisplayOptions.value != null) {
      widget.viewModel.setCanvasDisplayOptions(result);
    } else if (zoomChanged) {
      // Keep rapid slider updates in order while the canvas updates immediately.
      _focusZoomWrites = _focusZoomWrites.then((_) async {
        // Earlier writes must not roll the slider back while it is being dragged.
        _writingFocusZoom = true;
        try {
          await SettingsService.setCanvasFocusZoom(result.focusZoom);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.graphActionError)),
            );
          }
        } finally {
          _writingFocusZoom = false;
        }
      });
    }
  }

  void _closeInsertionPanel() {
    if (_insertionPanel != null && mounted) {
      _insertionFocus.unfocus();
      setState(() => _insertionPanel = null);
    }
  }

  void _toggleInsertionPanel(_InsertionPanel panel) {
    final next = _insertionPanel == panel ? null : panel;
    _closeCanvasMenus();
    setState(() => _insertionPanel = next);
    if (next != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _insertionPanel == next) {
          _insertionFocus.requestFocus();
        }
      });
    }
  }

  void _showAddCanvasObjects() => _toggleInsertionPanel(_InsertionPanel.add);

  Future<void> _selectCanvasAdd(Object action) async {
    final model = widget.viewModel;
    if (model.isClosing) return;
    final point =
        _camera.viewportCenter ??
        const Offset(
          LifeGraphViewModel.worldCenter,
          LifeGraphViewModel.worldCenter,
        );
    final dialogs = GraphNodeDialogs(
      registry: model.nodeEditors,
      commands: model.commands,
    );
    if (action == CanvasAddAction.existingObject) {
      await _pickCanvasEntity(point);
    } else if (action == CanvasAddAction.frame) {
      await _changeBoardPlacement(
        () => model.createCanvasFrame(point, centered: true),
      );
    } else if (action == CanvasAddAction.fileLibrary) {
      await _placeLibraryFile(point);
    } else if (action is GraphNodeEditor) {
      await _showStandaloneCanvasForm(dialogs, action, point);
    }
  }

  Future<void> _addCanvasFiles(Iterable<XFile> files, Offset point) async {
    final model = widget.viewModel;
    for (final (index, file) in files.indexed) {
      if (!mounted || widget.viewModel != model || model.isClosing) return;
      final position = point + Offset(32.0 * index, 32.0 * index);
      if (canvasAttachmentKind(file.name) == null) {
        await model.linkAttachment(file.name, file.path, position);
      } else {
        final bytes = await file.readAsBytes();
        final valid = await canPreviewCanvasAttachment(file.name, bytes);
        if (!mounted || widget.viewModel != model || model.isClosing) return;
        if (valid) {
          await model.addAttachment(file.name, bytes, position);
        } else {
          await model.linkAttachment(file.name, file.path, position);
        }
      }
    }
  }

  Future<void> _placeLibraryFile(Offset point) =>
      _changeBoardPlacement(() async {
        final model = widget.viewModel;
        final files = await model.attachments?.listAttachments() ?? [];
        if (!mounted || model.isClosing) return;
        final selected = await showDialog<CanvasAttachment>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(context.l10n.filesFromLibrary),
            children: [
              if (files.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(context.l10n.noCanvasFiles),
                ),
              for (final file in files)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, file),
                  child: Text(file.name),
                ),
            ],
          ),
        );
        if (selected != null &&
            mounted &&
            widget.viewModel == model &&
            !model.isClosing) {
          await model.placeAttachment(selected, point);
        }
      });

  Future<void> _openAttachment(graph.GraphNote note) async {
    final storage = widget.viewModel.attachments;
    final source = note.source;
    if (storage == null || source == null) return;
    if (source.sourceId == 'canvas') {
      final id = p.basenameWithoutExtension(source.path);
      final target = widget.canvasChoices
          .where((canvas) => canvas.id == id)
          .firstOrNull;
      if (target != null) {
        Navigator.of(context).pop(target);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.resourceUnavailable)),
        );
      }
      return;
    }
    if (source.sourceId == 'attachment' &&
        canvasAttachmentKind(source.path) == null) {
      try {
        if (!await openResourceFile(source.path) && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.resourceUnavailable)),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
      return;
    }
    await showCanvasAttachment(
      context,
      name: p.basename(source.path),
      path: source.path,
      read: storage.readAttachment,
      linked: source.sourceId == 'attachment-link',
      cache: _attachmentCache,
    );
  }

  Future<void> _showStandaloneCanvasForm(
    GraphNodeDialogs dialogs,
    GraphNodeEditor editor,
    Offset point,
  ) {
    final model = widget.viewModel;
    final create = model.standaloneCreationAt(point);
    final pending = _PendingCanvasNode(
      kind: editor.kind,
      position: point,
      size: model.nodePresentations.sizeFor(editor.kind),
    );
    return dialogs.createStandalone(
      context,
      editor,
      (draft, active) async {
        if (!identical(_childDraft.value, pending) || pending.saving) {
          throw StateError('Черновик больше недоступен.');
        }
        pending.saving = true;
        try {
          final id = await create(
            draft,
            () => active() && mounted && identical(_childDraft.value, pending),
          );
          if (!mounted) return id;
          _childDraft.add(null);
          if (!_includesNode(_filters.value, id)) {
            _applyFilters(const CanvasFilters());
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _camera.focusCard(id);
          });
          return id;
        } finally {
          pending.saving = false;
        }
      },
      present: (_, form) async {
        if (_childDraft.value?.saving == true) return;
        _closeCanvasMenus();
        _childDraft.add(pending);
        setState(() => _entityEditor = (id: pending.id, form: form));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(_childDraft.value, pending)) {
            _centerTaskBesideEditor(pending.id);
          }
        });
      },
    );
  }

  void _closeEntityEditor() {
    final draft = _childDraft.value;
    if (draft?.saving == true) return;
    if (draft != null && draft.parentId == null) _childDraft.add(null);
    setState(() => _entityEditor = null);
  }

  Future<void> _chooseCanvasExport() async {
    final format = await showDialog<CanvasExportFormat>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.exportCanvas),
        children: [
          for (final format in CanvasExportFormat.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, format),
              child: Text(format.label),
            ),
        ],
      ),
    );
    if (format == null || !mounted || _exporting) return;
    if (format == CanvasExportFormat.pulse &&
        widget.viewModel.canExportCanvas) {
      await _exportCanvas();
      return;
    }
    setState(() => _exporting = true);
    try {
      final model = widget.viewModel;
      final language = context.l10n.localeName;
      final result = await saveCanvasExport(
        format,
        model.canvasTitle!,
        await model.snapshotCanvas(),
        straight: _display.straight,
        languageCode: language,
      );
      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.canvasSavedAs(result))),
        );
      }
    } catch (error) {
      if (mounted) {
        final l10n = context.l10n;
        final details = switch (error) {
          CanvasPngEncodingFailure() => l10n.canvasPngFailed,
          PlatformException(:final message, :final code) => message ?? code,
          _ => error.toString(),
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.exportBoardError(details))));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Как только пришли данные для текущей сферы — вписываем граф в канвас.
  void _maybeFit(String sphereId) {
    if (_syncedSphereId == sphereId) return;
    _syncedSphereId = sphereId;
    if (_pendingInitialFocusId != null) return;
    if (widget.viewModel.canvasCamera != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _camera.fitView(animate: false);
    });
  }

  // ── Обработка намерений GraphView ─────────────────────────────────────────

  String? _quickChildKind(String parentKind) {
    final model = widget.viewModel;
    return model.nodeEditors
        .childActions(parentKind)
        .where(
          (action) =>
              action.operation == GraphChildOperation.create &&
              model.commands.canCreate(action.childKind, parentKind),
        )
        .firstOrNull
        ?.childKind;
  }

  void _focusCanvasCard(String id, {bool note = false}) => _camera.focusCard(
    id,
    note: note,
    zoom: true,
    zoomScale: _display.focusZoom,
  );

  void _beginChildDraft(String parentId) {
    final model = widget.viewModel;
    if (model.isClosing) return;
    final existing = _childDraft.value;
    if (existing != null) {
      _focusCanvasCard(existing.id);
      return;
    }
    final parent = model.nodeById(parentId);
    final kind = parent == null ? null : _quickChildKind(parent.kind);
    if (kind == null) return;
    final defaultSize = model.nodePresentations.sizeFor(kind);
    final size = Size(
      math.max(210, defaultSize.width),
      math.max(116, defaultSize.height),
    );
    final position = model.childPositionFor(parentId, kind, footprint: size);
    final draft = _PendingCanvasNode(
      parentId: parentId,
      kind: kind,
      position: position,
      size: size,
      actions: model.actionsFor(parentId, childPosition: position),
    );
    _closeCanvasMenus();
    if (_filters.value.active) _applyFilters(const CanvasFilters());
    _childDraft.add(draft);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_childDraft.value, draft)) {
        _focusCanvasCard(draft.id);
      }
    });
  }

  void _cancelChildDraft() {
    if (_childDraft.value?.saving == true) return;
    if (_childDraft.value?.parentId == null) {
      _closeEntityEditor();
      return;
    }
    _childDraft.add(null);
  }

  Future<void> _saveChildDraft(_PendingCanvasNode draft, String title) async {
    if (!identical(_childDraft.value, draft) || draft.saving) return;
    draft.saving = true;
    try {
      final id = await draft.actions!.createChild(
        GraphNodeDraft(kind: draft.kind, title: title),
      );
      if (!mounted) return;
      _childDraft.add(null);
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _camera.focusCard(id);
      });
    } finally {
      draft.saving = false;
    }
  }

  void _onAction(graph.GraphAction action) {
    if (action is graph.MoveAction && action.id == _childDraft.value?.id ||
        action is graph.MoveEndAction && action.id == _childDraft.value?.id) {
      return;
    }
    switch (action) {
      case graph.CreateRootAction():
      case graph.CreateChildAction():
        // Тип и команда создания определяются действиями карточки.
        break;
      case graph.MoveAction(:final id, :final to):
        // Live-курсор драга: только память, не сохраняем.
        widget.viewModel.moveNode(id, to.dx, to.dy);
      case graph.MoveEndAction(:final id, :final to):
        // Точка коммита — пишем позицию с debounce.
        widget.viewModel.commitMove(id, to.dx, to.dy);
      case graph.RemoveAction():
        break;
      case graph.SelectAction():
        break;
      case graph.ToggleCollapseAction():
        break;
      // Notes actions
      case graph.CreateNoteAction():
        _showCreateNoteOptions(context);
        break;
      case graph.NoteTextChangedAction(:final id, :final text):
        widget.viewModel.updateNoteText(id, text);
        break;
      case graph.MoveNoteAction(:final id, :final to):
        widget.viewModel.moveNote(id, to.dx, to.dy);
        break;
      case graph.MoveNoteEndAction(:final id, :final to):
        widget.viewModel.commitNoteMove(id, to.dx, to.dy);
        break;
      case graph.RemoveNoteAction(:final id):
        widget.viewModel.removeNote(id);
        break;
      case graph.SelectNoteAction():
        break;
      // ── Resize actions ────────────────────────────────────────────────────
      case graph.ResizeNoteAction(:final id, :final size, :final position):
        // Live-курсор ресайза: обновляем в памяти, без персиста.
        widget.viewModel.resizeNote(
          id,
          size.width,
          size.height,
          position: position,
        );
      case graph.ResizeNoteEndAction(:final id, :final size, :final position):
        // Точка коммита — сохраняем финальный размер с debounce.
        widget.viewModel.commitNoteResize(
          id,
          size.width,
          size.height,
          position: position,
        );
    }
  }

  // ── Кастомный рендер ноды ─────────────────────────────────────────────────

  Widget _noteBuilder(BuildContext context, graph.NoteState state) {
    final model = widget.viewModel;
    final source = state.note.source;
    if (source?.sourceId == 'canvas') {
      return graph.DefaultNoteCard(
        state: state,
        theme: AppGraphThemes.of(context),
        title: state.note.text,
        preview: Center(
          child: Icon(
            Icons.account_tree_outlined,
            color: Theme.of(context).colorScheme.primary,
            size: 42,
          ),
        ),
        onOpen: () => _openAttachment(state.note),
        onContextMenu: state.selected && state.selectionCount > 1
            ? state.onSelectionContextMenu
            : (position) => _showNoteMenu(state, position),
      );
    }
    if (source?.sourceId == 'unsupported') {
      return graph.DefaultNoteCard(
        state: state,
        theme: AppGraphThemes.of(context),
        title: context.l10n.unsupportedCanvasCard,
        preview: const InvalidCanvasData(),
        onContextMenu: state.selected && state.selectionCount > 1
            ? state.onSelectionContextMenu
            : (position) => _showNoteMenu(state, position),
      );
    }
    if (source?.sourceId == 'attachment' ||
        source?.sourceId == 'attachment-link') {
      final tablePreview =
          source!.sourceId == 'attachment' &&
          canvasAttachmentKind(source.path) == CanvasAttachmentKind.spreadsheet;
      return graph.DefaultNoteCard(
        state: state,
        theme: AppGraphThemes.of(context),
        title: p.basename(source.path),
        interactivePreview: tablePreview && _canvasTool != _CanvasTool.hand,
        preview:
            source.sourceId == 'attachment' &&
                canvasAttachmentKind(source.path) == null
            ? Center(
                child: Icon(
                  Icons.insert_drive_file_outlined,
                  color: Theme.of(context).colorScheme.primary,
                  size: 42,
                ),
              )
            : model.attachments == null
            ? Center(child: Text(context.l10n.attachmentPreviewError))
            : CanvasAttachmentPreview(
                path: source.path,
                read: model.attachments!.readAttachment,
                linked: source.sourceId == 'attachment-link',
                scrollableTable: tablePreview,
                cache: _attachmentCache,
                changes: model.attachments!.watchAttachments(),
              ),
        onOpen: () => _openAttachment(state.note),
        onContextMenu: state.selected && state.selectionCount > 1
            ? state.onSelectionContextMenu
            : (position) => _showNoteMenu(state, position),
      );
    }
    return graph.DefaultNoteCard(
      state: state,
      theme: AppGraphThemes.of(context),
      editOnTap: true,
      preview: CanvasNotePreview(
        text: state.text,
        sourcePath: state.note.source?.path,
      ),
      title: state.note.source == null
          ? null
          : p.basenameWithoutExtension(state.note.source!.path),
      onTitleSubmitted: model.canRenameNote(state.note)
          ? (title) async {
              await model.renameNote(state.note.id, title);
            }
          : null,
      onContextMenu: state.selected && state.selectionCount > 1
          ? state.onSelectionContextMenu
          : (position) => _showNoteMenu(state, position),
    );
  }

  Object _nodeContentRevision(String id) => (
    id == _childDraft.value?.id ? _childDraft.value?.data : null,
    widget.viewModel.nodeById(id),
    widget.viewModel.taskProgressFor(id),
    _display.labels,
    _display.details,
    _display.projectProgress,
    _display.goalProgress,
  );
  graph.GraphSceneCard? _sceneCard(CustomPainter painter) =>
      painter is GraphCardPainter
      ? graph.GraphSceneCard(
          paint: painter.paintInteractive,
          regions: painter.interactiveRegions,
          plus: painter.plusBounds,
          remove: painter.removeBounds,
          checked: painter.node.attributes['taskStatus'] == 'done',
          setCheckProgress: (value) => painter.checkProgress = value,
        )
      : null;

  CustomPainter? _nodePainter(BuildContext context, graph.NodeState state) {
    final view = _buildNode(context, state);
    if (view is! GraphNodeView) return null;
    final presentation = view.registry.lookup(view.node.kind);
    if (presentation == null) return null;
    if (presentation.scenePainter case final builder?) {
      return builder(context, view.node, view.interaction);
    }
    final card = presentation.builder(context, view.node, view.interaction);
    if (card is GraphNodeCard) {
      return paintGraphCard(context, card.node, card.state, card.spec);
    }
    return null;
  }

  Widget _nodeBuilder(BuildContext context, graph.NodeState state) =>
      ListenableBuilder(
        listenable: widget.viewModel.nodeEditors,
        builder: (context, _) => _buildNode(context, state),
      );

  Widget _buildNode(BuildContext context, graph.NodeState state) {
    final draft = _childDraft.value;
    if (draft != null && state.node.id == draft.id) {
      if (draft.parentId == null) {
        final data = draft.data;
        return GraphNodeView(
          registry: widget.viewModel.nodePresentations,
          node: GraphNodeData(
            id: draft.id,
            kind: draft.kind,
            title: data?.title.isNotEmpty == true
                ? data!.title
                : context.l10n.name,
            subtitle: data?.subtitle ?? '',
            color: data?.color ?? canvasKindColor(draft.kind).toHex(),
            attributes: data?.attributes ?? const {},
          ),
          interaction: GraphNodeInteraction(
            size: state.size,
            selected: true,
            accent: canvasKindColor(draft.kind),
            hasChildren: false,
            collapsed: false,
            hiddenCount: 0,
            select: () {},
            toggleCollapse: () {},
            dragStart: (_) {},
            dragUpdate: (_) {},
            dragEnd: (_) {},
            showLabels: true,
            showDetails: true,
          ),
        );
      }
      return CanvasChildDraftCard(
        key: ValueKey(draft.id),
        kind: draft.kind,
        initialTitle: draft.title,
        onTitleChanged: (title) => draft.title = title,
        onSubmit: (title) => _saveChildDraft(draft, title),
        onCancel: _cancelChildDraft,
        onEnsureVisible: () => _focusCanvasCard(draft.id),
      );
    }
    final node = widget.viewModel.nodeById(state.node.id);
    if (node == null) return const SizedBox.shrink();
    final independent = widget.viewModel.isIndependentCanvas;
    final showProgress = switch (node.kind) {
      ProjectsGraphContributor.kind => independent && _display.projectProgress,
      GoalsGraphContributor.kind => !independent || _display.goalProgress,
      _ => true,
    };
    final live = widget.viewModel.canEditCanvasEntity(node.id);
    final actions = widget.viewModel.actionsFor(node.id);
    final disconnections = state.selected
        ? widget.viewModel.disconnectionsFor(node.id)
        : const <GraphDisconnection>[];
    final removeFromBoard = widget.viewModel.canRemoveTaskFromBoard(node.id)
        ? widget.viewModel.removeTaskFromBoard(node.id)
        : null;
    final dialogs = GraphNodeDialogs(
      registry: widget.viewModel.nodeEditors,
      commands: widget.viewModel.commands,
    );
    final canDelete = widget.viewModel.commands.canDelete(node.kind);
    void showRemoveTaskDialog() => _showDeleteDialog(
      count: 1,
      hasNodes: true,
      delete: canDelete ? actions.deleteNode : null,
      removeFromGraph: removeFromBoard,
    );
    return GraphNodeView(
      registry: widget.viewModel.nodePresentations,
      node: node.toData(),
      interaction: GraphNodeInteraction(
        viewportScale: _camera.scale,
        size: state.size,
        selected: state.selected,
        hasChildren: state.hasChildren,
        collapsed: state.collapsed,
        hiddenCount: state.hiddenCount,
        accent: state.accent,
        showLabels: !independent || _display.labels,
        showDetails: !independent || _display.details,
        descendantProgress: showProgress
            ? widget.viewModel.taskProgressFor(node.id)
            : null,
        select: state.select,
        toggleCollapse: state.toggleCollapse,
        dragStart: state.dragStart,
        dragUpdate: state.dragUpdate,
        dragEnd: state.dragEnd,
        startConnection: state.startConnection,
        disconnect: disconnections.isEmpty
            ? null
            : () => _chooseDisconnection(disconnections),
        edit: live && dialogs.canEdit(node.kind)
            ? independent
                  ? () => _openEntityEditor(node.id)
                  : () => dialogs.edit(context, actions)
            : null,
        addChild: independent
            ? live && _quickChildKind(node.kind) != null
                  ? () => _beginChildDraft(node.id)
                  : null
            : dialogs.canAddChild(node.kind)
            ? () => dialogs.addChild(context, actions)
            : null,
        remove: independent
            ? () => _changeBoardPlacement(
                () =>
                    widget.viewModel.removeCanvasSelection([node.id], const []),
              )
            : removeFromBoard != null
            ? showRemoveTaskDialog
            : canDelete
            ? () => dialogs.remove(context, actions)
            : null,
        createChild: independent ? null : actions.createChild,
        updateNode: live && widget.viewModel.commands.canUpdate(node.kind)
            ? actions.updateNode
            : null,
        deleteNode:
            (independent || widget.viewModel.commands.canDelete(node.kind))
            ? actions.deleteNode
            : null,
      ),
    );
  }

  bool _canStartConnection(String id) {
    final model = widget.viewModel;
    if (model.isIndependentCanvas) return model.nodeById(id) != null;
    final kind = model.nodeById(id)?.kind;
    return switch (kind) {
      ProjectsGraphContributor.kind => model.commands.canAttach(
        TasksGraphContributor.taskKind,
        kind!,
      ),
      TasksGraphContributor.taskKind || TasksGraphContributor.subTaskKind =>
        model.commands.canAttach(TasksGraphContributor.subTaskKind, kind!),
      _ => false,
    };
  }

  bool _canConnect(String source, String target) {
    if (widget.viewModel.isIndependentCanvas) {
      return widget.viewModel.canvasLinkTypes(source, target).isNotEmpty;
    }
    final task = widget.viewModel.nodeById(target);
    if (task == null || source == target || !_canStartConnection(source)) {
      return false;
    }
    if (widget.viewModel.nodeById(source)?.kind ==
        ProjectsGraphContributor.kind) {
      return task.kind == TasksGraphContributor.taskKind &&
          task.parentId == null;
    }
    if (task.kind != TasksGraphContributor.taskKind &&
        task.kind != TasksGraphContributor.subTaskKind) {
      return false;
    }
    return _taskLinkTypes(source, target).isNotEmpty;
  }

  Set<GraphLinkType> _taskLinkTypes(String source, String target) {
    final model = widget.viewModel;
    final task = model.nodeById(target);
    if (task == null ||
        task.parentId == source ||
        graphPredecessorIds(task.attributes).contains(source)) {
      return {};
    }

    bool wouldCycleInHierarchy() {
      final visited = {target};
      String? id = source;
      while (id != null) {
        if (!visited.add(id)) return true;
        final node = model.nodeById(id);
        id = node?.parentId;
      }
      return false;
    }

    return {
      if (!wouldCycleInHierarchy()) GraphLinkType.hierarchy,
      if (!wouldCreateSequenceCycle(
        source,
        target,
        model.sequencePredecessorsFor,
      ))
        GraphLinkType.sequence,
    };
  }

  Future<void> _connectNodes(String source, String target) async {
    final model = widget.viewModel;
    try {
      if (!_canConnect(source, target)) return;
      if (model.isIndependentCanvas) {
        final options = model.canvasLinkTypes(source, target);
        final choice = options.length == 1
            ? options.single
            : await showCanvasContextMenu<GraphLinkType>(
                context,
                _camera.screenBoundsOfNode(target) ?? Rect.zero,
                title: context.l10n.canvasConnectionType,
                actions: [
                  if (options.contains(GraphLinkType.hierarchy))
                    CanvasContextOption(
                      GraphLinkType.hierarchy,
                      context.l10n.canvasHierarchyLink,
                      Icons.account_tree_outlined,
                    ),
                  if (options.contains(GraphLinkType.sequence))
                    CanvasContextOption(
                      GraphLinkType.sequence,
                      context.l10n.canvasSequenceLink,
                      Icons.linear_scale_rounded,
                    ),
                ],
              );
        if (choice == null ||
            !mounted ||
            widget.viewModel != model ||
            model.isClosing) {
          return;
        }
        await model.connectCanvasCards(source, target, linkType: choice);
        return;
      }
      if (model.nodeById(source)?.kind == ProjectsGraphContributor.kind) {
        await model.connectNodes(source, target);
        return;
      }
      final active = model.connectionGuard(TasksGraphContributor.subTaskKind);
      final task = model.nodeById(target)!;
      final options = _taskLinkTypes(source, target);
      final sourceTitle = model.nodeById(source)!.title;
      final choice = await showDialog<GraphLinkType>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.l10n.linkTasksQuestion(task.title, sourceTitle)),
          children: [
            if (options.contains(GraphLinkType.hierarchy))
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(context, GraphLinkType.hierarchy),
                child: Text(
                  task.kind == TasksGraphContributor.subTaskKind
                      ? context.l10n.moveSubtask
                      : context.l10n.makeSubtask,
                ),
              ),
            if (options.contains(GraphLinkType.sequence))
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, GraphLinkType.sequence),
                child: Text(context.l10n.makeNextTask),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      bool available() {
        if (!mounted || !active() || !_canConnect(source, target)) return false;
        if (choice == GraphLinkType.hierarchy &&
            model.nodeById(target)?.parentId != task.parentId) {
          return false;
        }
        return _taskLinkTypes(source, target).contains(choice);
      }

      if (!available()) return;
      await model.connectNodes(
        source,
        target,
        attachmentKind: TasksGraphContributor.subTaskKind,
        linkType: choice,
        isAvailable: available,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.linkError(error.toString()))),
      );
    }
  }

  Future<void> _showCreateNoteOptions(BuildContext context) async {
    if (widget.viewModel.isIndependentCanvas) {
      _toggleInsertionPanel(_InsertionPanel.note);
      return;
    }
    final choice = await showGraphNoteCreationDialog(
      context,
      canCreateMarkdown: widget.viewModel.canCreateMarkdown,
    );

    if (choice == null) return;
    if (!context.mounted) return;
    await _createNoteFromChoice(choice);
  }

  Future<void> _createNoteFromChoice(GraphNoteCreation choice) async {
    if (!mounted || widget.viewModel.isClosing) return;
    if (choice == GraphNoteCreation.sticker) {
      widget.viewModel.createNote(
        position: widget.viewModel.isIndependentCanvas
            ? _camera.viewportCenter
            : null,
      );
    } else if (choice == GraphNoteCreation.obsidian) {
      _showVaultNotePicker(context, markdown: false);
    } else if (choice == GraphNoteCreation.markdownLibrary) {
      _showVaultNotePicker(context, markdown: true);
    } else if (choice == GraphNoteCreation.markdownFile) {
      final model = widget.viewModel;
      final path = await showMarkdownNoteDialog(
        context,
        noteSuggestions: model.notesRepository is NotesLibrarySourcesApi
            ? () => (model.notesRepository as NotesLibrarySourcesApi)
                  .graphMarkdownState
                  .notes
            : null,
        fileSuggestions: model.notesRepository is CanvasAttachmentsApi
            ? () => (model.notesRepository as CanvasAttachmentsApi)
                  .listAttachments()
            : null,
        links: model.notesRepository is LinksLibraryApi
            ? model.notesRepository as LinksLibraryApi
            : null,
        pathChanges: model.notesRepository is MarkdownNoteRenameApi
            ? (model.notesRepository as MarkdownNoteRenameApi)
                  .watchNoteRenames()
            : null,
        titleExists: model.markdownNoteTitleExists,
        onSave: (value) =>
            model.createMarkdownNote(title: value.title, text: value.text),
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.graphNoteCreated(
                AndroidGraphFiles.displayPath(path),
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _convertNote(graph.NoteState state) async {
    state.endEdit();
    final title = state.text
        .split('\n')
        .first
        .trim()
        .replaceFirst(RegExp(r'^#+\s*'), '');
    final model = widget.viewModel;
    final path = await showMarkdownNoteDialog(
      context,
      initialTitle: title,
      converting: true,
      titleExists: model.markdownNoteTitleExists,
      onSave: (value) =>
          model.convertNoteToMarkdown(state.note.id, title: value.title),
    );
    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.graphNoteSaved(AndroidGraphFiles.displayPath(path)),
          ),
        ),
      );
    }
  }

  Future<void> _showCreationMenu(Offset position, Offset canvasPoint) async {
    final model = widget.viewModel;
    if (model.currentGraphId == null || model.isClosing) return;
    final independent = model.isIndependentCanvas;
    final dialogs = GraphNodeDialogs(
      registry: model.nodeEditors,
      commands: model.commands,
    );
    final editors = dialogs.standaloneEditors;
    final canPlace = !independent && model.tasksRemovedFromBoard.isNotEmpty;
    if (editors.isEmpty && !canPlace && !independent) return;
    final create = independent ? null : model.standaloneCreationAt(canvasPoint);
    final place = canPlace ? model.placeRemovedTaskAt(canvasPoint) : null;
    final action = await showCanvasContextMenu<Object>(
      context,
      position & Size.zero,
      title: independent ? context.l10n.addToCanvas : context.l10n.addToBoard,
      actions: [
        for (final editor in editors)
          CanvasContextOption(
            editor,
            editor.standaloneForm!.labelFor(context),
            canvasKindIcon(editor.kind),
            accented: true,
          ),
        if (independent)
          CanvasContextOption(
            _BackgroundMenuAction.placeEntity,
            context.l10n.addExistingObject,
            Icons.dashboard_customize_outlined,
          ),
        if (independent)
          CanvasContextOption(
            _BackgroundMenuAction.createFrame,
            context.l10n.createFrame,
            Icons.crop_square_rounded,
          ),
        if (canPlace)
          CanvasContextOption(
            _BackgroundMenuAction.placeTask,
            context.l10n.addExistingTask,
            Icons.add_task_outlined,
          ),
      ],
    );
    if (!mounted || widget.viewModel != model || model.isClosing) return;
    if (action == _BackgroundMenuAction.placeTask && place != null) {
      await _showTaskPlacement(place);
    } else if (action == _BackgroundMenuAction.placeEntity) {
      await _pickCanvasEntity(canvasPoint);
    } else if (action == _BackgroundMenuAction.createFrame) {
      await _changeBoardPlacement(() => model.createCanvasFrame(canvasPoint));
    } else if (action is GraphNodeEditor) {
      if (create == null) {
        await _showStandaloneCanvasForm(dialogs, action, canvasPoint);
      } else {
        await dialogs.createStandalone(context, action, create);
      }
    }
  }

  Future<void> _showSelectionMenu(
    graph.GraphSelection selection,
    Offset position,
  ) async {
    final draftId = _childDraft.value?.id;
    if (selection.nodeIds.contains(draftId)) {
      selection = graph.GraphSelection(
        nodeIds: selection.nodeIds.where((id) => id != draftId),
        noteIds: selection.noteIds,
      );
      if (selection.length == 0) return;
    }
    final model = widget.viewModel;
    final independent = model.isIndependentCanvas;
    if (independent && selection.length == 1 && selection.nodeIds.isNotEmpty) {
      await _showCanvasNodeMenu(selection.nodeIds.single, position);
      return;
    }
    final delete = independent
        ? (_) =>
              model.removeCanvasSelection(selection.nodeIds, selection.noteIds)
        : model.deletionForSelection(
            nodeIds: selection.nodeIds,
            noteIds: selection.noteIds,
          );
    final removeFromBoard =
        !independent &&
            selection.length == 1 &&
            selection.nodeIds.isNotEmpty &&
            model.canRemoveTaskFromBoard(selection.nodeIds.single)
        ? model.removeTaskFromBoard(selection.nodeIds.single)
        : null;
    final canDelete =
        independent ||
        selection.nodeIds.every((id) {
          final node = model.nodeById(id);
          return node != null && model.commands.canDelete(node.kind);
        });
    final disconnections = selection.length == 1 && selection.nodeIds.isNotEmpty
        ? model.disconnectionsFor(selection.nodeIds.single)
        : const <GraphDisconnection>[];
    if (!canDelete && disconnections.isEmpty && removeFromBoard == null) return;
    final action = await showCanvasContextMenu<_SelectionMenuAction>(
      context,
      position & Size.zero,
      title: selection.length == 1
          ? context.l10n.cardActions
          : context.l10n.canvasSelected(
              context.l10n.canvasCardCount(selection.length),
            ),
      actions: [
        if (independent && selection.length > 1)
          CanvasContextOption(
            _SelectionMenuAction.filterGroup,
            context.l10n.createCanvasFilterGroup,
            Icons.filter_alt_outlined,
            accented: true,
          ),
        ..._filterGroupMembershipActions(
          selection,
          add: _SelectionMenuAction.addToFilterGroup,
        ),
        if (independent && selection.length > 1)
          CanvasContextOption(
            _SelectionMenuAction.group,
            context.l10n.groupIntoFrame,
            Icons.crop_square_rounded,
            accented: true,
          ),
        if (disconnections.isNotEmpty)
          CanvasContextOption(
            _SelectionMenuAction.disconnect,
            context.l10n.detach,
            Icons.link_off_outlined,
          ),
        if (canDelete || removeFromBoard != null)
          CanvasContextOption(
            _SelectionMenuAction.delete,
            independent
                ? context.l10n.removeFromCanvas
                : removeFromBoard != null
                ? context.l10n.delete
                : selection.length == 1
                ? context.l10n.deleteObject
                : context.l10n.deleteSelected(selection.length),
            Icons.delete_outline,
            destructive: true,
          ),
      ],
    );
    if (!mounted || widget.viewModel != model) return;
    if (action == _SelectionMenuAction.filterGroup) {
      await _editFilterGroup(selection: selection);
      return;
    }
    if (action == _SelectionMenuAction.addToFilterGroup) {
      await _addToFilterGroup(selection, position & Size.zero);
      return;
    }
    if (action == _SelectionMenuAction.group) {
      await _changeBoardPlacement(() async {
        await model.groupCanvasSelection(
          selection,
          nodeScale: _nodeScale.value,
        );
        if (mounted && _canvasTool == _CanvasTool.frame) {
          _toggleCanvasTool(_CanvasTool.frame);
        }
      });
      return;
    }
    if (action == _SelectionMenuAction.disconnect) {
      await _chooseDisconnection(disconnections);
      return;
    }
    if (action != _SelectionMenuAction.delete) return;
    if (independent) {
      await _changeBoardPlacement(() => delete(false));
      return;
    }
    await _showDeleteDialog(
      count: selection.length,
      hasNodes: selection.nodeIds.isNotEmpty,
      delete: canDelete ? delete : null,
      removeFromGraph: removeFromBoard,
    );
  }

  Future<void> _editFilterGroup({
    graph.GraphSelection? selection,
    CanvasFilterGroup? group,
  }) async {
    final model = widget.viewModel;
    _filterMenu.close();
    await showCanvasFilterGroupDialog(
      context,
      initialName: group?.name,
      onSave: (name) async {
        if (!mounted || widget.viewModel != model || model.isClosing) {
          throw StateError('Канвас закрыт.');
        }
        if (group == null) {
          await model.createCanvasFilterGroup(selection!, name);
        } else {
          await model.updateCanvasFilterGroup(group.id, name: name);
        }
      },
    );
  }

  List<CanvasContextOption<T>> _filterGroupMembershipActions<T>(
    graph.GraphSelection selection, {
    required T add,
  }) => [
    if (widget.viewModel
        .canvasFilterGroupChoices(selection, adding: true)
        .isNotEmpty)
      CanvasContextOption(
        add,
        context.l10n.addToCanvasFilterGroup,
        Icons.playlist_add_rounded,
      ),
  ];

  Widget? _filterGroupMembership(graph.GraphSelection selection) {
    final model = widget.viewModel;
    if (!model.isIndependentCanvas) return null;
    return CanvasFilterGroupMembership(
      groups: model.canvasFilterGroups,
      selection: selection,
      onRemoveFromGroup: (groupId) {
        if (!mounted || widget.viewModel != model || model.isClosing) return;
        Navigator.of(context).pop();
        unawaited(
          _changeBoardPlacement(
            () => model.updateCanvasFilterGroupMembers(
              groupId,
              selection,
              adding: false,
            ),
          ),
        );
      },
    );
  }

  Future<void> _addToFilterGroup(
    graph.GraphSelection selection,
    Rect anchor,
  ) async {
    final model = widget.viewModel;
    if (model.isClosing) return;
    final groups = model.canvasFilterGroupChoices(selection, adding: true);
    final id = await showCanvasContextMenu<String>(
      context,
      anchor,
      title: context.l10n.addToCanvasFilterGroup,
      actions: [
        for (final group in groups)
          CanvasContextOption(group.id, group.name, Icons.playlist_add_rounded),
      ],
    );
    if (id == null ||
        !mounted ||
        widget.viewModel != model ||
        model.isClosing) {
      return;
    }
    await _changeBoardPlacement(
      () => model.updateCanvasFilterGroupMembers(id, selection, adding: true),
    );
  }

  Future<void> _showFrameMenu(graph.GraphFrame frame, Offset position) async {
    final model = widget.viewModel;
    final title = frame.label.isEmpty ? context.l10n.graphGroup : frame.label;
    final action = await showCanvasContextMenu<_FrameMenuAction>(
      context,
      position & Size.zero,
      title: title,
      actions: [
        CanvasContextOption(
          _FrameMenuAction.rename,
          context.l10n.renameFrame,
          Icons.edit_outlined,
        ),
        CanvasContextOption(
          _FrameMenuAction.remove,
          context.l10n.deleteFrame,
          Icons.delete_outline,
          destructive: true,
        ),
      ],
    );
    if (!mounted || widget.viewModel != model || model.isClosing) return;
    if (action == _FrameMenuAction.remove) {
      await _changeBoardPlacement(() => model.removeCanvasFrame(frame.id));
    } else if (action == _FrameMenuAction.rename) {
      _camera.editFrameLabel(frame.id);
    }
  }

  Future<void> _openEntityEditor(String id) async {
    final model = widget.viewModel;
    if (_closing ||
        model.isClosing ||
        _entityEditor?.id == id ||
        !model.canEditCanvasEntity(id)) {
      return;
    }
    final dialogs = GraphNodeDialogs(
      registry: model.nodeEditors,
      commands: model.commands,
    );
    await dialogs.edit(
      context,
      model.actionsFor(id),
      present: (_, form) async {
        if (_childDraft.value?.saving == true) return;
        if (_childDraft.value?.parentId == null) _childDraft.add(null);
        setState(() => _entityEditor = (id: id, form: form));
        final kind = model.nodeById(id)?.kind;
        if (!_display.centerEditedTask ||
            (kind != TasksGraphContributor.taskKind &&
                kind != TasksGraphContributor.subTaskKind)) {
          return;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              widget.viewModel == model &&
              _display.centerEditedTask &&
              identical(_entityEditor?.form, form)) {
            _centerTaskBesideEditor(id);
          }
        });
      },
    );
  }

  void _centerTaskBesideEditor(String id) {
    Rect? screenBounds(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return null;
      return Rect.fromPoints(
        box.localToGlobal(Offset.zero),
        box.localToGlobal(box.size.bottomRight(Offset.zero)),
      );
    }

    final viewport = _camera.screenViewport;
    final panel = screenBounds(_editorBoundsKey);
    final card = _camera.screenBoundsOfNode(id);
    if (viewport == null || panel == null || panel.isEmpty || card == null) {
      return;
    }
    final freeArea = Rect.fromLTRB(
      viewport.left,
      viewport.top,
      math.min(panel.left, viewport.right),
      viewport.bottom,
    );
    if (freeArea.isEmpty) return;
    var target = freeArea.deflate(
      math.min(AppSpacing.sm, freeArea.shortestSide / 4),
    );

    // On narrow screens the tool rail can cover the middle of the free strip.
    final tools = screenBounds(_toolsBoundsKey);
    final centeredCard = Rect.fromCenter(
      center: target.center,
      width: math.min(card.width, target.width),
      height: math.min(card.height, target.height),
    );
    if (tools != null && tools.overlaps(centeredCard)) {
      final above = Rect.fromLTRB(
        target.left,
        target.top,
        target.right,
        tools.top - AppSpacing.sm,
      );
      final below = Rect.fromLTRB(
        target.left,
        tools.bottom + AppSpacing.sm,
        target.right,
        target.bottom,
      );
      final clear = above.height > below.height ? above : below;
      if (!clear.isEmpty) target = clear;
    }
    _camera.centerNodeIn(id, target);
  }

  Future<void> _showCanvasNodeMenu(String id, Offset pointer) async {
    final model = widget.viewModel;
    final node = model.nodeById(id);
    if (node == null || model.isClosing) return;
    final dialogs = GraphNodeDialogs(
      registry: model.nodeEditors,
      commands: model.commands,
    );
    final selection = await showCanvasNodeActions(
      context,
      _camera.screenBoundsOfNode(id) ??
          Rect.fromCenter(center: pointer, width: 1, height: 1),
      canEdit: model.canEditCanvasEntity(id) && dialogs.canEdit(node.kind),
      canBuildBranch: model.canEditCanvasEntity(id),
      canLink: model.graph.any(
        (candidate) => model.canvasLinkTypes(id, candidate.id).isNotEmpty,
      ),
    );
    if (selection == null ||
        !mounted ||
        widget.viewModel != model ||
        model.isClosing ||
        model.nodeById(id) == null) {
      return;
    }
    switch (selection.action) {
      case CanvasNodeAction.edit:
        await _openEntityEditor(id);
      case CanvasNodeAction.link:
        final target = await showDialog<GraphNodeData>(
          context: context,
          builder: (_) => CanvasEntityPicker(
            title: context.l10n.linkCard,
            entities: [
              for (final card in model.graph)
                if (model.canvasLinkTypes(id, card.id).isNotEmpty)
                  if (model.nodeById(card.id) case final other?) other.toData(),
            ],
          ),
        );
        if (target != null && mounted && !model.isClosing) {
          await _connectNodes(id, target.id);
        }
      case CanvasNodeAction.copy:
        final view = model.graph.where((card) => card.id == id).firstOrNull;
        if (view == null) return;
        await _changeBoardPlacement(
          () => model.createNoteWithText(
            title: node.title,
            text: node.subtitle == 'Нет описания' ? '' : node.subtitle,
            position: view.position + Offset(view.size.width + 26, 24),
          ),
        );
      case CanvasNodeAction.buildBranch:
        final linkTypes = await showCanvasContextMenu<Set<GraphLinkType>>(
          context,
          selection.button,
          title: context.l10n.buildCanvasBranch,
          actions: [
            CanvasContextOption(
              const {GraphLinkType.hierarchy, GraphLinkType.sequence},
              context.l10n.canvasExtendBoth,
              Icons.hub_outlined,
              accented: true,
            ),
            CanvasContextOption(
              const {GraphLinkType.hierarchy},
              context.l10n.canvasExtendHierarchyOnly,
              Icons.account_tree_outlined,
            ),
            CanvasContextOption(
              const {GraphLinkType.sequence},
              context.l10n.canvasExtendSequenceOnly,
              Icons.linear_scale_rounded,
            ),
          ],
        );
        if (linkTypes == null ||
            !mounted ||
            widget.viewModel != model ||
            model.isClosing) {
          return;
        }
        await _changeBoardPlacement(() async {
          final changed = await model.extendCanvasBranch(
            id,
            nodeScale: _nodeScale.value,
            linkTypes: linkTypes,
          );
          if (!mounted || widget.viewModel != model) return;
          if (!changed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.canvasBranchUpToDate)),
            );
          } else if (_camera.isCollapsed(id)) {
            _camera.toggleBranch(id);
          }
        });
      case CanvasNodeAction.delete:
        await _changeBoardPlacement(
          () => model.removeCanvasSelection([id], const []),
        );
      case CanvasNodeAction.more:
        await _showMoreCanvasActions(id, selection.button);
    }
  }

  Future<void> _showMoreCanvasActions(String id, Rect button) async {
    final model = widget.viewModel;
    final node = model.nodeById(id);
    if (node == null) return;
    final links = model.disconnectionsFor(id);
    final hasChildren = model.graph.any((card) => card.parentId == id);
    final collapsed = _camera.isCollapsed(id);
    final selected = graph.GraphSelection(nodeIds: [id]);
    final action = await showCanvasContextMenu<_CanvasMoreAction>(
      context,
      button,
      title: node.title,
      details: _filterGroupMembership(selected),
      actions: [
        ..._filterGroupMembershipActions(
          selected,
          add: _CanvasMoreAction.addToFilterGroup,
        ),
        CanvasContextOption(
          _CanvasMoreAction.focus,
          context.l10n.centerCard,
          Icons.center_focus_strong_outlined,
          accented: true,
        ),
        if (hasChildren)
          CanvasContextOption(
            _CanvasMoreAction.branch,
            collapsed ? context.l10n.expandBranch : context.l10n.collapseBranch,
            collapsed ? Icons.expand_more : Icons.expand_less,
          ),
        if (links.isNotEmpty)
          CanvasContextOption(
            _CanvasMoreAction.disconnect,
            context.l10n.detach,
            Icons.link_off_outlined,
          ),
        CanvasContextOption(
          _CanvasMoreAction.copyTitle,
          context.l10n.copyName,
          Icons.content_copy_outlined,
        ),
      ],
    );
    if (!mounted || widget.viewModel != model || model.isClosing) return;
    switch (action) {
      case _CanvasMoreAction.addToFilterGroup:
        await _addToFilterGroup(selected, button);
      case _CanvasMoreAction.focus:
        _camera.focusCard(id);
      case _CanvasMoreAction.branch:
        _camera.toggleBranch(id);
      case _CanvasMoreAction.disconnect:
        await _chooseDisconnection(links);
      case _CanvasMoreAction.copyTitle:
        await Clipboard.setData(ClipboardData(text: node.title));
      case null:
        break;
    }
  }

  Future<void> _showDeleteDialog({
    required int count,
    required bool hasNodes,
    required Future<void> Function(bool)? delete,
    required Future<void> Function()? removeFromGraph,
  }) => showDialog<void>(
    context: context,
    builder: (_) => _SelectionDeleteDialog(
      count: count,
      hasNodes: hasNodes,
      onDelete: delete,
      onRemoveFromGraph: removeFromGraph,
    ),
  );

  Future<void> _showTaskPlacement(Future<void> Function(String) place) async {
    final model = widget.viewModel;
    final tasks = model.tasksRemovedFromBoard;
    if (tasks.isEmpty) return;
    final id = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.addTaskToBoard),
        children: [
          for (final node in tasks)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, node.id),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(node.title),
                trailing: const Icon(Icons.add),
              ),
            ),
        ],
      ),
    );
    if (id == null || !mounted || widget.viewModel != model) return;
    await _changeBoardPlacement(() => place(id));
  }

  Future<void> _pickCanvasEntity([Offset? point]) async {
    final model = widget.viewModel;
    if (model.isClosing) return;
    final entity = await showDialog<GraphNodeData>(
      context: context,
      builder: (_) =>
          CanvasEntityPicker(entities: model.availableCanvasEntities),
    );
    if (!mounted || entity == null || model.isClosing) return;
    final y = model.graph.fold<double>(
      LifeGraphViewModel.worldCenter,
      (bottom, node) =>
          math.max(bottom, node.position.dy + node.size.height + 28),
    );
    await _changeBoardPlacement(() async {
      await model.addCanvasEntity(
        entity.id,
        point ?? Offset(LifeGraphViewModel.worldCenter, y),
      );
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _camera.revealNode(entity.id);
      });
    });
  }

  Future<void> _changeBoardPlacement(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.editPlacementError(error.toString())),
        ),
      );
    }
  }

  Future<void> _chooseDisconnection(List<GraphDisconnection> options) async {
    final model = widget.viewModel;
    final selected = await showDialog<GraphDisconnection>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.chooseLinkToRemove),
        children: [
          for (final option in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, option),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${option.link.source.title} → ${option.link.target.title}',
                ),
                subtitle: Text(
                  option.link.linkType == GraphLinkType.hierarchy
                      ? context.l10n.hierarchy
                      : context.l10n.sequence,
                ),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
        ],
      ),
    );
    if (selected == null || !mounted || widget.viewModel != model) return;
    try {
      await selected.apply();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.removeLinkError(error.toString()))),
      );
    }
  }

  Future<void> _showNoteMenu(graph.NoteState state, Offset position) async {
    state.select();
    final model = widget.viewModel;
    final selected = graph.GraphSelection(noteIds: [state.note.id]);
    if (state.note.source?.sourceId == 'attachment' ||
        state.note.source?.sourceId == 'canvas' ||
        state.note.source?.sourceId == 'attachment-link' ||
        state.note.source?.sourceId == 'unsupported') {
      final action = await showCanvasContextMenu<_CanvasFileMenuAction>(
        context,
        position & Size.zero,
        title: p.basename(state.note.source!.path),
        actions: [
          if (state.note.source?.sourceId == 'attachment' ||
              state.note.source?.sourceId == 'canvas' ||
              state.note.source?.sourceId == 'attachment-link')
            CanvasContextOption(
              _CanvasFileMenuAction.open,
              context.l10n.openCanvasFile,
              Icons.open_in_full,
            ),
          ..._filterGroupMembershipActions(
            selected,
            add: _CanvasFileMenuAction.addToFilterGroup,
          ),
          CanvasContextOption(
            _CanvasFileMenuAction.delete,
            context.l10n.removeFromCanvas,
            Icons.delete_outline,
            destructive: true,
          ),
        ],
      );
      if (!mounted || widget.viewModel != model || model.isClosing) return;
      if (action == _CanvasFileMenuAction.open)
        await _openAttachment(state.note);
      if (action == _CanvasFileMenuAction.delete) state.remove();
      if (action == _CanvasFileMenuAction.addToFilterGroup) {
        await _addToFilterGroup(selected, position & Size.zero);
      }
      return;
    }
    final action = await showGraphNoteContextMenu(
      context,
      position,
      canEdit: !state.note.isReadOnly,
      canConvert:
          state.note.source == null && widget.viewModel.canCreateMarkdown,
      canDelete: state.canDelete,
      canSaveCopy: widget.viewModel.canSaveMarkdownCopy,
      canAddToFilterGroup: model
          .canvasFilterGroupChoices(selected, adding: true)
          .isNotEmpty,
      canReload:
          widget.viewModel.hasCanvasBoard &&
          widget.viewModel.saveStatus.value == GraphSaveStatus.failed,
    );
    if (!mounted ||
        widget.viewModel != model ||
        model.isClosing ||
        model.currentGraphId == null) {
      return;
    }
    switch (action) {
      case GraphNoteMenuAction.addToFilterGroup:
        await _addToFilterGroup(selected, position & Size.zero);
      case GraphNoteMenuAction.edit:
        state.beginEdit();
      case GraphNoteMenuAction.markdown:
        await _convertNote(state);
      case GraphNoteMenuAction.remove:
        state.remove();
      case GraphNoteMenuAction.saveCopy:
        await _saveNoteCopy(state);
      case GraphNoteMenuAction.reload:
        await _reloadCanvas();
      case null:
        break;
    }
  }

  Future<void> _saveNoteCopy(graph.NoteState state) async {
    state.endEdit();
    try {
      final directory = await widget.pickDirectory();
      if (directory == null || !mounted) return;
      final model = widget.viewModel;
      final path = await showMarkdownNoteDialog(
        context,
        initialTitle: state.text
            .split('\n')
            .first
            .trim()
            .replaceFirst(RegExp(r'^#+\s*'), ''),
        converting: true,
        savingCopy: true,
        onSave: (value) => model.saveNoteMarkdownCopy(
          state.note.id,
          directory: directory,
          title: value.title,
        ),
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.graphNoteCopySaved(
                AndroidGraphFiles.displayPath(path),
              ),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _showVaultNotePicker(
    BuildContext context, {
    required bool markdown,
  }) async {
    final source = widget.viewModel.obsidianRepository;
    if (!markdown && source is ObsidianLibraryApi) {
      try {
        await (source as ObsidianLibraryApi).loadObsidianLibrary();
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.obsidianReadError(error.toString())),
            ),
          );
        }
        return;
      }
      if (!context.mounted) return;
    }
    final treeNodes = buildVaultHierarchy(
      markdown
          ? widget.viewModel.markdownLibraryNotes
          : widget.viewModel.obsidianLibraryNotes,
    );
    if (treeNodes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            markdown
                ? context.l10n.noNotesInFolder
                : context.l10n.noObsidianNotes,
          ),
        ),
      );
      return;
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainer,
        title: Text(markdown ? context.l10n.markdownLibrary : 'Obsidian Vault'),
        content: SizedBox(
          width: 500,
          height: 400,
          child: HierarchyColumn(
            height: 400,
            nodes: treeNodes,
            emptyText: context.l10n.noNotesFound,
            onNodeTap: (node) async {
              if (node.type != NodeType.note || node.data is! VaultNote) return;
              final note = node.data as VaultNote;
              Navigator.pop(ctx);
              try {
                await widget.viewModel.createNoteWithText(
                  title: note.title,
                  text: note.content,
                  obsidianPath: note.absolutePath,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(context.l10n.graphNoteAdded(note.title)),
                    ),
                  );
                }
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.l10n.graphNoteAddError(error.toString()),
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.cancel),
          ),
        ],
      ),
    );
  }
}

// ── Вспомогательные виджеты ─────────────────────────────────────────────────

class _SphereDropdown extends StatelessWidget {
  final LifeGraphViewModel viewModel;

  const _SphereDropdown({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Sphere>>(
      stream: viewModel.spheresStream,
      builder: (context, snapshot) {
        final spheres = snapshot.data ?? [];
        if (spheres.isEmpty) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          decoration: BoxDecoration(
            //color: AppColors.surfaceContainer.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(10),
            //border: Border.all(color: AppColors.borderGlass),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: DropdownButton<String>(
            value: viewModel.currentSphereId,
            dropdownColor: context.colors.surfaceContainerHigh,
            borderRadius: AppMenuStyles.radius,
            style: context.typography.codeLabel,
            underline: const SizedBox(),
            icon: Icon(Icons.arrow_drop_down, color: context.colors.neutralInk),
            items: spheres
                .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                .toList(),
            onChanged: (id) {
              if (id != null) viewModel.switchSphere(id);
            },
          ),
        );
      },
    );
  }
}

class _StatsChip extends StatelessWidget {
  final int count;

  const _StatsChip({required this.count});

  @override
  Widget build(BuildContext context) {
    final nodes = count;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainer.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.colors.borderGlass),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        context.l10n.graphCountHint(context.l10n.sphereNodeCount(nodes)),
        style: TextStyle(
          fontSize: 10.5,
          color: context.colors.onSurfaceVariant,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_tree_rounded,
            size: 64,
            color: context.colors.mutedInk(0x62),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.emptySphere,
            style: TextStyle(
              color: context.colors.mutedInk(0xB3),
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// Сплэш восстановления: пульсирующий мини-граф, пока грузятся сохранённые данные.
class _GraphSplash extends StatefulWidget {
  const _GraphSplash();

  @override
  State<_GraphSplash> createState() => _GraphSplashState();
}

class _GraphSplashState extends State<_GraphSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 90,
            height: 90,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) => CustomPaint(
                painter: _SplashGraph(context.colors, _ctrl.value),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            context.l10n.restoringGraph,
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.5,
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashGraph extends CustomPainter {
  final AppPalette colors;

  final double t;

  const _SplashGraph(this.colors, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 26.0;
    final pts = [
      for (var i = 0; i < 3; i++)
        Offset(
          c.dx + r * math.cos(-math.pi / 2 + i * 2 * math.pi / 3),
          c.dy + r * math.sin(-math.pi / 2 + i * 2 * math.pi / 3),
        ),
    ];

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = colors.borderGlass;
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(pts[i], pts[(i + 1) % 3], line);
    }
    for (var i = 0; i < 3; i++) {
      final pulse = 0.5 + 0.5 * math.sin((t + i / 3) * 2 * math.pi);
      canvas.drawCircle(
        pts[i],
        9 + 3 * pulse,
        Paint()..color = colors.primary.withValues(alpha: 0.14),
      );
      canvas.drawCircle(
        pts[i],
        4.5 + 1.8 * pulse,
        Paint()..color = colors.primary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplashGraph old) => true;
}

/// Бейдж автосохранения позиций: черновик / сохраняем… / сохранено.
class _SaveBadge extends StatelessWidget {
  final LifeGraphViewModel viewModel;
  final bool compact;

  const _SaveBadge({required this.viewModel, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GraphSaveStatus>(
      valueListenable: viewModel.saveStatus,
      builder: (context, status, _) {
        final color = switch (status) {
          GraphSaveStatus.failed => Colors.redAccent,
          GraphSaveStatus.draft => context.colors.onSurfaceVariant,
          GraphSaveStatus.saving => context.colors.primary,
          GraphSaveStatus.saved => const Color(0xFF4CAF50),
        };
        final label = switch (status) {
          GraphSaveStatus.failed => context.l10n.graphSaveFailed,
          GraphSaveStatus.draft => context.l10n.graphDraft,
          GraphSaveStatus.saving => context.l10n.graphSaving,
          GraphSaveStatus.saved => context.l10n.graphSaved,
        };
        if (compact) {
          return Tooltip(
            message: label,
            child: CanvasToolSurface(
              child: SizedBox.square(
                dimension: 38,
                child: Icon(Icons.circle, size: 9, color: color),
              ),
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainer.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: context.colors.borderGlass),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: context.colors.onSurfaceVariant,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SelectionDeleteDialog extends StatefulWidget {
  const _SelectionDeleteDialog({
    required this.count,
    required this.hasNodes,
    required this.onDelete,
    required this.onRemoveFromGraph,
  });
  final int count;
  final bool hasNodes;
  final Future<void> Function(bool keepChildren)? onDelete;
  final Future<void> Function()? onRemoveFromGraph;
  @override
  State<_SelectionDeleteDialog> createState() => _SelectionDeleteDialogState();
}

class _SelectionDeleteDialogState extends State<_SelectionDeleteDialog> {
  bool _deleting = false;
  String? _error;
  Future<void> _run(Future<void> Function() action) async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = context.l10n.graphDeletionError(error.toString()),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_deleting,
    child: AlertDialog(
      title: Text(
        widget.onRemoveFromGraph != null
            ? context.l10n.taskRemovalQuestion
            : context.l10n.deleteObjectsTitle(widget.count),
      ),
      content: Text(
        _error ??
            (widget.onRemoveFromGraph != null
                ? context.l10n.taskRemovalHelp
                : widget.hasNodes
                ? context.l10n.graphObjectsDeleteHelp
                : context.l10n.stickersDeleteHelp),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        if (widget.onRemoveFromGraph case final remove?)
          TextButton(
            onPressed: _deleting ? null : () => _run(remove),
            child: Text(context.l10n.removeFromGraph),
          ),
        if (widget.onRemoveFromGraph == null && widget.hasNodes)
          TextButton(
            onPressed: _deleting
                ? null
                : () => _run(() => widget.onDelete!(false)),
            child: Text(context.l10n.deleteSubtree),
          ),
        if (widget.onDelete case final delete?)
          FilledButton(
            onPressed: _deleting ? null : () => _run(() => delete(true)),
            style: widget.onRemoveFromGraph != null
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  )
                : null,
            child: Text(
              widget.onRemoveFromGraph != null
                  ? context.l10n.deleteTask
                  : widget.hasNodes
                  ? context.l10n.keepChildren
                  : context.l10n.removeFromBoard,
            ),
          ),
      ],
    ),
  );
}
