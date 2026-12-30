import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/l10n/l10n.dart';

class NotePropertiesPanel extends StatefulWidget {
  const NotePropertiesPanel({
    super.key,
    required this.content,
    this.projects,
    this.modifiedAt,
    this.onChanged,
    this.tagSuggestions,
    this.scrollable = true,
    this.compact = false,
  });
  final String content;
  final ProjectsQueries? projects;
  final DateTime? modifiedAt;
  final ValueChanged<String>? onChanged;
  final List<String> Function()? tagSuggestions;
  final bool scrollable;
  final bool compact;
  @override
  State<NotePropertiesPanel> createState() => _NotePropertiesPanelState();
}

class _NotePropertiesPanelState extends State<NotePropertiesPanel> {
  Color get _text => context.colors.isDark
      ? const Color(0xFFD8D3D1)
      : context.colors.onSurface;
  Color get _muted => context.colors.isDark
      ? const Color(0xFFB7B0AE)
      : context.colors.onSurfaceVariant;
  late Stream<List<Project>>? _projects = widget.projects?.watchAllProjects();
  final _tag = TextEditingController();
  final _tagFocus = FocusNode();
  final _project = TextEditingController();
  final _projectFocus = FocusNode();
  String _source = '';
  NoteProperties? _properties;
  bool _addingTags = false;
  bool _addingProject = false;

