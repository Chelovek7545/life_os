import 'package:life_os/core/theme/theme_extensions.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/theme/app_menu_styles.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/features/projects/presentation/widgets/project_color_picker.dart';
import 'package:projects_api/projects_api.dart';

enum _ProjectTemplate {
  blank(Icons.insert_drive_file_outlined),
  study(Icons.menu_book_outlined),
  research(Icons.science_outlined),
  development(Icons.code),
  clinical(Icons.medical_services_outlined);

  const _ProjectTemplate(this.icon);
  final IconData icon;

  String label(BuildContext context) => switch (this) {
    blank => context.l10n.projectTemplateBlank,
    study => context.l10n.projectTemplateStudy,
    research => context.l10n.projectTemplateResearch,
    development => context.l10n.projectTemplateDevelopment,
    clinical => context.l10n.projectTemplateClinical,
  };

  String description(BuildContext context) => switch (this) {
    blank => '',
    study => context.l10n.projectTemplateStudyText,
    research => context.l10n.projectTemplateResearchText,
    development => context.l10n.projectTemplateDevelopmentText,
    clinical => context.l10n.projectTemplateClinicalText,
  };
}

class EditProjectCard extends StatefulWidget {
  const EditProjectCard({
    super.key,
    required this.onSave,
    required this.onCancel,
    this.project,
    this.isCompleted = false,
  });

  final FutureOr<void> Function(Project project) onSave;
  final VoidCallback onCancel;
  final Project? project;
  final bool isCompleted;

  @override
  State<EditProjectCard> createState() => _EditProjectCardState();
}

