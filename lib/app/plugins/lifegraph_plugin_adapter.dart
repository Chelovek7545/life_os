import 'package:flutter/foundation.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:graph_api/graph_api.dart';
import 'package:graph_ui/graph_ui.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:notes_api/notes_api.dart';
import 'package:spheres_api/spheres_api.dart';
import 'package:goals_api/goals_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:tasks_api/tasks_api.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_screen.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_folders_form.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_settings_adapter.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/graph_directory_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

LifeGraphPlugin createLifeGraphPlugin({
  required SpheresApi spheres,
  required GoalsQueries goals,
  required ProjectsQueries projects,
  required TaskQueries tasks,
  required GraphPositionsStore positions,
  required CanvasNotesStore notes,
  required GraphContributorRegistry contributors,
  required GraphNodePresentationRegistry presentations,
  required GraphEditorRegistry editors,
  required GraphCommandRegistry commands,
  required PluginUiRegistry ui,
  required Future<void> Function(Task) completeTask,
  required Set<String> dependencies,
  PulseBoardLayoutStore? layoutStore,
  CanvasCatalogStore? canvasStore,
  VaultNotesApi? vault,
  Future<void> Function(GraphStorageTarget)? selectStorageTarget,
  GraphStorageTarget? Function()? currentStorageTarget,
}) => LifeGraphPlugin(
  spheres: spheres,
  goals: goals,
  projects: projects,
  tasks: tasks,
  positions: positions,
  notes: notes,
  contributors: contributors,
  presentations: presentations,
  editors: editors,
  commands: commands,
  ui: ui,
  screenLabel: (context) => context.l10n.navPulse,
  storageSettingsTitle: (context) => context.l10n.graphSettings,
  completeTask: completeTask,
  vault: vault,
  dependencies: dependencies,
  canvasStore: canvasStore,
  storageSettings: AppGraphStorageSettings(),
  storageSettingsBuilder: (context, isActive) => GraphFoldersForm(
    initial: SettingsService.graphFolders.value,
    initialTarget:
        currentStorageTarget?.call() ??
        SettingsService.graphStorageTarget.value,
    vaultPath: SettingsService.obsidianVaultPath.value,
    pickDirectory: () => pickGraphDirectory(
      confirmLabel: context.l10n.choose,
      languageCode: context.l10n.localeName,
    ),
    pickSharedFolder: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? () => AndroidGraphFiles.pickFolder(
            languageCode: context.l10n.localeName,
          )
        : null,
    localAppDirectory:
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? () async =>
              p.join((await getApplicationDocumentsDirectory()).path, 'Pulse')
        : null,
    saveTarget: selectStorageTarget == null
        ? null
        : (target) async {
            if (!isActive()) throw StateError('Настройки графа уже закрыты.');
            await selectStorageTarget(target);
            if (!isActive()) throw StateError('Настройки графа уже закрыты.');
            await SettingsService.setGraphStorageTarget(target);
          },
    listFolders: () async => vault is CanvasStorageFoldersApi
        ? (vault as CanvasStorageFoldersApi).listFolders()
        : [],
    save: (value) async {
      if (!isActive()) throw StateError('Настройки графа уже закрыты.');
      var folders = value;
      if (vault is CanvasStorageFoldersApi) {
        final storage = vault as CanvasStorageFoldersApi;
        await storage.configureFolders(value);
        folders = storage.folders;
      }
      if (!isActive()) throw StateError('Настройки графа уже закрыты.');
      await SettingsService.setGraphFolders(folders);
    },
  ),
  screen: (_, model, registry, openTask, completeTask) => PulseScreen(
    viewModel: model,
    registry: registry,
    onOpenTask: openTask,
    onCompleteTask: completeTask,
    layoutStore: layoutStore,
  ),
);
