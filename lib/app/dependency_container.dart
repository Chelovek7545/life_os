import 'package:graph_api/graph_api.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart'
    show WidgetsBinding, basicLocaleListResolution;
import 'package:sync_plugin/sync_logic.dart';
import 'package:sync_plugin/sync_native.dart';
import 'package:life_os/features/sync/data/secure_sync_secrets.dart';
import 'package:life_os/features/sync/data/sync_device_name.dart';
import 'package:life_os/features/sync/data/sync_network_settings.dart';
import 'plugins/sync_plugin_adapter.dart';
import 'package:life_os/features/sync/data/drift_sync_store.dart';
import 'package:life_os/features/sync/data/drift_conflict_sessions.dart';
import 'package:life_os/features/sync/data/sync_markdown_files.dart';
import 'package:life_os/features/sync/data/sync_link_files.dart';
import 'package:life_os/features/sync/data/sync_canvas_boards.dart';
import 'package:life_os/features/sync/data/sync_project_resources.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:agent_bridge/agent_bridge.dart';
import 'package:agent_bridge/local_assistant.dart';
import 'plugins/assistant_plugin_adapter.dart';
import 'package:graph_ui/graph_ui.dart';
import 'plugins/spheres_plugin_adapter.dart';
import 'plugins/goals_plugin_adapter.dart';
import 'package:spheres_plugin/spheres_plugin.dart';
import 'package:goals_plugin/goals_plugin.dart';
import 'plugins/application_ui_modules.dart';
import 'plugins/projects_plugin_adapter.dart';
import 'plugins/habits_plugin_adapter.dart';
import 'plugins/tasks_plugin_adapter.dart';
import 'plugins/lifegraph_plugin_adapter.dart';
import 'plugins/resources_plugin_adapter.dart';
import 'plugins/workspace_plugin_adapter.dart';
import 'package:lifegraph_plugin/lifegraph_plugin.dart';
import 'package:resources_plugin/resources_plugin.dart';
import 'package:tasks_plugin/tasks_plugin.dart';
import 'package:habits_plugin/habits_plugin.dart';
import 'package:projects_plugin/projects_plugin.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'plugins/telegram_ui.dart';
import 'plugins/obsidian_ui.dart';
import 'package:life_os/features/settings/vault_settings_adapter.dart';
import 'package:life_os/features/lifegraph/data/drift_graph_deletion.dart';
import 'dart:async';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:telegram_plugin/telegram_plugin.dart' show LocalBotService;
import 'package:life_os/features/settings/telegram_settings_adapter.dart';
import 'package:life_os/core/database/database.dart';
import 'package:life_os/core/database/database_storage.dart';
import 'package:life_os/core/database/pulse_archive.dart';
import 'dart:io' show Directory, File;
import 'package:life_os/features/settings/database_storage_settings.dart';
import 'package:life_os/features/settings/database_backup_settings.dart';
import 'package:life_os/features/tasks/data/telegram_task_queries.dart';
import 'package:life_os/features/lifegraph/data/graph_positions_repository.dart';
import 'package:life_os/features/lifegraph/data/graph_notes_repository.dart';
import 'package:life_os/features/lifegraph/data/graph_storage_repository.dart';
import 'package:life_os/features/resources/data/resource_links_store.dart';
import 'package:life_os/features/resources/data/project_resources_repository.dart';
import 'package:life_os/features/lifegraph/presentation/widgets/canvases_panel.dart'
    show openCanvasBoard;
import 'package:life_os/features/lifegraph/data/canvas_graph_data.dart';
import 'package:life_os/features/lifegraph/data/memory_canvas_catalog.dart';
import 'package:life_os/features/lifegraph/data/graph_preferences_migration.dart';
import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:life_os/features/sync/data/sync_pulse_layouts.dart';
import 'package:life_os/features/sync/data/sync_annual_focus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/features/settings/welcome_screen.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/features/projects/data/projects_dao.dart';
import 'package:life_os/features/projects/data/projects_repository.dart';
import 'package:life_os/features/spheres/data/spheres_dao.dart';
import 'package:life_os/features/spheres/data/spheres_repository.dart';
import 'package:life_os/features/goals/data/goals_dao.dart';
import 'package:life_os/features/goals/data/goals_repository.dart';
import 'package:life_os/features/habits/data/habits_dao.dart';
import 'package:life_os/features/habits/data/habits_repository.dart';
import 'package:life_os/features/tasks/data/tasks_dao.dart';
import 'package:life_os/features/tasks/data/tasks_repository.dart';
import 'package:life_os/features/tasks/data/work_logs_dao.dart';
import 'package:life_os/features/tasks/data/work_logs_repository.dart';

