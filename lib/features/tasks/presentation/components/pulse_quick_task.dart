import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/app_notifiacations.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/core/utils/date_format.dart';
import 'package:life_os/core/utils/datetime_utils.dart';
import 'package:life_os/core/utils/smart_task_input.dart';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';
import 'quick_entry_expansion.dart';

/// Session state shared by the toolbar and floating presentations.
class PulseQuickTaskController extends ChangeNotifier {
  String draft = '';
  bool _opening = false;
  Rect? Function()? _bounds;

  void _setOpening(bool value) {
    _opening = value;
    if (hasListeners) notifyListeners();
  }
}

class PulseQuickTaskAction extends StatefulWidget {
  const PulseQuickTaskAction({
    super.key,
    required this.addTask,
    required this.isActive,
    required this.watchProjects,
    this.controller,
  });

  final Future<void> Function(Task) addTask;
  final bool Function() isActive;
  final Stream<List<Project>> Function() watchProjects;
  final PulseQuickTaskController? controller;

  @override
  State<PulseQuickTaskAction> createState() => _PulseQuickTaskActionState();
}

class _PulseQuickTaskActionState extends State<PulseQuickTaskAction> {
  final _localController = PulseQuickTaskController();
  PulseQuickTaskController get _controller =>
      widget.controller ?? _localController;
  bool _hovered = false;
  bool _focused = false;

  Rect? _buttonBounds() {
    if (!mounted) return null;
    final button = context.findRenderObject();
    final overlay = Navigator.of(
      context,
      rootNavigator: true,
    ).overlay?.context.findRenderObject();
    if (button is! RenderBox || overlay is! RenderBox || !button.hasSize) {
      return null;
    }
    return overlay.globalToLocal(button.localToGlobal(Offset.zero)) &
        button.size;
  }