class _EditProjectCardState extends State<EditProjectCard> {
  Color get _controlFill => context.colors.isDark
      ? const Color(0xFF1B1C20)
      : context.colors.surfaceContainerLow;
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.project?.name);
  late final _description = TextEditingController(
    text: widget.project?.description,
  );
  late Color _color = widget.project == null
      ? context.colors.primaryContainer
      : parseHexColor(widget.project!.color);
  String? _changedColor;
  late DateTime? _dueDate = widget.project?.dueDate;
  late bool _archived = widget.project?.isArchived ?? false;
  _ProjectTemplate? _template = _ProjectTemplate.blank;
  String? _appliedTemplateText;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final original = widget.project;
    final name = _name.text.trim();
    final description = _description.text;
    final color = _changedColor ?? original?.color ?? _color.toHex();
    final project = (original ?? Project.create(name: name)).copyWith(
      name: name,
      description: description,
      color: color,
      dueDate: Wrapped(_dueDate),
      isArchived: _archived,
    );
    try {
      await widget.onSave(project);
    } catch (_) {
      if (mounted) {
        setState(() => _saveFailed = true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2140),
    );
    if (mounted && date != null) setState(() => _dueDate = date);
  }

  void _selectTemplate(_ProjectTemplate template) {
    final text = template.description(context);
    _description.text = text;
    setState(() {
      _template = template;
      _appliedTemplateText = text;
    });
  }

  InputDecoration _input(String label, {IconData? icon}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: context.colors.borderGlass),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      filled: true,
      fillColor: _controlFill,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: context.colors.primaryContainer),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    );
  }

  Widget _folder({
    required double size,
    required double iconSize,
    bool glow = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _color.withValues(alpha: .25),
            _color.withValues(alpha: .08),
          ],
        ),
        border: Border.all(color: _color.withValues(alpha: .32)),
        boxShadow: [
          if (glow)
            BoxShadow(color: _color.withValues(alpha: .22), blurRadius: 22),
        ],
      ),
      child: Icon(
        Icons.folder_outlined,
        color: context.colors.isDark
            ? Color.lerp(_color, Colors.white, .4)
            : context.colors.readableAccent(_color),
        size: iconSize,
      ),
    );
  }

  Widget _identity(bool wide) {
    final fields = Column(
      spacing: 12,
      children: [
        TextFormField(
          controller: _name,
          readOnly: _saving,
          cursorColor: context.colors.primaryContainer,
          textInputAction: TextInputAction.next,
          decoration: _input(context.l10n.projectName),
          validator: (value) => value == null || value.trim().isEmpty
              ? context.l10n.nameRequired
              : null,
        ),
        TextFormField(
          controller: _description,
          readOnly: _saving,
          cursorColor: context.colors.primaryContainer,
          decoration: _input(
            context.l10n.taskDescription,
          ).copyWith(alignLabelWithHint: true),
          minLines: 3,
          maxLines: 5,
          onChanged: widget.project == null
              ? (_) => setState(() {
                  _template = null;
                  _appliedTemplateText = null;
                })
              : null,
        ),
      ],
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 18,
            children: [
              _folder(size: 136, iconSize: 53),
              Expanded(child: fields),
            ],
          )
        : fields;
  }

  Widget _settings(bool wide) {
    final theme = Theme.of(context);
    final date = _dueDate;
    final dateSelector = Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _saving ? null : _pickDate,
            borderRadius: BorderRadius.circular(15),
            child: InputDecorator(
              decoration: _input(
                context.l10n.projectDeadline,
                icon: Icons.calendar_today_outlined,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      date == null
                          ? context.l10n.projectDeadlineUnset
                          : MaterialLocalizations.of(
                              context,
                            ).formatCompactDate(date),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 20),
                ],
              ),
            ),
          ),
        ),
        if (date != null)
          IconButton(
            tooltip: context.l10n.clearProjectDeadline,
            onPressed: _saving ? null : () => setState(() => _dueDate = null),
            icon: const Icon(Icons.close, size: 19),
          ),
      ],
    );
    final statusSelector = DropdownButtonFormField<bool>(
      initialValue: _archived,
      decoration: _input(context.l10n.taskStatus, icon: Icons.layers_outlined),
      isExpanded: true,
      icon: const Icon(Icons.expand_more, size: 20),
      borderRadius: AppMenuStyles.radius,
      dropdownColor: context.colors.surfaceContainerHigh,
      items: [
        DropdownMenuItem(
          value: false,
          child: Text(
            widget.isCompleted
                ? context.l10n.projectCompleted
                : context.l10n.projectActive,
          ),
        ),
        DropdownMenuItem(
          value: true,
          child: Text(context.l10n.projectArchived),
        ),
      ],
      onChanged: _saving ? null : (value) => setState(() => _archived = value!),
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Expanded(child: dateSelector),
              Expanded(child: statusSelector),
            ],
          )
        : Column(spacing: 12, children: [dateSelector, statusSelector]);
  }

  Widget _templates() {
    final theme = Theme.of(context);
    final enabled =
        !_saving &&
        (_description.text.isEmpty ||
            _description.text == _appliedTemplateText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          context.l10n.projectDescriptionTemplate,
          style: theme.textTheme.titleSmall,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final template in _ProjectTemplate.values)
              ChoiceChip(
                label: Text(
                  template.label(context),
                  overflow: TextOverflow.ellipsis,
                ),
                labelStyle: TextStyle(
                  color: enabled
                      ? context.colors.onSurface
                      : theme.disabledColor,
                  fontWeight: FontWeight.w600,
                ),
                avatar: Icon(
                  template.icon,
                  size: 18,
                  color: enabled
                      ? context.colors.onSurface
                      : theme.disabledColor,
                ),
                selected: _template == template,
                showCheckmark: false,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                backgroundColor: _controlFill,
                selectedColor: context.colors.primaryContainer.withValues(
                  alpha: .28,
                ),
                side: BorderSide(
                  color: _template == template
                      ? context.colors.primaryContainer
                      : context.colors.borderGlass,
                ),
                onSelected: enabled ? (_) => _selectTemplate(template) : null,
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final creating = widget.project == null;
    return Material(
      color: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: context.colors.isDark
                ? const [
                    Color(0xFF1F1815),
                    Color(0xFF101013),
                    Color(0xFF151215),
                  ]
                : [
                    context.colors.surface,
                    context.colors.surfaceContainerLow,
                    context.colors.surface,
                  ],
            stops: [0, .35, 1],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: context.colors.borderGlass),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 560;
            return Padding(
              padding: EdgeInsets.all(wide ? 26 : 16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 18,
                  children: [
                    Row(
                      spacing: 12,
                      children: [
                        _folder(
                          size: wide ? 60 : 46,
                          iconSize: wide ? 30 : 24,
                          glow: true,
                        ),
                        Expanded(
                          child: Text(
                            creating
                                ? context.l10n.newProjectOption
                                : context.l10n.editProject,
                            style:
                                (wide
                                        ? theme.textTheme.headlineMedium
                                        : theme.textTheme.headlineSmall)
                                    ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.close,
                          onPressed: _saving ? null : widget.onCancel,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    _identity(wide),
                    ProjectColorPicker(
                      color: _color,
                      enabled: !_saving,
                      onChanged: (color) => setState(() {
                        _color = color;
                        _changedColor = color.toHex();
                      }),
                    ),
                    _settings(wide),
                    if (creating) _templates(),
                    if (_saveFailed)
                      Text(
                        context.l10n.projectSaveError,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: _saving ? null : widget.onCancel,
                          child: Text(context.l10n.cancel),
                        ),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: context.colors.accentFill,
                            foregroundColor: context.colors.onAccentFill,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 10,
                            children: [
                              Flexible(
                                child: Text(
                                  _saving
                                      ? context.l10n.savingInProgress
                                      : creating
                                      ? context.l10n.createProject
                                      : context.l10n.saveChanges,
                                ),
                              ),
                              if (!_saving)
                                Icon(
                                  creating ? Icons.arrow_forward : Icons.check,
                                  size: 18,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
