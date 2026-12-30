import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/l10n/l10n.dart';

enum ProjectResourceSort { updated, name, type }

class ProjectResourceViewController extends ChangeNotifier {
  bool _grid = true;
  ProjectResourceSort _sort = ProjectResourceSort.updated;
  bool get grid => _grid;
  ProjectResourceSort get sort => _sort;

  void toggleView() {
    _grid = !_grid;
    notifyListeners();
  }

  void setSort(ProjectResourceSort value) {
    if (_sort == value) return;
    _sort = value;
    notifyListeners();
  }
}

class ProjectResourceViewScope
    extends InheritedNotifier<ProjectResourceViewController> {
  const ProjectResourceViewScope({
    super.key,
    required ProjectResourceViewController controller,
    required super.child,
  }) : super(notifier: controller);

  static ProjectResourceViewController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ProjectResourceViewScope>()
      ?.notifier;
}

class ProjectResourceViewControls extends StatelessWidget {
  const ProjectResourceViewControls({
    super.key,
    required this.controller,
    this.size = 44,
  });
  final ProjectResourceViewController controller;
  final double size;

  String _sortLabel(BuildContext context, ProjectResourceSort sort) =>
      switch (sort) {
        ProjectResourceSort.updated => context.l10n.resourceSortUpdated,
        ProjectResourceSort.name => context.l10n.resourceSortName,
        ProjectResourceSort.type => context.l10n.resourceSortType,
      };

  Widget _square(Widget child, {bool active = false}) => Builder(
    builder: (context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: active
            ? context.colors.primary.withValues(alpha: .10)
            : context.colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? context.colors.primary.withValues(alpha: .24)
              : context.colors.inputBorderGlass,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _square(
          PopupMenuButton<ProjectResourceSort>(
            key: const ValueKey('resources.view.sort'),
            tooltip: context.l10n.resourceSort,
            onSelected: controller.setSort,
            color: context.colors.surfaceContainer,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.colors.borderGlass),
            ),
            itemBuilder: (_) => [
              for (final sort in ProjectResourceSort.values)
                PopupMenuItem(
                  value: sort,
                  child: Semantics(
                    selected: controller.sort == sort,
                    child: Row(
                      children: [
                        Icon(
                          controller.sort == sort
                              ? Icons.check
                              : switch (sort) {
                                  ProjectResourceSort.updated => Icons.update,
                                  ProjectResourceSort.name =>
                                    Icons.sort_by_alpha,
                                  ProjectResourceSort.type =>
                                    Icons.category_outlined,
                                },
                          size: 18,
                          color: controller.sort == sort
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            _sortLabel(context, sort),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.sort,
              size: 20,
              color: controller.sort == ProjectResourceSort.updated
                  ? context.colors.onSurfaceVariant
                  : context.colors.primary,
            ),
          ),
          active: controller.sort != ProjectResourceSort.updated,
        ),
        SizedBox(width: size < 44 ? 4 : 8),
        _square(
          IconButton(
            key: const ValueKey('resources.view.mode'),
            tooltip: controller.grid
                ? context.l10n.resourceListView
                : context.l10n.resourceGridView,
            onPressed: controller.toggleView,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: Icon(
              controller.grid
                  ? Icons.grid_view_outlined
                  : Icons.format_list_bulleted,
              size: 20,
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}
