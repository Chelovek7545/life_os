import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart'
    show PulseScreenViewModel;
import 'package:spheres_api/spheres_api.dart';

class AnnualFocusEditor extends StatefulWidget {
  const AnnualFocusEditor({
    super.key,
    required this.year,
    required this.goalIds,
    required this.viewModel,
  });

  final int year;
  final List<String> goalIds;
  final PulseScreenViewModel viewModel;

  @override
  State<AnnualFocusEditor> createState() => _AnnualFocusEditorState();
}

class _AnnualFocusEditorState extends State<AnnualFocusEditor> {
  late List<String> _draft = List.of(widget.goalIds);
  String _query = '';
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _save(List<String> ids) async {
    if (_saving) return;
    if (listEquals(_draft, widget.goalIds)) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await SettingsService.setAnnualFocus(widget.year, ids);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Goal>>(
    stream: widget.viewModel.goalsStream,
    initialData: widget.viewModel.goals,
    builder: (context, goals) => StreamBuilder<List<Sphere>>(
      stream: widget.viewModel.spheresStream,
      initialData: widget.viewModel.spheres,
      builder: (context, spheres) => _buildDialog(goals.data ?? const [], {
        for (final sphere in spheres.data ?? const <Sphere>[])
          sphere.id: sphere.name,
      }),
    ),
  );

  Widget _buildDialog(List<Goal> goals, Map<String, String> sphereNames) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    const limit = SettingsService.annualFocusLimit;
    final goalsById = {for (final goal in goals) goal.id: goal};
    final selected = _draft.where(goalsById.containsKey).toList();
    final available =
        goals.where((goal) {
          final sphere = sphereNames[goal.sphereId] ?? '';
          return !selected.contains(goal.id) &&
              (goal.name.toLowerCase().contains(_query) ||
                  sphere.toLowerCase().contains(_query));
        }).toList()..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text('${l10n.annualFocus} · ${widget.year}'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        content: SizedBox(
          width: 440,
          height: 420,
          child: CustomScrollView(
            slivers: [
              SliverList.list(
                children: [
                  TextField(
                    enabled: !_saving,
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      labelText: l10n.annualFocusSearchGoals,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(l10n.annualFocusSelectionCount(selected.length, limit)),
                  if (_saveFailed)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.annualFocusSaveError,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  for (var index = 0; index < selected.length; index++)
                    _selectedTile(
                      goalsById[selected[index]]!,
                      selected,
                      index,
                      sphereNames,
                    ),
                  if (selected.isNotEmpty) const Divider(),
                  if (goals.isEmpty)
                    ListTile(title: Text(l10n.noGoals))
                  else if (available.isEmpty && _query.isNotEmpty)
                    ListTile(title: Text(l10n.nothingFound)),
                ],
              ),
              SliverList.builder(
                itemCount: available.length,
                itemBuilder: (context, index) {
                  final goal = available[index];
                  final enabled = !_saving && selected.length < limit;
                  return ListTile(
                    enabled: enabled,
                    title: Text(goal.name),
                    subtitle: _sphereLabel(goal, sphereNames),
                    trailing: const Icon(Icons.add),
                    onTap: enabled
                        ? () => setState(() => _draft = [...selected, goal.id])
                        : null,
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : () => _save(selected),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Widget _selectedTile(
    Goal goal,
    List<String> selected,
    int index,
    Map<String, String> sphereNames,
  ) {
    final l10n = context.l10n;
    return ListTile(
      key: ValueKey(goal.id),
      contentPadding: const EdgeInsetsDirectional.only(start: 16),
      title: Text(goal.name),
      subtitle: _sphereLabel(goal, sphereNames),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.annualFocusMoveUp(goal.name),
            onPressed: !_saving && index > 0
                ? () => setState(() {
                    _draft = List.of(selected)
                      ..removeAt(index)
                      ..insert(index - 1, goal.id);
                  })
                : null,
            icon: const Icon(Icons.arrow_upward),
          ),
          IconButton(
            tooltip: l10n.annualFocusRemoveGoal(goal.name),
            onPressed: _saving
                ? null
                : () => setState(
                    () => _draft = List.of(selected)..removeAt(index),
                  ),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget? _sphereLabel(Goal goal, Map<String, String> sphereNames) {
    final sphere = sphereNames[goal.sphereId];
    return sphere == null ? null : Text(sphere);
  }
}
