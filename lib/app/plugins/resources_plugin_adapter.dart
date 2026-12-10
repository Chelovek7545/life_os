import 'package:resources_plugin/resources_plugin.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart';
import 'package:life_os/l10n/l10n.dart';

ResourcesPlugin createResourcesPlugin({
  required NotesCatalog notes,
  required PluginUiRegistry ui,
  VaultNotesApi? vault,
  ProjectsQueries? projects,
  ProjectResourcesApi? projectResources,
  Set<String> dependencies = const {},
}) => ResourcesPlugin(
  notes: notes,
  ui: ui,
  screenLabel: (context) => context.l10n.navLibrary,
  vault: vault,
  projectResources: projectResources,
  dependencies: dependencies,
  screen: (_, model) => ResourcesScreen(viewModel: model, projects: projects),
);
