import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

import 'note_widget.dart';

/// Commit synchronously against the source snapshot. Keep the dialog and its
/// inputs open if the edit would break a formula or exceed the block size.
typedef CommitWidgetEdit = String? Function(WidgetEdit edit);

class WidgetInputField extends StatelessWidget {
  const WidgetInputField({
    super.key,
    required this.input,
    required this.commit,
  });
  final NoteInput input;
  final CommitWidgetEdit? commit;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: commit == null
        ? null
        : () => _showFields(
            context,
            title: input.field.label,
            fields: [input.field],
            initial: {input.field.name: input.value},
            commit: commit!,
            change: (row) => input.edit(row[input.field.name]!),
          ),
    child: InputDecorator(
      isEmpty: false,
      decoration: InputDecoration(
        enabled: commit != null,
        labelText: input.field.label,
        border: const OutlineInputBorder(),
        suffixIcon: commit == null
            ? null
            : const Icon(Icons.edit_outlined, size: 18),
      ),
      child: Text(
        input.value.toString(),
        style: context.typography.bodyMd.copyWith(
          color: context.colors.onSurface,
        ),
      ),
    ),
  );
}

class WidgetFormButton extends StatelessWidget {
  const WidgetFormButton({super.key, required this.form, required this.commit});
  final NoteForm form;
  final CommitWidgetEdit? commit;

  @override
  Widget build(BuildContext context) {
    final collection = form.collection;
    final full = collection.items.length >= NoteCollection.maxItems;
    return FilledButton.icon(
      icon: const Icon(Icons.add, size: 18),
      onPressed: commit == null || full
          ? null
          : () => _showFields(
              context,
              title: form.label,
              fields: collection.fields,
              commit: commit!,
              change: (row) => collection.change(record: row),
            ),
      label: Text(full ? context.l10n.noteWidgetFull : form.label),
    );
  }
}

class WidgetRecordList extends StatefulWidget {
  const WidgetRecordList({super.key, required this.view, required this.commit});
  final NoteView view;
  NoteCollection get collection => view.collection;
  final CommitWidgetEdit? commit;

  @override
  State<WidgetRecordList> createState() => _WidgetRecordListState();
}

class _WidgetRecordListState extends State<WidgetRecordList> {
  int _shown = 5;
  final _search = TextEditingController();
  NoteSort? _sort;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(WidgetRecordList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.collection.name != oldWidget.collection.name) {
      _search.clear();
      _sort = null;
      _shown = 5;
    }
    if (!widget.collection.fields.any((f) => f.name == _sort?.field)) {
      _sort = null;
    }
  }

  Widget _tools(BuildContext context) {
    final labels = context.l10n;
    final sort = _sort ?? widget.view.sort;
    void choose(NoteSort? next) => setState(() {
      _sort = next;
      _shown = 5;
    });
    final field = widget.collection.fields
        .where((f) => f.name == sort?.field)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: ValueKey('widget-search-${widget.collection.name}'),
                controller: _search,
                decoration: InputDecoration(
                  hintText: labels.noteWidgetSearch,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: labels.clearSearch,
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _search.clear();
                            _shown = 5;
                          }),
                        ),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() => _shown = 5),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: labels.noteWidgetSort,
              icon: const Icon(Icons.sort),
              initialValue: _sort?.field ?? '',
              onSelected: (name) => choose(
                name.isEmpty ? null : (field: name, descending: false),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: '',
                  child: Text(labels.noteWidgetDefaultOrder),
                ),
                for (final f in widget.collection.fields)
                  PopupMenuItem(value: f.name, child: Text(f.label)),
              ],
            ),
          ],
        ),
        if (sort != null && field != null)
          TextButton.icon(
            onPressed: () =>
                choose((field: sort.field, descending: !sort.descending)),
            icon: Icon(
              sort.descending ? Icons.arrow_downward : Icons.arrow_upward,
              size: 16,
            ),
            label: Text(
              '${field.label} · ${sort.descending ? labels.noteWidgetDesc : labels.noteWidgetAsc}',
            ),
          ),
      ],
    );
  }

  Future<void> _delete(int index) async {
    final collection = widget.collection;
    final commit = widget.commit!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.l10n.noteWidgetDeleteEntry),
        content: _summary(collection, collection.items[index]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final error = commit(collection.change(index: index));
    if (error != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Widget _summary(NoteCollection collection, NoteRecord row) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      for (final field in collection.fields)
        if (row[field.name] != '')
          if (field.type == NoteFieldType.checkbox)
            Row(
              children: [
                Icon(
                  row[field.name] == true
                      ? Icons.check_box_outlined
                      : Icons.check_box_outline_blank,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(field.label)),
              ],
            )
          else
            Text(
              '${field.label} · ${row[field.name]}',
              style: field == collection.fields.first
                  ? context.typography.bodyMd.copyWith(
                      fontWeight: FontWeight.w600,
                    )
                  : context.typography.bodySm,
            ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final table = widget.collection;
    final rows = table.items;
    if (rows.isEmpty && _search.text.isEmpty) {
      return Text(
        context.l10n.noteWidgetNoEntries,
        style: context.typography.bodySm,
      );
    }
    final indices = widget.view.rows(query: _search.text, overrideSort: _sort);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.view.indices.length > 1 ||
            _search.text.isNotEmpty ||
            _sort != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _tools(context),
          ),
        if (indices.isEmpty) Text(context.l10n.noteWidgetNoMatches),
        for (final index in indices.take(_shown))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.colors.borderGlass),
              ),
            ),
            child: Row(
              children: [
                Expanded(child: _summary(table, rows[index])),
                if (widget.commit != null) ...[
                  IconButton(
                    tooltip: context.l10n.edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _showFields(
                      context,
                      title: context.l10n.edit,
                      fields: table.fields,
                      initial: rows[index],
                      commit: widget.commit!,
                      change: (row) => table.change(index: index, record: row),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.delete,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => _delete(index),
                  ),
                ],
              ],
            ),
          ),
        if (indices.length > _shown)
          TextButton(
            onPressed: () => setState(() => _shown += 5),
            child: Text(context.l10n.noteWidgetMore),
          ),
      ],
    );
  }
}