class DependencyContainer {
  DependencyContainer({
    AppDatabase? database,
    DatabaseStorage? databaseStorage,
    Future<String> Function()? defaultGraphRoot,
    this.legacyGraphPreferences,
    this.experimentalSyncDatasetId,
    this.enableSync = const bool.fromEnvironment(
      'ENABLE_SYNC',
      defaultValue: true,
    ),
    SyncSecretStore? syncSecrets,
    LanSyncOptions syncOptions = const LanSyncOptions(),
    this.enableTelegram = const bool.fromEnvironment(
      'ENABLE_TELEGRAM',
      defaultValue: false,
    ),
    this.enableObsidian = const bool.fromEnvironment(
      'ENABLE_OBSIDIAN',
      defaultValue: true,
    ),
    this.enableMcp = const bool.fromEnvironment(
      'ENABLE_MCP',
      defaultValue: false,
    ),
    this.enableAssistant = const bool.fromEnvironment(
      'ENABLE_ASSISTANT',
      defaultValue: false,
    ),
    AssistantBackendFactory? assistantBackendFactory,
    McpServerOptions? mcpOptions,
    Iterable<AppPlugin> additionalPlugins = const [],
    Iterable<GraphModule> graphModules = const [],
    Iterable<UiModuleSpec> uiModules = const [],
  }) : database = database ?? databaseStorage?.open() ?? AppDatabase() {
    final resolveGraphRoot = kIsWeb
        ? null
        : defaultGraphRoot ??
              (database == null
                  ? () async => p.join(
                      (await getApplicationDocumentsDirectory()).path,
                      'Pulse',
                    )
                  : null);
    final extraGraphModules = List<GraphModule>.of(graphModules);
    // Enrollment is persistent: omitting the bootstrap option on restart must
    // not silently disable the journal of an already enrolled database.
    taskSyncStore = DriftSyncStore(this.database);
    tasksDAO = TasksDao(this.database, journal: taskSyncStore);
    projectsDao = ProjectsDao(this.database, journal: taskSyncStore);
    spheresDao = SpheresDao(this.database, journal: taskSyncStore);
    goalsDao = GoalsDao(this.database, journal: taskSyncStore);
    habitsDao = HabitsDao(this.database, capture: taskSyncStore.trackHabit);
    workLogsDao = WorkLogsDao(this.database, journal: taskSyncStore);
    tasksRepository = TasksRepository(tasksDAO);
    mcpPlugin = enableMcp
        ? McpServerPlugin(
            tasks: tasksRepository,
            completion: tasksRepository,
            options: mcpOptions,
          )
        : null;
    projectsRepository = ProjectsRepository(projectsDao);
    spheresRepository = SpheresRepository(spheresDao);
    goalsRepository = GoalsRepository(goalsDao);
    habitsRepository = HabitsRepository(habitsDao);
    workLogsRepository = WorkLogsRepository(workLogsDao);
    final graphFiles =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidGraphFiles(
            languageCode: () =>
                (SettingsService.locale.value ??
                        basicLocaleListResolution(
                          WidgetsBinding.instance.platformDispatcher.locales,
                          AppLocalizations.supportedLocales,
                        ))
                    .languageCode,
          )
        : const LocalVaultFiles();
    obsidianRepository = enableObsidian
        ? ObsidianVault(files: graphFiles)
        : null;
    ui = PluginUiRegistry();
    navigation = PluginNavigationController(ui);
    graphStorageRepository = GraphStorageRepository(
      target: SettingsService.graphStorageTarget,
      vaultFolders: SettingsService.graphFolders,
      obsidian: obsidianRepository,
      files: graphFiles,
      defaultLocalRoot: resolveGraphRoot,
      volatileFallback: database != null ? MemoryCanvasCatalog() : null,
      onNoteRenamed: (previous, next) =>
          graphNotesRepository.renameSource(previous, next),
      onAttachmentMoved: (previous, next) async {
        for (final file in await resourceLinksStore.files()) {
          if (p.equals(
            resourceLinksStore.resolvePath(file.localPath),
            previous,
          )) {
            await resourceLinksStore.rebind(file.id, next);
          }
        }
      },
      beforeFolderChange: () => lifeGraphPlugin.viewModel.flushGraphs(),
      onResourceFolderMoved: (previous, next) async {
        for (final file in await resourceLinksStore.files()) {
          final path = resourceLinksStore.resolvePath(file.localPath);
          if (p.isWithin(previous, path)) {
            await resourceLinksStore.rebind(
              file.id,
              p.join(next, p.relative(path, from: previous)),
            );
          }
        }
      },
      beforeSwitch: () async {
        await projectResourcesRepository.flush();
        await Future.wait([
          lifeGraphPlugin.viewModel.closeGraphs(),
          resourcesPlugin.viewModel.flush(),
        ]);
      },
    );
    graphData = CanvasGraphData(store: graphStorageRepository);
    graphPositionsRepository = GraphPositionsRepository(data: graphData);
    graphNotesRepository = GraphNotesRepository(
      data: graphData,
      storageChanges: graphStorageRepository.watch().skip(1).map((_) {}),
    );
    graphContributors = GraphContributorRegistry();
    graphPresentations = GraphNodePresentationRegistry();
    graphEditors = GraphEditorRegistry();
    graphCommands = GraphCommandRegistry();
    spheresPlugin = createSpheresPlugin(
      spheres: spheresRepository,
      contributors: graphContributors,
      presentations: graphPresentations,
      editors: graphEditors,
      commands: graphCommands,
      delete: (request) =>
          DriftGraphDeletion(this.database, journal: taskSyncStore).delete(
            GraphNodeType.sphere,
            request.node.id,
            keepChildren: request.keepChildren,
          ),
    );
    goalsPlugin = createGoalsPlugin(
      goals: goalsRepository,
      contributors: graphContributors,
      presentations: graphPresentations,
      editors: graphEditors,
      commands: graphCommands,
      delete: (request) =>
          DriftGraphDeletion(this.database, journal: taskSyncStore).delete(
            GraphNodeType.goal,
            request.node.id,
            keepChildren: request.keepChildren,
          ),
    );
    lifeGraphPlugin = createLifeGraphPlugin(
      spheres: spheresRepository,
      goals: goalsRepository,
      projects: projectsRepository,
      tasks: tasksRepository,
      positions: graphPositionsRepository,
      notes: graphNotesRepository,
      contributors: graphContributors,
      presentations: graphPresentations,
      editors: graphEditors,
      commands: graphCommands,
      ui: ui,
      vault: graphStorageRepository,
      canvasStore: graphStorageRepository,
      layoutStore: pulseLayouts,
      currentStorageTarget: () => graphStorageRepository.effectiveTarget,
      selectStorageTarget: graphStorageRepository.selectTarget,
      completeTask: (task) => tasksPlugin.viewModel.toggleTask(task),
      dependencies: {
        'spheres.graph',
        'goals.graph',
        'projects.graph',
        'tasks.graph',
        'graph.storage',
        for (final module in extraGraphModules) module.id,
        if (enableObsidian) 'obsidian',
      },
    );
    habitsPlugin = createHabitsPlugin(habits: habitsRepository, ui: ui);
    resourceLinksStore = ResourceLinksStore(
      this.database,
      rootPath: () => graphStorageRepository.attachmentsPath.isEmpty
          ? ''
          : p.dirname(graphStorageRepository.attachmentsPath),
    );
    projectResourcesRepository = ProjectResourcesRepository(
      links: resourceLinksStore,
      storage: graphStorageRepository,
      pulse: () => lifeGraphPlugin.viewModel,
    );
    projectResourcesSync = SyncProjectResources(
      taskSyncStore,
      graphStorageRepository,
      resourceLinksStore,
      remapReferences: (previous, next) async {
        final pulse = lifeGraphPlugin.viewModel;
        await pulse.flushGraphs();
        await graphStorageRepository.remapResourceReferences(previous, next);
        await pulse.refreshSyncedCanvas(
          pulse.canvases.map((canvas) => canvas.id).toSet(),
        );
      },
    );
    resourcesPlugin = createResourcesPlugin(
      projectResources: projectResourcesRepository,
      projects: projectsRepository,
      notes: graphNotesRepository,
      vault: graphStorageRepository,
      ui: ui,
      dependencies: {'graph.storage', 'project.resources'},
    );
    Future<bool> reconcileFiles(
      Set<SyncSection> sections, {
      required bool afterReceive,
    }) async {
      if (sections.contains(SyncSection.pulseLayout)) {
        await SyncPulseLayouts(taskSyncStore, pulseLayouts).reconcile();
      }
      if (sections.contains(SyncSection.annualFocus)) {
        await SyncAnnualFocusSelections(
          taskSyncStore,
          SettingsService.annualFocusStore,
        ).reconcile();
      }
      final pulse = lifeGraphPlugin.viewModel;
      final notes = sections.contains(SyncSection.notes);
      final boards = sections.contains(SyncSection.graph);
      Future<void> flushEdits() async {
        await Future.wait([
          pulse.flushGraphs(),
          resourcesPlugin.viewModel.flush(),
        ]);
      }

      var resourcesReady = true;
      if (sections.contains(SyncSection.projects)) {
        await projectResourcesRepository.reconcileLocal();
        await flushEdits();
        resourcesReady = await projectResourcesRepository.withResourceSync(
          () => projectResourcesSync.reconcile(afterReceive: afterReceive),
        );
      }

      final markdownReady =
          !notes ||
          await SyncMarkdownFiles(
            taskSyncStore,
            graphStorageRepository,
            flushEdits: flushEdits,
          ).reconcile();
      final linksReady =
          !notes ||
          await SyncLinkFiles(
            taskSyncStore,
            graphStorageRepository,
          ).reconcile();
      final ready = markdownReady && linksReady;
      if (!boards) return ready && resourcesReady;
      if (!notes) await flushEdits();
      await pulse.reloadCanvases();
      final known = {
        ...pulse.canvases.map((canvas) => canvas.id),
        if (graphStorageRepository.state.vaultPath.isNotEmpty)
          ...await taskSyncStore.knownCanvasBoardIds(),
      };
      await SyncCanvasBoards(
        taskSyncStore,
        graphStorageRepository,
        graphNotesRepository,
      ).reconcile(
        known,
        refresh: pulse.refreshSyncedCanvas,
        afterReceive: afterReceive,
      );
      return ready && resourcesReady;
    }

    syncPlugin = enableSync && !kIsWeb
        ? LanSyncService(
            deviceName: localSyncDeviceName(),
            resolveDeviceName: readSyncDeviceName,
            networkSettings: const AppSyncNetworkSettings(),
            sectionSettings: const AppSyncNetworkSettings(),
            openAttachments: () =>
                ResourceAttachmentTransfer(projectResourcesSync),
            data: taskSyncStore,
            conflictSessions: DriftConflictSessions(taskSyncStore),
            secrets:
                syncSecrets ??
                SecureSyncSecrets(profile: databaseStorage?.syncProfile),
            options: syncOptions,
            deferNetworkStartup: true,
            dependencies: {
              'graph.storage',
              'lifegraph.screen',
              'resources.screen',
            },
            reconcileSelectedFiles: reconcileFiles,
          )
        : null;
    localBotService = enableTelegram
        ? LocalBotService(
            settings: AppTelegramSettings(),
            taskStore: BotTaskStore(this.database),
            tasksRepository: tasksRepository,
            workLogsRepository: workLogsRepository,
          )
        : null;
    projectsPlugin = createProjectsPlugin(
      openResourceCanvas: (context, id) async {
        final model = lifeGraphPlugin.viewModel;
        await model.reloadCanvases();
        final canvas = model.canvases
            .where((canvas) => canvas.id == id)
            .firstOrNull;
        if (canvas == null) throw StateError('Канвас больше недоступен.');
        if (context.mounted) await openCanvasBoard(context, model, canvas);
      },
      resources: () => resourcesPlugin.viewModel,
      projects: projectsRepository,
      tasks: tasksRepository,
      contributors: graphContributors,
      presentations: graphPresentations,
      editors: graphEditors,
      commands: graphCommands,
      ui: ui,
      delete: (request) =>
          DriftGraphDeletion(this.database, journal: taskSyncStore).delete(
            GraphNodeType.project,
            request.node.id,
            keepChildren: request.keepChildren,
          ),
    );
    tasksPlugin = createTasksPlugin(
      tasks: tasksRepository,
      projects: projectsRepository,
      workLogs: workLogsRepository,
      ui: ui,
      contributors: graphContributors,
      presentations: graphPresentations,
      editors: graphEditors,
      commands: graphCommands,
      delete: (request) =>
          DriftGraphDeletion(this.database, journal: taskSyncStore).delete(
            GraphNodeType.task,
            request.node.id,
            keepChildren: request.keepChildren,
          ),
    );
    assistantPlugin = enableAssistant
        ? AssistantPlugin(
            ui: ui,
            tasks: tasksRepository,
            completion: tasksRepository,
            backendFactory: assistantBackendFactory,
          )
        : null;
    plugins = PluginHost([
      ...spheresPlugin.plugins,
      ...goalsPlugin.plugins,
      for (final module in extraGraphModules)
        GraphModulePlugin(
          module: module,
          contributors: graphContributors,
          presentations: graphPresentations,
          commands: graphCommands,
          editors: graphEditors,
        ),
      if (databaseStorage != null && database == null)
        registerUiModule(
          UiModuleSpec(
            id: 'database.storage.ui',
            settings: [
              PluginSettingsContribution(
                id: 'database.storage.settings',
                title: 'База данных',
                localizedTitle: (context) => context.l10n.databaseSettings,
                builder: (_) =>
                    DatabaseStorageSettings(storage: databaseStorage),
              ),
              PluginSettingsContribution(
                id: 'database.backups.settings',
                title: 'Резервные копии',
                localizedTitle: (context) => context.l10n.backups,
                builder: (_) => DatabaseBackupSettings(
                  storage: databaseStorage,
                  exportArchive: (temp) =>
                      _exportArchive(databaseStorage, temp),
                ),
              ),
            ],
          ),
          ui,
        ),
      if (obsidianRepository != null)
        registerObsidianUi(obsidianRepository!, AppVaultSettings(), ui),
      graphStorageRepository,
      if (localBotService != null) registerTelegramUi(localBotService!, ui),
      ...lifeGraphPlugin.plugins,
      projectResourcesRepository,
      ...resourcesPlugin.plugins,
      ...projectsPlugin.plugins,
      ...habitsPlugin.plugins,
      ...tasksPlugin.plugins,
      registerUiModule(pulseQuickTaskModule(() => tasksPlugin.viewModel), ui),
      createWorkspacePlugin(
        ui: ui,
        tasks: tasksRepository,
        projects: projectsRepository,
        habits: habitsRepository,
        pulse: () => lifeGraphPlugin.viewModel,
        workLogs: () => tasksPlugin.workLogs,
      ),
      for (final module in uiModules) registerUiModule(module, ui),
      ...additionalPlugins,
      ?mcpPlugin,
      if (syncPlugin != null) registerSyncUi(syncPlugin!, syncPlugin!, ui),
      ?assistantPlugin,
      registerUiModule(
        UiModuleSpec(
          id: 'settings.navigation',
          panels: [
            PluginPanelContribution(
              id: 'settings.personalization',
              slot: 'settings.general',
              builder: (_, _) => PersonalizationTile(layouts: pulseLayouts),
            ),
          ],
          actions: [
            PluginActionContribution(
              id: 'navigation-rail:settings',
              locations: {PluginActionLocation.navigationRail},
              builder: (_, _) => const SettingsButton(),
            ),
          ],
        ),
        ui,
      ),
    ]);
  }

