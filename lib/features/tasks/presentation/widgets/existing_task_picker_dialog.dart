import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/features/tasks/presentation/task_status_visuals.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:tasks_api/tasks_api.dart' show Task;
import 'package:projects_api/projects_api.dart';
import 'package:intl/intl.dart';

const _muted = Color(0xFFA8A2A0);

/// Выбор задачи по ID. При наличии [onCreate] можно создать задачу по запросу.
class ExistingTaskPickerDialog extends StatefulWidget {
  final List<Task> tasks;
  final Future<void> Function(String) onSelect;
  final Future<void> Function(String title)? onCreate;
  final Future<void> Function()? onRemove;
  final String? title;
  final String? emptyText;
  final String? errorText;
  final Stream<List<Project>>? projects;

  const ExistingTaskPickerDialog({
    super.key,
    required this.tasks,
    required this.onSelect,
    this.onCreate,
    this.onRemove,
    this.title,
    this.emptyText,
    this.errorText,
    this.projects,
  });

  @override
  State<ExistingTaskPickerDialog> createState() =>
      _ExistingTaskPickerDialogState();
}

class _ExistingTaskPickerDialogState extends State<ExistingTaskPickerDialog> {
  final _search = TextEditingController();
  String _query = '';
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply(Future<void> Function() change) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await change();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Task> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.tasks;
    return widget.tasks
        .where(
          (t) =>
              t.title.toLowerCase().contains(q) ||
              t.description.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Project>>(
    stream: widget.projects,
    builder: (context, snapshot) => _buildDialog(context, {
      for (final project in snapshot.data ?? const <Project>[])
        project.id: project.name,
    }),
  );

  Widget _buildDialog(BuildContext context, Map<String, String> projects) {
    final filtered = _filtered;
    final title = _query.trim();
    final create = widget.onCreate;
    final showCreate = create != null && title.isNotEmpty;
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: context.colors.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.colors.inputBorderGlass),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 540),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: context.colors.taskPickerAccent.withValues(
                              alpha: .12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.link_rounded,
                            color: context.colors.taskPickerAccent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.title ?? context.l10n.taskAttachExisting,
                            style: TextStyle(
                              color: context.colors.onSurface,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).closeButtonTooltip,
                          onPressed: _saving
                              ? null
                              : () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, color: _muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _search,
                      autofocus: true,
                      readOnly: _saving,
                      style: TextStyle(
                        color: context.colors.onSurface,
                        fontSize: 14,
                      ),
                      onChanged: (v) => setState(() {
                        _query = v;
                        _failed = false;
                      }),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: create == null
                            ? context.l10n.taskPickerSearch
                            : context.l10n.taskPickerSearchOrCreate,
                        hintStyle: const TextStyle(color: _muted, fontSize: 13),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: _muted,
                          size: 20,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: MaterialLocalizations.of(
                                  context,
                                ).deleteButtonTooltip,
                                onPressed: _saving
                                    ? null
                                    : () {
                                        _search.clear();
                                        setState(() {
                                          _query = '';
                                          _failed = false;
                                        });
                                      },
                                icon: Icon(
                                  Icons.cancel_rounded,
                                  size: 18,
                                  color: _muted,
                                ),
                              ),
                        filled: true,
                        fillColor: context.colors.inputGlass,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: context.colors.inputBorderGlass,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: context.colors.taskPickerAccent,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    if (_failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          widget.errorText ??
                              context.l10n.taskAttachExistingFailed,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: (constraints.maxHeight - 220).clamp(110.0, 280.0),
                      child: ListView.builder(
                        key: ValueKey(title),
                        padding: EdgeInsets.zero,
                        itemCount: 1 + filtered.length,
                        itemBuilder: (context, index) {
                          if (index > 0) {
                            final task = filtered[index - 1];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _TaskCard(
                                task: task,
                                projectName: projects[task.projectId],
                                onTap: _saving
                                    ? null
                                    : () => _apply(
                                        () => widget.onSelect(task.id),
                                      ),
                              ),
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showCreate) ...[
                                Material(
                                  color: context.colors.taskPickerAccent
                                      .withValues(alpha: .12),
                                  borderRadius: BorderRadius.circular(12),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    visualDensity: const VisualDensity(
                                      vertical: -2,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 2,
                                    ),
                                    leading: Icon(
                                      Icons.add_rounded,
                                      color: context.colors.taskPickerAccent,
                                      size: 20,
                                    ),
                                    title: Text(
                                      context.l10n.taskPickerCreate(title),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.colors.taskPickerAccent,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    trailing: Icon(
                                      Icons.keyboard_return_rounded,
                                      color: context.colors.taskPickerAccent,
                                      size: 20,
                                    ),
                                    onTap: _saving
                                        ? null
                                        : () => _apply(() => create(title)),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  context.l10n.taskPickerLinkExisting,
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (filtered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 24,
                                  ),
                                  child: Text(
                                    widget.emptyText ??
                                        context.l10n.taskNoUnassignedToAttach,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: _muted),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: context.colors.borderGlass),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (widget.onRemove case final remove?)
                          Flexible(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFEF8978),
                                textStyle: TextStyle(fontSize: 13),
                              ),
                              onPressed: _saving ? null : () => _apply(remove),
                              icon: const Icon(
                                Icons.link_off_rounded,
                                size: 19,
                              ),
                              label: Text(context.l10n.taskUnlink),
                            ),
                          )
                        else
                          const Spacer(),
                        const SizedBox(width: 10),
                        Flexible(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: context.colors.onSurface,
                              backgroundColor:
                                  context.colors.surfaceContainerHigh,
                              textStyle: const TextStyle(fontSize: 13),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _saving
                                ? null
                                : () => Navigator.pop(context),
                            child: Text(context.l10n.cancel),
                          ),
                        ),
                      ],
                    ),
                    if (_saving)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: LinearProgressIndicator(
                          color: context.colors.taskPickerAccent,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.projectName,
    required this.onTap,
  });
  final Task task;
  final String? projectName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = task.dueDate ?? task.startsAt;
    final status = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 6, color: task.status.color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            task.status.localizedTitle(context),
            style: TextStyle(
              color: task.status.color,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
    return Material(
      color: const Color(0xFF292626),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.colors.inputBorderGlass),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        visualDensity: const VisualDensity(vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        minLeadingWidth: 4,
        horizontalTitleGap: 10,
        leading: Container(
          width: 4,
          height: 36,
          decoration: BoxDecoration(
            color: task.status.color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        title: LayoutBuilder(
          builder: (context, constraints) {
            final title = Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.colors.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            );
            if (constraints.maxWidth < 270 ||
                MediaQuery.textScalerOf(context).scale(14) > 18) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 5), status],
              );
            }
            return Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 12),
                status,
              ],
            );
          },
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Wrap(
            spacing: 10,
            runSpacing: 5,
            children: [
              if (projectName != null)
                _Metadata(icon: Icons.folder_outlined, text: projectName!),
              if (date != null)
                _Metadata(
                  icon: Icons.calendar_today_outlined,
                  text: DateFormat.MMMd(
                    Localizations.localeOf(context).toLanguageTag(),
                  ).format(date),
                ),
              if (projectName == null &&
                  date == null &&
                  task.description.isNotEmpty)
                Text(
                  task.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
            ],
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Metadata extends StatelessWidget {
  const _Metadata({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: _muted),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ),
    ],
  );
}
