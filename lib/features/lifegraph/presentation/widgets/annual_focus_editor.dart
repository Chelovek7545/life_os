import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:goals_api/goals_api.dart';
import 'package:life_os/core/theme/app_spacing.dart';
import 'package:life_os/core/ui/pulse_style.dart';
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
  static const _backgroundColor = Color(0xFF101010);
  static const _cardColor = Color(0xFF262222);
  static const _selectedColor = Color(0xFF3B261E);
  static const _borderColor = Color(0xFF80716A);
  static const _textColor = Color(0xFFFFF8F4);
  static const _secondaryColor = Color(0xFFE4D9D3);

  late List<String> _draft = List.of(widget.goalIds);
  final _searchController = TextEditingController();
  String _query = '';
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
      child: Dialog(
        backgroundColor: _backgroundColor,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: SizedBox(
          width: 600,
          height: 680,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Keep the entire form reachable with a keyboard, a short window
              // or large text. At regular sizes the search stays in place.
              final compact =
                  constraints.maxHeight < 520 ||
                  MediaQuery.textScalerOf(context).scale(14) > 21;
              final header = _header();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact) header,
                  Expanded(
                    child: CustomScrollView(
                      key: const ValueKey('annualFocus.scroll'),
                      slivers: [
                        if (compact) SliverToBoxAdapter(child: header),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList.list(
                            children: [
                              _sectionHeading(
                                l10n.annualFocusPriorities,
                                trailing: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    l10n.annualFocusSelectionCount(
                                      selected.length,
                                      limit,
                                    ),
                                    style: PulseStyle.controlText.copyWith(
                                      color: PulseStyle.accent,
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  spacing: 4,
                                  children: [
                                    for (var index = 0; index < limit; index++)
                                      Expanded(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: index < selected.length
                                                ? PulseStyle.accent
                                                : _borderColor,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                          child: const SizedBox(height: 3),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (selected.isEmpty)
                                _message(
                                  Icons.track_changes_rounded,
                                  l10n.annualFocusSelectionHint(limit),
                                ),
                              for (
                                var index = 0;
                                index < selected.length;
                                index++
                              )
                                _selectedTile(
                                  goalsById[selected[index]]!,
                                  selected,
                                  index,
                                  sphereNames,
                                ),
                              const SizedBox(height: AppSpacing.md),
                              _sectionHeading(
                                l10n.annualFocusAvailableGoals,
                                trailing: Text(
                                  '${available.length}',
                                  style: PulseStyle.controlText.copyWith(
                                    color: _secondaryColor,
                                  ),
                                ),
                              ),
                              if (goals.isEmpty)
                                _message(Icons.flag_outlined, l10n.noGoals)
                              else if (available.isEmpty && _query.isNotEmpty)
                                _message(
                                  Icons.search_off_rounded,
                                  l10n.nothingFound,
                                )
                              else if (available.isEmpty)
                                _message(
                                  Icons.check_circle_outline_rounded,
                                  l10n.annualFocusAllSelected,
                                ),
                            ],
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                          sliver: SliverList.builder(
                            itemCount: available.length,
                            itemBuilder: (context, index) {
                              final goal = available[index];
                              final enabled =
                                  !_saving && selected.length < limit;
                              return _goalTile(
                                goal: goal,
                                sphereNames: sphereNames,
                                enabled: enabled,
                                leading: const Icon(
                                  Icons.flag_outlined,
                                  size: 20,
                                  color: _secondaryColor,
                                ),
                                trailing: Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 22,
                                  color: enabled
                                      ? PulseStyle.accent
                                      : _borderColor,
                                ),
                                onTap: enabled
                                    ? () => setState(
                                        () => _draft = [...selected, goal.id],
                                      )
                                    : null,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_saveFailed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.annualFocusSaveError,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  const Divider(height: 1, color: _borderColor),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: 8,
                      overflowSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            foregroundColor: _secondaryColor,
                            textStyle: PulseStyle.controlText,
                            minimumSize: const Size(88, 44),
                          ),
                          child: Text(l10n.cancel),
                        ),
                        FilledButton.icon(
                          onPressed: _saving ? null : () => _save(selected),
                          style: FilledButton.styleFrom(
                            backgroundColor: PulseStyle.orange,
                            foregroundColor: _backgroundColor,
                            textStyle: PulseStyle.controlText.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            minimumSize: const Size(140, 44),
                          ),
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _backgroundColor,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 18),
                          label: Text(l10n.save),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final l10n = context.l10n;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _borderColor),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.track_changes_rounded,
                  color: PulseStyle.accent,
                  size: 24,
                ),
              ),
              Expanded(
                child: Semantics(
                  namesRoute: true,
                  header: true,
                  child: Text(
                    l10n.annualFocus,
                    style: PulseStyle.heading.copyWith(color: _textColor),
                  ),
                ),
              ),
              Text(
                '${widget.year}',
                style: PulseStyle.heading.copyWith(color: PulseStyle.accent),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            enabled: !_saving,
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            style: PulseStyle.controlText.copyWith(color: _textColor),
            decoration: InputDecoration(
              hintText: l10n.annualFocusSearchGoals,
              hintStyle: PulseStyle.controlText.copyWith(
                color: _secondaryColor,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              prefixIconColor: _secondaryColor,
              suffixIconColor: _secondaryColor,
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: l10n.clearSearch,
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _searchController.clear();
                              _query = '';
                            }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
              filled: true,
              fillColor: _cardColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(
                  color: PulseStyle.accent,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title, {required Widget trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        Text(
          title,
          style: PulseStyle.controlText.copyWith(
            color: _textColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing,
      ],
    ),
  );

  Widget _message(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      spacing: 12,
      children: [
        Icon(icon, size: 22, color: _secondaryColor),
        Expanded(
          child: Text(
            text,
            style: PulseStyle.controlText.copyWith(
              color: _secondaryColor,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _selectedTile(
    Goal goal,
    List<String> selected,
    int index,
    Map<String, String> sphereNames,
  ) {
    final l10n = context.l10n;
    return _goalTile(
      goal: goal,
      sphereNames: sphereNames,
      selected: true,
      enabled: !_saving,
      leading: Text(
        '${index + 1}'.padLeft(2, '0'),
        style: PulseStyle.controlText.copyWith(
          color: PulseStyle.accent,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: l10n.annualFocusMoveUp(goal.name),
            onPressed: !_saving && index > 0
                ? () => setState(() {
                    _draft = List.of(selected)
                      ..removeAt(index)
                      ..insert(index - 1, goal.id);
                  })
                : null,
            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: l10n.annualFocusRemoveGoal(goal.name),
            onPressed: _saving
                ? null
                : () => setState(
                    () => _draft = List.of(selected)..removeAt(index),
                  ),
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _goalTile({
    required Goal goal,
    required Map<String, String> sphereNames,
    required Widget leading,
    required Widget trailing,
    required bool enabled,
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final sphere = sphereNames[goal.sphereId];
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 21;
    final actionsBelow = selected && largeText;
    final subtitle = sphere == null
        ? null
        : Text(
            sphere,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PulseStyle.controlText.copyWith(
              color: _secondaryColor,
              fontSize: 12,
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? _selectedColor : _cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? PulseStyle.accent : _borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey(goal.id),
          enabled: enabled,
          onTap: onTap,
          contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 8),
          minLeadingWidth: selected
              ? MediaQuery.textScalerOf(context).scale(24)
              : 24,
          horizontalTitleGap: 10,
          leading: SizedBox(
            width: selected ? MediaQuery.textScalerOf(context).scale(24) : 24,
            child: Center(child: leading),
          ),
          title: Text(
            goal.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PulseStyle.controlText.copyWith(
              color: enabled ? _textColor : _secondaryColor,
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          subtitle: actionsBelow
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ?subtitle,
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: trailing,
                    ),
                  ],
                )
              : subtitle,
          trailing: actionsBelow ? null : trailing,
          iconColor: _secondaryColor,
        ),
      ),
    );
  }
}
