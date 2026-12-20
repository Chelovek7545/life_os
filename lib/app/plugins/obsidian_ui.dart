import 'package:flutter/material.dart';
import 'package:notes_api/notes_api.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';

AppPlugin registerObsidianUi(
  ObsidianVault vault,
  VaultSettings settings,
  PluginUiRegistry registry,
) => UiPluginRegistration(
  plugin: ObsidianPlugin(vault: vault, settings: settings, lazyLibrary: true),
  registry: registry,
  settings: [
    PluginSettingsContribution(
      id: 'obsidian.settings',
      title: 'Obsidian Integration',
      localizedTitle: (context) => context.l10n.obsidianSettings,
      builder: (context) => Column(
        children: [
          PluginTextSetting(
            value: SettingsService.obsidianVaultPath,
            title: context.l10n.obsidianVaultPath,
            localizedTitle: (context) => context.l10n.obsidianVaultPath,
            emptyLabel: context.l10n.settingNotSet,
            localizedSaveError: (context, details) =>
                context.l10n.settingSaveFailed(details),
            icon: Icons.folder_open_outlined,
            save: SettingsService.setObsidianVaultPath,
          ),
          ValueListenableBuilder<bool>(
            valueListenable: SettingsService.showLibraryObsidianVault,
            builder: (context, visible, _) => SwitchListTile(
              secondary: const Icon(Icons.view_sidebar_outlined),
              title: Text(context.l10n.showObsidianVaultPanel),
              subtitle: Text(context.l10n.showObsidianVaultPanelHelp),
              value: visible,
              onChanged: (value) async {
                try {
                  await SettingsService.setShowLibraryObsidianVault(value);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.libraryPanelsSaveError),
                      ),
                    );
                  }
                }
              },
            ),
          ),
        ],
      ),
    ),
  ],
);