Future<void> _showFields(
  BuildContext context, {
  required String title,
  required List<NoteField> fields,
  required CommitWidgetEdit commit,
  required WidgetEdit? Function(NoteRecord) change,
  NoteRecord initial = const {},
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (dialogContext) => _RecordDialog(
    title: title,
    fields: fields,
    initial: initial,
    submit: (row) {
      if (!context.mounted) return dialogContext.l10n.noteWidgetStale;
      final edit = change(row);
      return edit == null ? null : commit(edit);
    },
  ),
);

class _RecordDialog extends StatefulWidget {
  const _RecordDialog({
    required this.title,
    required this.fields,
    required this.initial,
    required this.submit,
  });
  final String title;
  final List<NoteField> fields;
  final NoteRecord initial;
  final String? Function(NoteRecord) submit;

  @override
  State<_RecordDialog> createState() => _RecordDialogState();
}

class _RecordDialogState extends State<_RecordDialog> {
  final _key = GlobalKey<FormState>();
  late final _values = <String, Object>{
    for (final field in widget.fields)
      if (field.type == NoteFieldType.checkbox) field.name: false,
    ...widget.initial,
  };
  late final _controllers = {
    for (final f in widget.fields)
      if (f.type != NoteFieldType.select && f.type != NoteFieldType.checkbox)
        f.name: TextEditingController(text: _values[f.name]?.toString() ?? ''),
  };
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final form = _key.currentState!;
    if (!form.validate()) return;
    form.save();
    try {
      final error = widget.submit(_values);
      if (error != null) {
        setState(() => _error = error);
        return;
      }
      Navigator.pop(context);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _date(TextEditingController controller) async {
    final current = DateTime.tryParse(controller.text);
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      initialDate: current != null && current.year >= 1 && current.year <= 9999
          ? current
          : DateTime.now(),
    );
    if (mounted && date != null) {
      controller.text = date.toIso8601String().substring(0, 10);
    }
  }

  Object? _parse(NoteField field, String raw) {
    final value = raw.trim();
    return switch (field.type) {
      NoteFieldType.integer => int.tryParse(value, radix: 10),
      NoteFieldType.number =>
        RegExp(
              r'^[+-]?(?:\d+[.,]?\d*|[.,]\d+)(?:[eE][+-]?\d+)?$',
            ).hasMatch(value)
            ? num.tryParse(value.replaceAll(',', '.'))
            : null,
      _ => value,
    };
  }

  String? _validate(NoteField field, String raw) {
    final labels = context.l10n;
    if (raw.trim().isEmpty && field.required) return labels.noteWidgetRequired;
    final value = _parse(field, raw);
    if (field.accepts(value)) return null;
    if (value is num && value.isFinite) return '${field.min} … ${field.max}';
    return switch (field.type) {
      NoteFieldType.date => labels.noteWidgetDate,
      NoteFieldType.integer => labels.noteWidgetInteger,
      NoteFieldType.text => '≤ 240',
      _ => labels.noteWidgetNumber,
    };
  }

  Widget _field(NoteField field) {
    final name = field.name;
    final key = ValueKey('widget-field-$name');
    final decoration = InputDecoration(
      labelText: field.label,
      border: const OutlineInputBorder(),
    );
    if (field.type == NoteFieldType.select) {
      return DropdownButtonFormField<String>(
        key: key,
        decoration: decoration,
        isExpanded: true,
        initialValue: _values[name] as String?,
        items: [
          for (final option in field.options)
            DropdownMenuItem(
              value: option,
              child: Text(option, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) {
          if (value != null) _values[name] = value;
        },
        validator: (value) =>
            value == null ? context.l10n.noteWidgetRequired : null,
      );
    }
    if (field.type == NoteFieldType.checkbox) {
      return CheckboxListTile(
        key: key,
        title: Text(field.label),
        contentPadding: EdgeInsets.zero,
        value: (_values[name] ?? false) as bool,
        onChanged: (value) => setState(() => _values[name] = value ?? false),
      );
    }
    final controller = _controllers[name]!;
    final date = field.type == NoteFieldType.date;
    final number =
        field.type == NoteFieldType.number ||
        field.type == NoteFieldType.integer;
    return TextFormField(
      key: key,
      controller: controller,
      autofocus: field == widget.fields.first,
      maxLength: field.type == NoteFieldType.text ? 240 : null,
      keyboardType: number
          ? TextInputType.numberWithOptions(
              signed: field.min < 0,
              decimal: field.type == NoteFieldType.number,
            )
          : date
          ? TextInputType.datetime
          : TextInputType.text,
      decoration: decoration.copyWith(
        counterText: '',
        hintText: date ? 'YYYY-MM-DD' : null,
        suffixIcon: date
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).datePickerHelpText,
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: () => _date(controller),
              )
            : null,
      ),
      textInputAction: field == widget.fields.last
          ? TextInputAction.done
          : TextInputAction.next,
      onFieldSubmitted: field == widget.fields.last ? (_) => _save() : null,
      validator: (text) => _validate(field, text ?? ''),
      onSaved: (text) => _values[name] = _parse(field, text!)!,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    title: Text(widget.title),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            for (final field in widget.fields) _field(field),
            if (_error case final message?)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(context.l10n.apply)),
    ],
  );
}
