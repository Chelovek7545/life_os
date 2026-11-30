import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:graph_canvas/graph_canvas.dart';
import 'package:graph_ui/graph_ui.dart';

import 'app_localizations.dart';

class AppGraphUiDelegate extends LocalizationsDelegate<GraphUiLabels> {
  const AppGraphUiDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<GraphUiLabels> load(Locale locale) {
    final strings = lookupAppLocalizations(locale);
    return SynchronousFuture(
      GraphUiLabels(
        text: (label, value) => switch (label) {
          GraphUiLabel.cancel => strings.cancel,
          GraphUiLabel.close => strings.close,
          GraphUiLabel.edit => strings.layoutEdit,
          GraphUiLabel.delete => strings.delete,
          GraphUiLabel.save => strings.save,
          GraphUiLabel.create => strings.create,
          GraphUiLabel.addChild => strings.graphAddChild,
          GraphUiLabel.actionMenu => strings.graphNodeActions,
          GraphUiLabel.unavailable => strings.graphActionUnavailable,
          GraphUiLabel.unavailableHelp => strings.graphActionUnavailableHelp,
          GraphUiLabel.deleteTitle => strings.graphDeleteNodeTitle,
          GraphUiLabel.deleteHelp => strings.graphDeleteNodeHelp(value),
          GraphUiLabel.deleteError => strings.graphDeleteNodeError,
          GraphUiLabel.deleteSubtree => strings.deleteSubtree,
          GraphUiLabel.keepChildren => strings.keepChildren,
          GraphUiLabel.legacyDeleteTitle => strings.graphLegacyDeleteTitle,
          GraphUiLabel.legacyDeleteHelp => strings.graphLegacyDeleteHelp(value),
          GraphUiLabel.keepInvisible => strings.graphKeepInvisible,
          GraphUiLabel.actionError => strings.graphActionError,
          GraphUiLabel.nameRequired => strings.graphNameRequired,
          GraphUiLabel.invalidColor => strings.graphInvalidColor,
          GraphUiLabel.createError => strings.graphCreateNodeError,
          GraphUiLabel.name => strings.name,
          GraphUiLabel.description => strings.taskDescription,
          GraphUiLabel.color => strings.habitColor,
          GraphUiLabel.hexColor => strings.graphHexColor,
          GraphUiLabel.namedColor => strings.graphNamedColor(value),
          GraphUiLabel.disconnect => strings.graphDisconnectNode,
          GraphUiLabel.dragLink => strings.graphDragLink,
          GraphUiLabel.addOrLink => strings.graphAddOrLink,
          GraphUiLabel.expand => strings.expandBranch,
          GraphUiLabel.collapse => strings.collapseBranch,
        },
        nodeText: (kind, label) => switch ((kind, label)) {
          ('sphere', GraphNodeText.label) => strings.graphSphere.toUpperCase(),
          ('goal', GraphNodeText.label) => strings.graphGoal.toUpperCase(),
          ('project', GraphNodeText.label) =>
            strings.graphProject.toUpperCase(),
          ('task', GraphNodeText.label) => strings.graphTask.toUpperCase(),
          ('subTask', GraphNodeText.label) =>
            strings.graphSubtask.toUpperCase(),
          ('sphere', GraphNodeText.editTitle) => strings.editSphere,
          ('goal', GraphNodeText.editTitle) => strings.editGoal,
          ('project', GraphNodeText.editTitle) => strings.editProject,
          ('task', GraphNodeText.editTitle) => strings.editTask,
          ('subTask', GraphNodeText.editTitle) => strings.editSubtask,
          ('sphere', GraphNodeText.createTitle) => strings.createSphere,
          ('goal', GraphNodeText.createTitle) => strings.addGoal,
          ('project', GraphNodeText.createTitle) => strings.addProject,
          ('task', GraphNodeText.createTitle) => strings.addGraphTask,
          ('subTask', GraphNodeText.createTitle) => strings.addSubtask,
          _ => null,
        },
        childAction: (id) => switch (id) {
          'tasks.create' => strings.newGraphTaskOption,
          'tasks.createSubtask' => strings.newSubtaskOption,
          'tasks.attach' || 'tasks.attachSubtask' => strings.existingTaskOption,
          'projects.create' => strings.newProjectOption,
          'projects.createChild' => strings.newChildProjectOption,
          'goals.create' => strings.newGoalOption,
          _ => null,
        },
      ),
    );
  }

  @override
  bool shouldReload(AppGraphUiDelegate old) => false;
}

class AppGraphCanvasDelegate extends LocalizationsDelegate<GraphCanvasLabels> {
  const AppGraphCanvasDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<GraphCanvasLabels> load(Locale locale) {
    final strings = lookupAppLocalizations(locale);
    return SynchronousFuture(
      GraphCanvasLabels(
        (label, count) => switch (label) {
          GraphCanvasLabel.group => strings.graphGroup,
          GraphCanvasLabel.name => strings.name,
          GraphCanvasLabel.expand => strings.expandBranch,
          GraphCanvasLabel.collapse => strings.collapseBranch,
          GraphCanvasLabel.notePlaceholder => strings.graphNotePlaceholder,
          GraphCanvasLabel.selected => strings.graphSelectedCount(count),
          GraphCanvasLabel.pan => strings.graphPan,
          GraphCanvasLabel.select => strings.graphBoxSelectionHint,
          GraphCanvasLabel.zoomIn => strings.zoomIn,
          GraphCanvasLabel.zoomOut => strings.zoomOut,
          GraphCanvasLabel.fit => strings.graphFit,
          GraphCanvasLabel.addNote => strings.addGraphNote,
          GraphCanvasLabel.nameRequired => strings.graphNoteNameRequired,
        },
      ),
    );
  }

  @override
  bool shouldReload(AppGraphCanvasDelegate old) => false;
}