  final AppDatabase database;
  final pulseLayouts = PulseBoardLayoutStore();
  final String? experimentalSyncDatasetId;
  final bool enableSync;
  late final LanSyncService? syncPlugin;
  late final DriftSyncStore taskSyncStore;
  final bool enableTelegram;
  final bool enableObsidian;
  final bool enableMcp;
  final bool enableAssistant;
  late final AssistantPlugin? assistantPlugin;
  late final McpServerPlugin? mcpPlugin;
  late final PluginUiRegistry ui;
  late final PluginNavigationController navigation;
  late final PluginHost plugins;
  late final TasksDao tasksDAO;
  late final ProjectsDao projectsDao;
  late final SpheresDao spheresDao;
  late final GoalsDao goalsDao;
  late final HabitsDao habitsDao;
  late final WorkLogsDao workLogsDao;
  late final TasksRepository tasksRepository;
  late final ProjectsRepository projectsRepository;
  late final SpheresRepository spheresRepository;
  late final GoalsRepository goalsRepository;
  late final HabitsRepository habitsRepository;
  late final WorkLogsRepository workLogsRepository;
  late final GraphPositionsRepository graphPositionsRepository;
  late final GraphNotesRepository graphNotesRepository;
  late final CanvasGraphData graphData;
  final GraphPreferenceSource? legacyGraphPreferences;
  late final ObsidianVault? obsidianRepository;
  late final GraphStorageRepository graphStorageRepository;
  late final ResourceLinksStore resourceLinksStore;
  late final ProjectResourcesRepository projectResourcesRepository;
  late final SyncProjectResources projectResourcesSync;
  GraphBuilder get graphBuilder => lifeGraphPlugin.graphBuilder;
  late final GraphContributorRegistry graphContributors;
  late final GraphNodePresentationRegistry graphPresentations;
  late final GraphEditorRegistry graphEditors;
  late final GraphCommandRegistry graphCommands;
  late final SpheresPlugin spheresPlugin;
  late final GoalsPlugin goalsPlugin;
  late final LifeGraphPlugin lifeGraphPlugin;
  PulseScreenViewModel get pulseScreenViewModel => lifeGraphPlugin.viewModel;
  late final TasksPlugin tasksPlugin;
  TasksViewModel get tasksViewModel => tasksPlugin.viewModel;
  late final ProjectsPlugin projectsPlugin;
  ProjectsViewModel get projectViewModel => projectsPlugin.viewModel;
  late final HabitsPlugin habitsPlugin;
  HabitsViewModel get habitsViewModel => habitsPlugin.viewModel;
  late final ResourcesPlugin resourcesPlugin;
  ResourcesViewModel get resourcesViewModel => resourcesPlugin.viewModel;
  late final LocalBotService? localBotService;
  Future<void>? _initialization;
  Future<void>? _disposal;