  @override
  void didUpdateWidget(covariant NotePropertiesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projects != widget.projects) {
      _projects = widget.projects?.watchAllProjects();
    }
  }

  @override
  void dispose() {
    _tag.dispose();
    _tagFocus.dispose();
    _project.dispose();
    _projectFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_properties == null || _source != widget.content) {
      _source = widget.content;
      _properties = NoteProperties.parse(_source);
    }
    final properties = _properties!;
    final editable = properties.error == null && widget.onChanged != null;
    return StreamBuilder<List<Project>>(
      stream: _projects,
      builder: (context, snapshot) {
        final projects = {
          for (final p in snapshot.data ?? <Project>[]) p.id: p,
        };
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >= 820 &&
                MediaQuery.textScalerOf(context).scale(14) <= 19;
            final padding = constraints.maxWidth >= 600 ? 12.0 : 8.0;
            final fields = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _propertyRow(
                  icon: Icons.folder_outlined,
                  label: context.l10n.projects,
                  children: [
                    for (final id in properties.projects)
                      _chip(
                        key: ValueKey('note-project-$id'),
                        label:
                            projects[id]?.name ??
                            (snapshot.connectionState == ConnectionState.waiting
                                ? context.l10n.noteProjectLoading
                                : context.l10n.noteProjectUnavailable),
                        icon: Icons.folder_outlined,
                        onRemove: editable
                            ? () => _change(
                                () => properties.withProjects(
                                  properties.projects.where(
                                    (value) => value != id,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    if (_addingProject && editable && snapshot.hasData)
                      SizedBox(
                        width: 132,
                        child: _projectInput(projects.values.toList()),
                      ),
                    if (editable && widget.projects != null)
                      _button(
                        key: const ValueKey('note-project-add'),
                        tooltip: context.l10n.noteLinkProject,
                        icon: _addingProject ? Icons.check : Icons.add,
                        onPressed: snapshot.hasData
                            ? () {
                                if (_addingProject) {
                                  _submitProject(projects.values.toList());
                                } else {
                                  setState(() => _addingProject = true);
                                }
                              }
                            : null,
                      ),
                    if (snapshot.hasError)
                      Text(
                        context.l10n.noteProjectsLoadError,
                        style: _labelStyle,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _propertyRow(
                  icon: Icons.sell_outlined,
                  label: context.l10n.noteTagsLabel,
                  children: [
                    for (final tag in properties.tags)
                      _chip(
                        key: ValueKey('note-tag-$tag'),
                        label: tag,
                        accent: true,
                        onRemove: editable
                            ? () => _change(
                                () => properties.withTags(
                                  properties.tags.where(
                                    (value) => value != tag,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    if (_addingTags && editable)
                      SizedBox(width: 132, child: _tagInput(properties)),
                    if (editable)
                      _button(
                        key: const ValueKey('note-tag-add'),
                        tooltip: context.l10n.noteAddTags,
                        icon: _addingTags ? Icons.check : Icons.add,
                        onPressed: () {
                          if (_addingTags) {
                            _addTags(properties);
                          } else {
                            setState(() => _addingTags = true);
                          }
                        },
                      ),
                  ],
                ),
              ],
            );
            final dates = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dateRow(
                  Icons.calendar_today_outlined,
                  context.l10n.noteCreatedLabel,
                  properties.createdAt,
                ),
                const SizedBox(height: 8),
                _dateRow(
                  Icons.update_outlined,
                  context.l10n.noteModifiedLabel,
                  widget.modifiedAt ?? properties.modifiedAt,
                ),
              ],
            );
            return Container(
              key: const ValueKey('note-properties'),
              padding: EdgeInsets.all(padding),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.compact ? 10 : 14),
                border: Border.all(
                  color: (context.colors.isDark
                      ? const Color(0xFF383335)
                      : context.colors.borderGlass),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: context.colors.isDark
                      ? const [Color(0xFF242123), Color(0xFF1D1B1D)]
                      : [
                          context.colors.surfaceContainerLow,
                          context.colors.surface,
                        ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .1),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _viewport(
                properties.error != null
                    ? Text(
                        context.l10n.noteYamlError(properties.error!),
                        style: _labelStyle.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    : widget.compact
                    ? Wrap(
                        spacing: 20,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ...fields.children.where(
                            (child) => child is! SizedBox,
                          ),
                          ...dates.children.where(
                            (child) => child is! SizedBox,
                          ),
                        ],
                      )
                    : wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: fields),
                          Container(
                            width: 1,
                            height: 64,
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            color: context.colors.neutralInk.withValues(
                              alpha: .08,
                            ),
                          ),
                          Expanded(flex: 2, child: dates),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          fields,
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Divider(
                              height: 1,
                              color: context.colors.neutralInk.withValues(
                                alpha: .08,
                              ),
                            ),
                          ),
                          dates,
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _viewport(Widget child) => widget.scrollable
      ? ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 160),
          child: SingleChildScrollView(primary: false, child: child),
        )
      : child;

  TextStyle get _labelStyle => context.typography.bodySm.copyWith(
    color: _muted,
    fontSize: 12,
    height: 1.25,
  );

  Widget _tagInput(
    NoteProperties properties,
  ) => RawAutocomplete<({String tag, String input})>(
    textEditingController: _tag,
    focusNode: _tagFocus,
    displayStringForOption: (option) => option.input,
    optionsBuilder: (value) {
      final tokens = value.text.split(RegExp(r'[,\s]+'));
      final query = tokens
          .removeLast()
          .replaceFirst(RegExp(r'^#'), '')
          .toLowerCase();
      final pending = tokens
          .map((tag) => tag.replaceFirst(RegExp(r'^#'), ''))
          .where((tag) => tag.isNotEmpty)
          .toList();
      final tags =
          (widget.tagSuggestions?.call() ?? const <String>[])
              .where(
                (tag) =>
                    !properties.tags.contains(tag) &&
                    !pending.contains(tag) &&
                    tag.toLowerCase().contains(query),
              )
              .toSet()
              .toList()
            ..sort();
      return tags.map((tag) => (tag: tag, input: [...pending, tag].join(', ')));
    },
    onSelected: (_) => _addTags(NoteProperties.parse(widget.content)),
    fieldViewBuilder: (_, controller, focus, submit) => TextField(
      key: const ValueKey('note-tag-input'),
      controller: controller,
      focusNode: focus,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onEditingComplete: () {},
      style: _labelStyle.copyWith(color: _text),
      decoration: InputDecoration(
        isDense: true,
        hintText: context.l10n.noteAddTags,
        hintStyle: _labelStyle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      onSubmitted: (_) {
        submit();
        if (_addingTags) _addTags(NoteProperties.parse(widget.content));
      },
    ),
    optionsViewBuilder: (context, select, options) => _suggestions(
      context,
      select,
      options,
      kind: 'tag',
      icon: Icons.sell_outlined,
      id: (option) => option.tag,
      label: (option) => '#${option.tag}',
    ),
  );

  Widget _propertyRow({
    required IconData icon,
    required String label,
    required List<Widget> children,
  }) => widget.compact
      ? Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: _text),
                const SizedBox(width: 8),
                Flexible(child: Text(label, style: _labelStyle)),
              ],
            ),
            if (children.isEmpty) Text('—', style: _labelStyle),
            ...children,
          ],
        )
      : LayoutBuilder(
          builder: (context, constraints) {
            final labelWidth = constraints.maxWidth < 250 ? 88.0 : 92.0;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: labelWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(icon, size: 16, color: _text),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _labelStyle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: children.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('—', style: _labelStyle),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: children,
                        ),
                ),
              ],
            );
          },
        );

  Widget _dateRow(IconData icon, String label, DateTime? date) {
    final value = date == null
        ? '—'
        : DateFormat.yMMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).add_Hm().format(date.toLocal());
    return _propertyRow(
      icon: icon,
      label: label,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(value, style: _labelStyle.copyWith(color: _text)),
        ),
      ],
    );
  }

  Widget _button({
    Key? key,
    required String tooltip,
    required IconData icon,
    VoidCallback? onPressed,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: context.colors.isDark
            ? const [Color(0xFF302B2D), Color(0xFF252124)]
            : [context.colors.surface, context.colors.surfaceContainerLow],
      ),
      border: Border.all(
        color: context.colors.neutralInk.withValues(alpha: .08),
      ),
      borderRadius: BorderRadius.circular(10),
    ),
    child: IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 28, height: 28),
      padding: const EdgeInsets.all(5),
      style: IconButton.styleFrom(
        foregroundColor: _text,
        disabledForegroundColor: _muted.withValues(alpha: .45),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 16),
    ),
  );

  Widget _chip({
    required Key key,
    required String label,
    IconData? icon,
    bool accent = false,
    VoidCallback? onRemove,
  }) => Tooltip(
    message: label,
    child: Container(
      key: key,
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
      decoration: BoxDecoration(
        color: accent
            ? context.colors.primaryContainer.withValues(alpha: .075)
            : context.colors.neutralInk.withValues(alpha: .025),
        border: Border.all(
          color: accent
              ? context.colors.primaryContainer.withValues(alpha: .32)
              : context.colors.neutralInk.withValues(alpha: .1),
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: _text),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _labelStyle.copyWith(color: _text),
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: context.l10n.removeFromNote,
              onPressed: onRemove,
              constraints: const BoxConstraints.tightFor(width: 22, height: 22),
              padding: const EdgeInsets.all(5),
              style: IconButton.styleFrom(
                foregroundColor: _muted,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.close, size: 13),
            ),
          ] else
            const SizedBox(width: 6),
        ],
      ),
    ),
  );

  List<Project> _matchingProjects(List<Project> projects, String query) {
    final current = NoteProperties.parse(widget.content);
    if (current.error != null || widget.onChanged == null) return [];
    final search = query.trim().toLowerCase();
    return projects
        .where(
          (project) =>
              !current.projects.contains(project.id) &&
              project.name.toLowerCase().contains(search),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Widget _projectInput(List<Project> projects) => RawAutocomplete<Project>(
    textEditingController: _project,
    focusNode: _projectFocus,
    displayStringForOption: (project) => project.name,
    optionsBuilder: (value) => _matchingProjects(projects, value.text),
    onSelected: _addProject,
    fieldViewBuilder: (_, controller, focus, submit) => TextField(
      key: const ValueKey('note-project-input'),
      controller: controller,
      focusNode: focus,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onEditingComplete: () {},
      style: _labelStyle.copyWith(color: _text),
      decoration: InputDecoration(
        isDense: true,
        hintText: context.l10n.searchProjects,
        hintStyle: _labelStyle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      onSubmitted: (_) {
        submit();
        if (_addingProject) _submitProject(projects);
      },
    ),
    optionsViewBuilder: (context, select, options) => _suggestions(
      context,
      select,
      options,
      kind: 'project',
      icon: Icons.folder_outlined,
      id: (project) => project.id,
      label: (project) => project.name,
    ),
  );

  void _submitProject(List<Project> projects) {
    final query = _project.text.trim();
    if (query.isEmpty) {
      setState(() => _addingProject = false);
      return;
    }
    final matches = _matchingProjects(projects, query);
    if (matches.length == 1) {
      _addProject(matches.single);
    } else {
      _projectFocus.requestFocus();
    }
  }

  void _addProject(Project project) {
    final current = NoteProperties.parse(widget.content);
    if (current.error != null || widget.onChanged == null) return;
    if (_change(
      () => current.withProjects({...current.projects, project.id}),
    )) {
      _project.clear();
      setState(() => _addingProject = false);
    }
  }

  Widget _suggestions<T extends Object>(
    BuildContext context,
    AutocompleteOnSelected<T> select,
    Iterable<T> options, {
    required String kind,
    required IconData icon,
    required String Function(T) id,
    required String Function(T) label,
  }) {
    final values = options.toList();
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(260, MediaQuery.sizeOf(context).width - 32),
          maxHeight: 180,
        ),
        child: Material(
          key: ValueKey('note-$kind-suggestions'),
          color: context.colors.surfaceContainerHigh,
          elevation: 8,
          shadowColor: Colors.black54,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.colors.borderGlass),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.all(4),
            itemCount: values.length,
            itemBuilder: (context, index) {
              final option = values[index];
              final highlighted =
                  AutocompleteHighlightedOption.of(context) == index;
              return Semantics(
                selected: highlighted,
                child: Ink(
                  decoration: BoxDecoration(
                    color: highlighted
                        ? context.colors.primary.withValues(alpha: .1)
                        : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: InkWell(
                    key: ValueKey('note-$kind-suggestion-${id(option)}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => select(option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(icon, size: 15, color: context.colors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label(option),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _labelStyle.copyWith(color: _text),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _addTags(NoteProperties properties) {
    final tags = _tag.text
        .split(RegExp(r'[,\s]+'))
        .map((t) => t.replaceFirst(RegExp(r'^#'), ''))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tags.isEmpty) {
      setState(() => _addingTags = false);
      return;
    }
    if (_change(() => properties.withTags([...properties.tags, ...tags]))) {
      _tag.clear();
      setState(() => _addingTags = false);
    }
  }

  bool _change(String Function() edit) {
    try {
      widget.onChanged?.call(edit());
      return true;
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.noteYamlError(error.toString()))),
      );
      return false;
    }
  }
}
