import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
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
  });
  final String content;
  final ProjectsQueries? projects;
  final DateTime? modifiedAt;
  final ValueChanged<String>? onChanged;
  final List<String> Function()? tagSuggestions;
  final bool scrollable;
  @override
  State<NotePropertiesPanel> createState() => _NotePropertiesPanelState();
}

class _NotePropertiesPanelState extends State<NotePropertiesPanel> {
  static const _text = Color(0xFFD8D3D1);
  static const _muted = Color(0xFFB7B0AE);
  late Stream<List<Project>>? _projects = widget.projects?.watchAllProjects();
  final _tag = TextEditingController();
  final _tagFocus = FocusNode();
  String _source = '';
  NoteProperties? _properties;
  bool _addingTags = false;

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
                    if (editable && widget.projects != null)
                      _button(
                        key: const ValueKey('note-project-add'),
                        tooltip: context.l10n.noteLinkProject,
                        icon: Icons.add,
                        onPressed: snapshot.hasData
                            ? () => _pickProject(
                                projects.values.toList(),
                                properties,
                              )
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
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF383335)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF242123), Color(0xFF1D1B1D)],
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
                    : wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: fields),
                          Container(
                            width: 1,
                            height: 64,
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            color: Colors.white.withValues(alpha: .08),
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
                              color: Colors.white.withValues(alpha: .08),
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

  TextStyle get _labelStyle =>
      AppTypography.bodySm.copyWith(color: _muted, fontSize: 12, height: 1.25);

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
    optionsViewBuilder: (context, select, options) {
      final values = options.toList();
      return Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(260, MediaQuery.sizeOf(context).width - 32),
            maxHeight: 180,
          ),
          child: Material(
            key: const ValueKey('note-tag-suggestions'),
            color: AppColors.surfaceContainerHigh,
            elevation: 8,
            shadowColor: Colors.black54,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.borderGlass),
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
                          ? AppColors.primary.withValues(alpha: .1)
                          : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: InkWell(
                      key: ValueKey('note-tag-suggestion-${option.tag}'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => select(option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.sell_outlined,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '#${option.tag}',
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
    },
  );

  Widget _propertyRow({
    required IconData icon,
    required String label,
    required List<Widget> children,
  }) => LayoutBuilder(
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
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF302B2D), Color(0xFF252124)],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: .08)),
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
            ? AppColors.primaryContainer.withValues(alpha: .075)
            : Colors.white.withValues(alpha: .025),
        border: Border.all(
          color: accent
              ? AppColors.primaryContainer.withValues(alpha: .32)
              : Colors.white.withValues(alpha: .1),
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

  Future<void> _pickProject(
    List<Project> projects,
    NoteProperties properties,
  ) async {
    final id = await showDialog<String>(
      context: context,
      builder: (_) => _ProjectPicker(
        projects: projects
            .where((p) => !properties.projects.contains(p.id))
            .toList(),
      ),
    );
    if (id == null || !mounted) return;
    final current = NoteProperties.parse(widget.content);
    if (current.error == null) {
      _change(() => current.withProjects([...current.projects, id]));
    }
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

class _ProjectPicker extends StatefulWidget {
  const _ProjectPicker({required this.projects});
  final List<Project> projects;
  @override
  State<_ProjectPicker> createState() => _ProjectPickerState();
}

class _ProjectPickerState extends State<_ProjectPicker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final projects =
        widget.projects
            .where((p) => p.name.toLowerCase().contains(_query))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return AlertDialog(
      title: Text(context.l10n.noteLinkProject),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: context.l10n.searchProjects,
              ),
              onChanged: (value) =>
                  setState(() => _query = value.toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: projects.isEmpty
                  ? Center(child: Text(context.l10n.nothingFound))
                  : ListView.builder(
                      itemCount: projects.length,
                      itemBuilder: (_, index) {
                        final project = projects[index];
                        return ListTile(
                          leading: const Icon(Icons.folder_outlined),
                          title: Text(project.name),
                          subtitle: Text(
                            project.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, project.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
      ],
    );
  }
}