  @override
  void dispose() {
    if (_controller._bounds == _buttonBounds) _controller._bounds = null;
    _localController.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final isActive = widget.isActive;
    final controller = _controller;
    if (!isActive() || controller._opening) return;
    final source = _buttonBounds();
    final initialSize = MediaQuery.sizeOf(context);
    controller._setOpening(true);
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    double? closingFrom;
    try {
      final route = RawDialogRoute<int>(
        barrierDismissible: true,
        barrierLabel: context.l10n.close,
        barrierColor: context.colors.surfaceDim.withValues(
          alpha: MediaQuery.orientationOf(context) == Orientation.landscape
              ? .25
              : .75,
        ),
        traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
        transitionDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 360),
        pageBuilder: (_, animation, _) => themes.wrap(
          _QuickTaskNote(
            initialText: controller.draft,
            addTask: widget.addTask,
            watchProjects: widget.watchProjects,
            isActive: isActive,
            onDraftChanged: (text) => controller.draft = text,
            expansion: animation,
            sourceBounds: () {
              final viewport = MediaQuery.sizeOf(navigator.context);
              final initial = (source ?? const Rect.fromLTWH(0, 0, 56, 56))
                  .shift(
                    Offset(
                      viewport.width - initialSize.width,
                      viewport.height - initialSize.height,
                    ),
                  );
              if (animation.status == AnimationStatus.reverse) {
                closingFrom ??= animation.value;
                final current = controller._bounds?.call();
                if (current != null) {
                  final blend = closingFrom == 0
                      ? 1.0
                      : (1 - animation.value / closingFrom!).clamp(0.0, 1.0);
                  return Rect.lerp(initial, current, blend)!;
                }
              }
              return initial;
            },
          ),
        ),
        transitionBuilder: (routeContext, animation, _, child) {
          if (reduceMotion) return child;
          final entrance = animation.drive(
            CurveTween(curve: Curves.easeOutCubic),
          );
          if (MediaQuery.orientationOf(routeContext) == Orientation.landscape) {
            return child;
          }
          return SlideTransition(
            position: entrance.drive(
              Tween(begin: const Offset(0, -1), end: Offset.zero),
            ),
            child: FadeTransition(opacity: entrance, child: child),
          );
        },
      );
      await navigator.push(route);
      await route.completed;
    } finally {
      controller._setOpening(false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _controller, builder: _buildAction);

  Widget _buildAction(BuildContext context, Widget? child) {
    _controller._bounds = _buttonBounds;
    const icon = Icon(Icons.edit_note_rounded, size: 24);
    if (MediaQuery.orientationOf(context) == Orientation.landscape) {
      return Visibility(
        visible: !_controller._opening,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Focus(
            onFocusChange: (focused) => setState(() => _focused = focused),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _hovered || _focused ? 1 : 0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, extension, _) => FloatingActionButton.extended(
                key: const ValueKey('pulse.quick-task.fab'),
                heroTag: null,
                tooltip: context.l10n.quickTaskTitle,
                extendedIconLabelSpacing: 8 * extension,
                extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
                onPressed: _open,
                backgroundColor: context.colors.accentFill,
                foregroundColor: context.colors.isDark
                    ? Colors.black
                    : context.colors.onAccentFill,
                shape: StadiumBorder(
                  side: BorderSide(color: context.colors.primaryContainer),
                ),
                icon: icon,
                label: ClipRect(
                  child: Align(
                    widthFactor: extension,
                    alignment: Alignment.centerLeft,
                    child: Opacity(
                      opacity: extension,
                      child: Text(context.l10n.quickTaskTitle),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (MediaQuery.sizeOf(context).width < 600) {
      return IconButton(
        tooltip: context.l10n.quickTaskTitle,
        color: context.colors.primary,
        onPressed: _open,
        icon: icon,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: context.colors.primary,
          backgroundColor: context.colors.surfaceContainerLow,
          side: BorderSide(color: context.colors.borderGlass),
        ),
        onPressed: _open,
        icon: icon,
        label: Text(
          context.l10n.quickTaskTitle,
          style: const TextStyle(fontFamily: 'Inter'),
        ),
      ),
    );
  }
}

class _QuickTaskNote extends StatefulWidget {
  const _QuickTaskNote({
    required this.initialText,
    required this.addTask,
    required this.isActive,
    required this.onDraftChanged,
    required this.watchProjects,
    required this.expansion,
    required this.sourceBounds,
  });

  final String initialText;
  final Future<void> Function(Task) addTask;
  final bool Function() isActive;
  final ValueChanged<String> onDraftChanged;
  final Stream<List<Project>> Function() watchProjects;
  final Animation<double> expansion;
  final Rect Function() sourceBounds;

  @override
  State<_QuickTaskNote> createState() => _QuickTaskNoteState();
}

class _QuickTaskNoteState extends State<_QuickTaskNote> {
  late final _QuickNoteController _controller;
  final _textFocus = FocusNode();
  late final StreamSubscription<List<Project>> _projectSubscription;
  List<Project>? _projects;
  bool _projectsFailed = false;
  bool _saving = false;
  bool _editingField = false;
  int? _savedBeforeError;

  @override
  void initState() {
    super.initState();
    _controller = _QuickNoteController(
      widget.initialText,
      edit: _edit,
      canEdit: () => !_saving,
    );
    _projectSubscription = widget.watchProjects().listen(
      (projects) {
        if (!mounted) return;
        setState(() {
          _projects = projects;
          _projectsFailed = false;
        });
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(() {
          _projects = null;
          _projectsFailed = true;
        });
      },
    );
  }

  @override
  void dispose() {
    unawaited(_projectSubscription.cancel());
    _textFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    widget.onDraftChanged(text);
    setState(() => _savedBeforeError = null);
  }

  void _setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _onChanged(text);
  }

  Future<void> _save() async {
    final drafts = _controller.drafts;
    final assignments = drafts.map(_resolveProject).toList();
    if (!_canSave(drafts, assignments)) {
      return;
    }
    setState(() {
      _saving = true;
      _savedBeforeError = null;
    });
    var saved = 0;
    try {
      for (final (index, draft) in drafts.indexed) {
        if (!mounted || !widget.isActive()) {
          throw StateError('Quick task panel closed.');
        }
        await widget.addTask(
          Task.blank().copyWith(
            title: draft.title,
            startsAt: Wrapped(
              draft.startMinute == null
                  ? draft.day?.startOfDay
                  : draft.startsAt,
            ),
            endsAt: Wrapped(draft.endsAt),
            dueDate: Wrapped(draft.deadline),
            priority: draft.priority,
            projectId: Wrapped(assignments[index].project?.id),
          ),
        );
        saved++;
      }
    } catch (_) {
      if (!mounted) return;
      if (saved > 0) _setText(_controller.text.substring(drafts[saved].start));
      setState(() {
        _saving = false;
        _savedBeforeError = saved;
      });
      return;
    }
    if (!mounted) return;
    _setText('');
    AppNotification.showSuccess(
      context,
      saved == 1
          ? context.l10n.quickTaskSavedOne
          : context.l10n.quickTaskSavedMany(saved),
    );
    Navigator.pop(context, saved);
  }

  Future<void> _edit(
    QuickTaskDraft draft,
    QuickTaskField field,
    BuildContext anchor,
  ) async {
    if (_saving || _editingField || !widget.isActive()) return;
    final original = _controller.text;
    _editingField = true;
    String? value;
    try {
      value = await switch (field) {
        QuickTaskField.title => _editTitle(draft.title),
        QuickTaskField.date => _editDate(draft.day),
        QuickTaskField.deadline => _editDate(draft.deadline, deadline: true),
        QuickTaskField.time => showDialog<String>(
          context: context,
          builder: (_) => _QuickTaskTimeDialog(
            start: draft.startMinute,
            end: draft.endMinute,
            canClear: draft.spans.any(
              (span) => span.field == QuickTaskField.time,
            ),
          ),
        ),
        QuickTaskField.priority => _editPriority(),
        QuickTaskField.project => _editProject(draft, anchor),
      };
    } finally {
      _editingField = false;
    }
    if (!mounted || !widget.isActive()) return;
    _textFocus.requestFocus();
    if (value == null || _controller.text != original) {
      return;
    }
    final day = draft.day;
    final keepImplicitDay =
        field == QuickTaskField.time &&
        value.isEmpty &&
        day != null &&
        !draft.spans.any((span) => span.field == QuickTaskField.date);
    final replacement = keepImplicitDay ? _dateClause(context, day) : value;
    final updated = draft.replaceField(original, field, replacement);
    _setText(
      updated.isEmpty || updated.trimRight() != updated ? updated : '$updated ',
    );
  }

  Future<String?> _editDate(DateTime? initial, {bool deadline = false}) async {
    final value = initial ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: value.year < 1900 ? DateTime(value.year) : DateTime(1900),
      lastDate: DateTime(value.year > 2100 ? value.year : 2100, 12, 31),
      helpText: deadline
          ? context.l10n.taskDueDate
          : context.l10n.quickTaskDate,
      cancelText: context.l10n.cancel,
      confirmText: context.l10n.apply,
    );
    if (!mounted || date == null) return null;
    return _dateClause(context, date, deadline: deadline);
  }

  Future<String?> _editTitle(String title) => showDialog<String>(
    context: context,
    builder: (_) => _QuickTaskTitleDialog(title: title),
  );

  Future<String?> _editPriority() => showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(context.l10n.priority),
      children: [
        for (var priority = 0; priority < 3; priority++)
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(context, _priorityClause(context, priority)),
            child: Text(_priorityLabel(context, priority)),
          ),
      ],
    ),
  );

  ({Project? project, String? issue}) _resolveProject(QuickTaskDraft draft) {
    final name = draft.projectName;
    if (name == null || name.isEmpty) return (project: null, issue: null);
    final projects = _projects;
    if (projects == null) {
      return (
        project: null,
        issue: _projectsFailed
            ? context.l10n.projectLoadError
            : context.l10n.quickTaskLoadingProjects,
      );
    }
    final id = draft.projectId;
    final key = _projectKey(name);
    final matches = projects
        .where(
          (project) =>
              _projectKey(project.name) == key &&
              (id == null || project.id == id),
        )
        .take(2)
        .toList();
    return switch (matches) {
      [final project] => (project: project, issue: null),
      [] => (project: null, issue: context.l10n.quickTaskUnknownProject(name)),
      _ => (project: null, issue: context.l10n.quickTaskDuplicateProject(name)),
    };
  }

  bool _canSave(
    List<QuickTaskDraft> drafts,
    List<({Project? project, String? issue})> assignments,
  ) =>
      !_saving &&
      drafts.isNotEmpty &&
      drafts.every((draft) => draft.issues.isEmpty) &&
      assignments.every((assignment) => assignment.issue == null);

  Future<String?> _editProject(QuickTaskDraft draft, BuildContext anchor) {
    final overlay =
        Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
    final chip = anchor.findRenderObject()! as RenderBox;
    RelativeRect menuPosition() {
      final origin = chip.localToGlobal(
        Offset(0, chip.size.height + AppSpacing.xs),
        ancestor: overlay,
      );
      return RelativeRect.fromRect(
        origin & Size(chip.size.width, 0),
        Offset.zero & overlay.size,
      );
    }

    var position = menuPosition();
    final projects = [...?_projects]
      ..sort((a, b) => _projectKey(a.name).compareTo(_projectKey(b.name)));
    final byId = {for (final project in projects) project.id: project};
    final nameCounts = <String, int>{};
    for (final project in projects) {
      nameCounts.update(
        _projectKey(project.name),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final selected = _resolveProject(draft).project;
    PopupMenuItem<String> projectItem(Project project) {
      final sameName = nameCounts[_projectKey(project.name)]! > 1;
      final details = [
        if (byId[project.parentProejectId] case final parent?) parent.name,
        if (sameName) project.id.split('-').first,
      ];
      final reference = sameName ? ' @${project.id}' : '';
      return PopupMenuItem<String>(
        key: ValueKey(('pulse.quick-task.project', project.id)),
        value:
            '${_usesEnglishSyntax(context) ? 'project' : 'проект'}: ${quoteQuickTaskTitle(project.name)}$reference',
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(
            Icons.folder_outlined,
            color: parseHexColor(project.color),
          ),
          title: Text(project.name),
          subtitle: details.isEmpty ? null : Text(details.join(' · ')),
          trailing: selected?.id == project.id
              ? Icon(
                  Icons.check_rounded,
                  color: context.colors.primary,
                  size: 18,
                )
              : null,
        ),
      );
    }

    return showMenu<String>(
      context: anchor,
      positionBuilder: (_, _) {
        if (chip.attached && chip.hasSize && overlay.attached) {
          position = menuPosition();
        }
        return position;
      },
      constraints: const BoxConstraints(
        minWidth: 236,
        maxWidth: 340,
        maxHeight: 420,
      ),
      items: [
        PopupMenuItem<String>(
          value: '',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.remove_circle_outline),
            title: Text(context.l10n.noProject),
            trailing: draft.projectName == null
                ? Icon(
                    Icons.check_rounded,
                    color: context.colors.primary,
                    size: 18,
                  )
                : null,
          ),
        ),
        if (projects.isEmpty)
          PopupMenuItem<String>(
            enabled: false,
            child: Text(
              _projectsFailed
                  ? context.l10n.projectLoadError
                  : _projects == null
                  ? context.l10n.quickTaskLoadingProjects
                  : context.l10n.quickTaskNoProjects,
            ),
          ),
        ...projects.map(projectItem),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final drafts = _controller.drafts;
    final assignments = drafts.map(_resolveProject).toList();
    final enabled = _canSave(drafts, assignments);
    final floating = MediaQuery.orientationOf(context) == Orientation.landscape;
    final content = SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(Icons.bolt_rounded, color: context.colors.primaryContainer),
              Expanded(
                child: Text(
                  context.l10n.quickTaskTitle,
                  style: context.typography.bodyMd.copyWith(
                    fontSize: 22,
                    height: 1.2,
                    color: context.colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close,
                onPressed: _saving ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          _composer(enabled, drafts.length, floating: floating),
          if (_savedBeforeError case final count?)
            Text(
              count == 0
                  ? context.l10n.quickTaskSaveFailed
                  : context.l10n.quickTaskPartialSave(count),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (drafts.isNotEmpty) ...[
            Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  Icons.layers_outlined,
                  size: 18,
                  color: context.colors.primary,
                ),
                Expanded(
                  child: Text(
                    context.l10n.quickTaskDraftCount(drafts.length),
                    style: context.typography.bodySm.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (floating)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (MediaQuery.sizeOf(context).height * .35).clamp(
                    100,
                    340,
                  ),
                ),
                child: ListView.separated(
                  key: const ValueKey('pulse.quick-task.drafts'),
                  primary: false,
                  shrinkWrap: true,
                  itemCount: drafts.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (_, index) => _preview(
                    drafts[index],
                    assignments[index].project?.name,
                    assignments[index].issue,
                  ),
                ),
              )
            else
              for (final (index, draft) in drafts.indexed)
                _preview(
                  draft,
                  assignments[index].project?.name,
                  assignments[index].issue,
                ),
          ],
        ],
      ),
    );
    return PopScope(
      canPop: !_saving,
      child: floating
          ? QuickEntryExpansion(
              animation: widget.expansion,
              sourceBounds: widget.sourceBounds,
              label: context.l10n.quickTaskTitle,
              child: content,
            )
          : SafeArea(
              child: Dialog(
                key: const ValueKey('pulse.quick-task.panel'),
                alignment: Alignment.topCenter,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                constraints: const BoxConstraints(
                  maxWidth: QuickEntryExpansion.maxWidth,
                ),
                backgroundColor: context.colors.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                elevation: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: context.colors.isDark
                          ? const [
                              Color(0xFF242123),
                              Color(0xFF171619),
                              Color(0xFF211B1B),
                            ]
                          : [
                              context.colors.surface,
                              context.colors.surfaceContainerLow,
                              context.colors.surface,
                            ],
                    ),
                    border: Border.all(
                      color: context.colors.neutralInk.withValues(alpha: .15),
                    ),
                  ),
                  child: SizedBox(
                    width: QuickEntryExpansion.maxWidth,
                    child: content,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _preview(QuickTaskDraft draft, String? project, String? issue) =>
      _QuickTaskPreview(
        draft: draft,
        projectName: project,
        projectIssue: issue,
        edit: _saving ? null : (field, anchor) => _edit(draft, field, anchor),
      );

  Widget _composer(bool enabled, int count, {required bool floating}) {
    final input = TextField(
      key: const ValueKey('pulse.quick-task.input'),
      autofocus: true,
      focusNode: _textFocus,
      readOnly: _saving,
      controller: _controller,
      onChanged: _onChanged,
      minLines: floating ? 3 : 2,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.newline,
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
      cursorColor: context.colors.primaryContainer,
      style: context.typography.bodyMd,
      strutStyle: const StrutStyle(forceStrutHeight: false),
      decoration: InputDecoration(
        hintText: context.l10n.quickTaskExample,
        hintStyle: context.typography.bodySm.copyWith(
          color: context.colors.onSurfaceVariant.withValues(alpha: .65),
        ),
        filled: true,
        fillColor: context.colors.surfaceContainerLow,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: BorderSide.none,
        ),
      ),
    );
    final label = count == 1
        ? context.l10n.quickTaskAddOne
        : context.l10n.quickTaskAddMany;
    final icon = _saving
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.arrow_forward_rounded, size: 22);
    return GlassPanel(
      color: context.colors.surfaceGlass,
      hasBlur: false,
      borderRadius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          if (floating)
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: SingleChildScrollView(primary: false, child: input),
                  ),
                ),
                Tooltip(
                  message: label,
                  child: FilledButton(
                    key: const ValueKey('pulse.quick-task.save'),
                    onPressed: enabled ? _save : null,
                    style: context.buttons.saveButton.copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(52, 112)),
                      padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
                    ),
                    child: Semantics(label: label, child: icon),
                  ),
                ),
              ],
            )
          else
            input,
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.quickTaskInputHelp,
                style: context.typography.bodySm.copyWith(fontSize: 12),
              ),
              if (!floating)
                FilledButton.icon(
                  key: const ValueKey('pulse.quick-task.save'),
                  onPressed: enabled ? _save : null,
                  style: context.buttons.saveButton,
                  icon: icon,
                  label: Text(label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickNoteController extends TextEditingController {
  _QuickNoteController(String text, {required this.edit, required this.canEdit})
    : super(text: text);

  final void Function(QuickTaskDraft, QuickTaskField, BuildContext) edit;
  final bool Function() canEdit;
  String? _parsedText;
  List<QuickTaskDraft> _drafts = const [];
  List<QuickTaskDraft> _completed = const [];

  static final _delimiter = RegExp(r'[\s,;]');
  static final _preposition = RegExp(
    r'^(?:на|в|во|с|on|at|from)[ \t]+',
    caseSensitive: false,
  );
  static final _unfinishedTitle = RegExp(
    r'(?:^|[ \t])(?:в|во|на|с|до|по|а|затем|потом|дедлайн|приоритет|проект|at|on|from|to|by|then|due|deadline|priority|project)$',
    caseSensitive: false,
  );

  List<QuickTaskDraft> get drafts {
    if (_parsedText != text) {
      final now = DateTime.now();
      _parsedText = text;
      _drafts = parseQuickTasks(text, now);
      final boundary = text.lastIndexOf(_delimiter) + 1;
      _completed = boundary == text.length
          ? _drafts
          : parseQuickTasks(text.substring(0, boundary), now);
    }
    return _drafts;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final live = {for (final draft in drafts) draft.start: draft};
    final content = <InlineSpan>[];
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;

    void appendText(int start, int end) {
      if (start == end) return;
      if (composing.isCollapsed ||
          composing.end <= start ||
          composing.start >= end) {
        content.add(TextSpan(text: text.substring(start, end)));
        return;
      }
      final from = composing.start.clamp(start, end);
      final to = composing.end.clamp(start, end);
      content
        ..add(TextSpan(text: text.substring(start, from)))
        ..add(
          TextSpan(
            text: text.substring(from, to),
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
        )
        ..add(TextSpan(text: text.substring(to, end)));
    }

    bool inside(int offset, int start, int end) =>
        offset > start && offset < end;

    var offset = 0;
    for (final completed in _completed) {
      final draft = live[completed.start];
      if (draft == null) continue;
      final liveSpans = {for (final span in draft.spans) span.start: span};
      final startMinute = completed.startMinute;
      final hasSingleTitle =
          completed.spans
              .where((span) => span.field == QuickTaskField.title)
              .length ==
          1;
      for (final span in completed.spans) {
        final current = liveSpans[span.start];
        if (current == null ||
            current.field != span.field ||
            current.end < span.end) {
          continue;
        }
        final raw = text.substring(span.start, span.end);
        final start =
            span.start +
            (span.field == QuickTaskField.date ||
                    span.field == QuickTaskField.time
                ? _preposition.matchAsPrefix(raw)?.end ?? 0
                : 0);
        final unfinished = span.field == QuickTaskField.title
            ? _unfinishedTitle.firstMatch(raw)
            : null;
        final end = unfinished == null
            ? span.end
            : span.start + unfinished.start;
        if (end <= start ||
            inside(selection.baseOffset, start, end) ||
            inside(selection.extentOffset, start, end) ||
            (!composing.isCollapsed &&
                composing.start < end &&
                composing.end > start)) {
          continue;
        }
        final label = switch (span.field) {
          QuickTaskField.title when hasSingleTitle && unfinished == null =>
            completed.title,
          QuickTaskField.time
              when startMinute != null && completed.issues.isEmpty =>
            _clockRangeLabel(context, startMinute, completed.endMinute),
          QuickTaskField.project
              when completed.projectName?.isNotEmpty ?? false =>
            completed.projectName!,
          _ => text.substring(start, end),
        };
        appendText(offset, start);
        content
          ..add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: _InlineQuickParameter(
                field: span.field,
                label: label,
                onPressed: canEdit()
                    ? (anchor) => edit(draft, span.field, anchor)
                    : null,
              ),
            ),
          )
          // WidgetSpan occupies one UTF-16 offset. Keep the remaining offsets
          // so the caret and native editing actions address the source text.
          ..add(TextSpan(text: '\u2060' * (end - start - 1)));
        offset = end;
      }
    }
    appendText(offset, text.length);
    return TextSpan(style: style, children: content);
  }
}

class _InlineQuickParameter extends StatelessWidget {
  const _InlineQuickParameter({
    required this.field,
    required this.label,
    required this.onPressed,
  });

  final QuickTaskField field;
  final String label;
  final ValueChanged<BuildContext>? onPressed;

  @override
  Widget build(BuildContext context) {
    final (icon, hint) = switch (field) {
      QuickTaskField.title => (
        Icons.check_box_outlined,
        context.l10n.quickTaskEditTitle,
      ),
      QuickTaskField.date => (
        Icons.calendar_today_outlined,
        context.l10n.quickTaskEditDate,
      ),
      QuickTaskField.time => (
        Icons.schedule_outlined,
        context.l10n.quickTaskEditTime,
      ),
      QuickTaskField.deadline => (
        Icons.event_busy_outlined,
        context.l10n.quickTaskEditDeadline,
      ),
      QuickTaskField.priority => (
        Icons.flag_outlined,
        context.l10n.quickTaskEditPriority,
      ),
      QuickTaskField.project => (
        Icons.folder_outlined,
        context.l10n.quickTaskEditProject,
      ),
    };
    final accent = field == QuickTaskField.title
        ? context.colors.primaryContainer
        : context.colors.primary;
    return Semantics(
      hint: hint,
      child: ActionChip(
        onPressed: onPressed == null ? null : () => onPressed!(context),
        backgroundColor: context.colors.accentFill.withValues(alpha: .16),
        side: BorderSide(color: context.colors.primary.withValues(alpha: .42)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        labelPadding: const EdgeInsets.only(left: 5, right: 1),
        labelStyle: context.typography.bodySm.copyWith(
          color: context.colors.onSurface,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
        avatarBoxConstraints: const BoxConstraints.tightFor(
          width: 17,
          height: 17,
        ),
        avatar: Icon(icon, size: 17, color: accent),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            Flexible(
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: context.colors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

bool _usesEnglishSyntax(BuildContext context) =>
    context.l10n.localeName == 'en';

String _dateClause(
  BuildContext context,
  DateTime date, {
  bool deadline = false,
}) {
  if (_usesEnglishSyntax(context)) {
    final isoDate = date.toIso8601String().split('T').first;
    return '${deadline ? 'deadline' : 'on'} $isoDate';
  }
  return '${deadline ? 'дедлайн' : 'на'} ${formatDate(date)}';
}

String _priorityLabel(BuildContext context, int priority) => switch (priority) {
  0 => context.l10n.priorityLow,
  1 => context.l10n.priorityNormal,
  _ => context.l10n.priorityHigh,
};

String _priorityClause(BuildContext context, int priority) {
  if (_usesEnglishSyntax(context)) {
    return 'priority ${const ['low', 'normal', 'high'][priority]}';
  }
  return 'приоритет ${const ['низкий', 'обычный', 'высокий'][priority]}';
}

String _issueLabel(BuildContext context, QuickTaskIssue issue) {
  final l10n = context.l10n;
  return switch (issue) {
    QuickTaskIssue.duplicateParameter => l10n.quickTaskDuplicateField,
    QuickTaskIssue.invalidDate => l10n.quickTaskInvalidDate,
    QuickTaskIssue.invalidDeadline => l10n.quickTaskInvalidDeadline,
    QuickTaskIssue.invalidTime => l10n.quickTaskInvalidTime,
    QuickTaskIssue.timeOrder => l10n.quickTaskTimeOrder,
    QuickTaskIssue.missingProjectName => l10n.quickTaskMissingProjectName,
    QuickTaskIssue.missingTitle => l10n.quickTaskMissingTitle,
  };
}

String _projectKey(String name) => name.trim().toLowerCase();

String _clockLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

String _displayClock(BuildContext context, int minute) =>
    _usesEnglishSyntax(context)
    ? TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context)
    : _clockLabel(minute);

String _clockRangeLabel(BuildContext context, int start, int? end) =>
    end == null
    ? _displayClock(context, start)
    : '${_displayClock(context, start)}–${_displayClock(context, end)}';

class _QuickTaskPreview extends StatelessWidget {
  const _QuickTaskPreview({
    required this.draft,
    required this.edit,
    required this.projectName,
    required this.projectIssue,
  });

  final QuickTaskDraft draft;
  final void Function(QuickTaskField, BuildContext)? edit;
  final String? projectName;
  final String? projectIssue;

  @override
  Widget build(BuildContext context) {
    final start = draft.startMinute;
    final end = draft.endMinute;
    final day = draft.day;
    final deadline = draft.deadline;
    return GlassPanel(
      hasBlur: false,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      borderRadius: AppRadius.lg,
      borderColor: draft.issues.isEmpty && projectIssue == null
          ? null
          : context.colors.tertiary.withValues(alpha: .45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(
                Icons.task_alt_outlined,
                color: context.colors.primaryContainer,
                size: 20,
              ),
              Expanded(
                child: Text(
                  draft.title.isEmpty
                      ? context.l10n.quickTaskUntitled
                      : draft.title,
                  style: context.typography.bodyMd.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.quickTaskEditTitle,
                onPressed: edit == null
                    ? null
                    : () => edit!(QuickTaskField.title, context),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _chip(
                QuickTaskField.date,
                Icons.event_outlined,
                day == null
                    ? context.l10n.syncFieldDate
                    : MaterialLocalizations.of(context).formatCompactDate(day),
              ),
              _chip(
                QuickTaskField.time,
                Icons.schedule,
                start == null
                    ? context.l10n.quickTaskTimeLabel
                    : _clockRangeLabel(context, start, end),
              ),
              if (deadline != null ||
                  draft.spans.any(
                    (span) => span.field == QuickTaskField.deadline,
                  ))
                _chip(
                  QuickTaskField.deadline,
                  Icons.event_busy_outlined,
                  deadline == null
                      ? context.l10n.taskDueDate
                      : context.l10n.quickTaskDeadlineOn(
                          MaterialLocalizations.of(
                            context,
                          ).formatCompactDate(deadline),
                        ),
                ),
              _chip(
                QuickTaskField.priority,
                Icons.flag_outlined,
                _priorityLabel(context, draft.priority),
              ),
              _chip(
                QuickTaskField.project,
                Icons.folder_outlined,
                projectName ?? draft.projectName ?? context.l10n.graphProject,
              ),
            ],
          ),
          for (final issue in [
            for (final code in draft.issues) _issueLabel(context, code),
            ?projectIssue,
          ])
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                issue,
                style: context.typography.bodySm.copyWith(
                  color: context.colors.tertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(QuickTaskField field, IconData icon, String label) => Builder(
    builder: (context) => ActionChip(
      avatar: Icon(icon, size: 16, color: context.colors.primary),
      label: Text(label, overflow: TextOverflow.ellipsis),
      labelStyle: context.typography.codeLabel.copyWith(
        letterSpacing: 0,
        height: 1.2,
      ),
      backgroundColor: context.colors.surfaceContainerHigh.withValues(
        alpha: .45,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      side: BorderSide(color: context.colors.borderGlass),
      onPressed: edit == null ? null : () => edit!(field, context),
    ),
  );
}

class _QuickTaskTitleDialog extends StatefulWidget {
  const _QuickTaskTitleDialog({required this.title});

  final String title;

  @override
  State<_QuickTaskTitleDialog> createState() => _QuickTaskTitleDialogState();
}

class _QuickTaskTitleDialogState extends State<_QuickTaskTitleDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.title)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.title.length,
      );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    if (title.isNotEmpty) Navigator.pop(context, quoteQuickTaskTitle(title));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.taskTitle),
    content: TextField(
      controller: _controller,
      autofocus: true,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(context.l10n.apply)),
    ],
  );
}

class _QuickTaskTimeDialog extends StatefulWidget {
  const _QuickTaskTimeDialog({
    required this.start,
    required this.end,
    required this.canClear,
  });

  final int? start;
  final int? end;
  final bool canClear;

  @override
  State<_QuickTaskTimeDialog> createState() => _QuickTaskTimeDialogState();
}

class _QuickTaskTimeDialogState extends State<_QuickTaskTimeDialog> {
  late int _start = widget.start ?? 9 * 60;
  late int? _end = widget.end;

  Future<void> _pick({required bool isEnd}) async {
    final minute = (isEnd ? _end : _start) ?? (_start + 60).clamp(0, 1439);
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      initialEntryMode: TimePickerEntryMode.input,
      helpText: isEnd ? context.l10n.workLogEnd : context.l10n.taskStartsAt,
      cancelText: context.l10n.cancel,
      confirmText: context.l10n.apply,
      builder: (context, child) => _usesEnglishSyntax(context)
          ? child!
          : MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
    );
    if (!mounted || value == null) return;
    setState(() {
      final selected = value.hour * 60 + value.minute;
      if (isEnd) {
        _end = selected;
      } else {
        _start = selected;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final end = _end;
    final valid = end == null || end > _start;
    return AlertDialog(
      scrollable: true,
      title: Text(context.l10n.quickTaskTime),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: () => _pick(isEnd: false),
            child: Text(
              context.l10n.quickTaskStartAt(_displayClock(context, _start)),
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: () => _pick(isEnd: true),
                child: Text(
                  end == null
                      ? context.l10n.quickTaskAddEnd
                      : context.l10n.quickTaskEndAt(
                          _displayClock(context, end),
                        ),
                ),
              ),
              if (end != null)
                IconButton(
                  tooltip: context.l10n.quickTaskClearEnd,
                  onPressed: () => setState(() => _end = null),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
            ],
          ),
          if (!valid) Text(context.l10n.quickTaskTimeOrder),
        ],
      ),
      actions: [
        if (widget.canClear)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(context.l10n.clearTime),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: !valid
              ? null
              : () => Navigator.pop(
                  context,
                  _usesEnglishSyntax(context)
                      ? end == null
                            ? 'at ${_clockLabel(_start)}'
                            : 'from ${_clockLabel(_start)} to ${_clockLabel(end)}'
                      : end == null
                      ? 'в ${_clockLabel(_start)}'
                      : 'с ${_clockLabel(_start)} до ${_clockLabel(end)}',
                ),
          child: Text(context.l10n.apply),
        ),
      ],
    );
  }
}