  Future<void> init() {
    if (_disposal != null) {
      throw StateError('Application dependencies are closed.');
    }
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    final syncDataset =
        experimentalSyncDatasetId ??
        (await taskSyncStore.existingIdentity())?.datasetId;
    if (syncDataset != null) {
      await taskSyncStore.initialize(syncDataset);
    }
    await plugins.start();
    for (final source in [
      GraphPreferenceSource.preferences(await SharedPreferences.getInstance()),
      ?legacyGraphPreferences,
    ]) {
      await GraphPreferencesMigration(
        source: source,
        files: graphStorageRepository.files,
        root: graphStorageRepository.state.vaultPath,
        folders: graphStorageRepository.folders,
        canvases: graphStorageRepository,
        project: (id, standalone) => graphBuilder
            .watchGraph(id, standaloneIds: Stream.value(standalone))
            .first,
        sizeFor: (node) {
          final size = graphPresentations.sizeFor(node.kind);
          return (width: size.width, height: size.height);
        },
      ).run();
    }
    await graphNotesRepository.init();
    await graphNotesRepository.refresh();
    await lifeGraphPlugin.viewModel.reloadCanvases();
  }

  Future<void> dispose() => _disposal ??= _dispose();

  Future<File> _exportArchive(DatabaseStorage storage, Directory temp) async {
    await flushForUpdate();
    final graph = graphStorageRepository;
    return projectResourcesRepository.withResourceSync(
      () => graph.withSyncStorage(() async {
        if (graph.state.error != null) throw StateError(graph.state.error!);
        final files = graph.files;
        return PulseArchive.export(
          storage: storage,
          temporary: temp,
          files: files,
          copyShared: files is AndroidGraphFiles ? files.copyForArchive : null,
          root: graph.state.vaultPath,
          folders: graph.folders,
          prefs: await SharedPreferences.getInstance(),
        );
      }),
    );
  }

  /// Complete queued writes before an update installer is allowed to start.
  Future<void> flushForUpdate() async {
    await lifeGraphPlugin.viewModel.flushGraphs();
    await resourcesPlugin.viewModel.flush();
    await projectResourcesRepository.flush();
    await database.customStatement('PRAGMA wal_checkpoint(FULL)');
  }

  Future<void> _dispose() async {
    // Cleanup must also work after a partial or failed startup.
    try {
      await _initialization;
    } catch (_) {}
    final failures = <String, Object>{};
    Future<void> close(String name, FutureOr<void> Function() action) async {
      try {
        await action();
      } catch (error) {
        failures[name] = error;
      }
    }

    await close('plugins', plugins.stop);
    await close('graphCommands', graphCommands.dispose);
    await close('graphEditors', graphEditors.dispose);
    await close('graphContributors', graphContributors.dispose);
    await close('graphPresentations', graphPresentations.dispose);
    await close('graphNotes', graphNotesRepository.dispose);
    await close('graphData', graphData.dispose);
    await close('graphStorage', graphStorageRepository.dispose);
    if (obsidianRepository != null) {
      await close('obsidian', obsidianRepository!.dispose);
    }
    await close('navigation', navigation.dispose);
    await close('pluginUi', ui.dispose);
    await close('database', database.close);
    if (failures.isNotEmpty) throw PluginLifecycleException(failures);
  }
}
