import 'package:plugin_ui/plugin_ui.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:life_os/core/updates/app_update_service.dart';
import 'app_updates_settings.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.visualDensity});

  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) => IconButton(
    visualDensity: visualDensity,
    tooltip: context.l10n.settings,
    icon: const SettingsIcon(),
    onPressed: () => Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const SettingsScreen())),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static final _githubUrl = Uri.https('github.com', '/Chelovek7545/life_os');

  // Локальные состояния настроек
  final bool _isDarkMode = false;
  final bool _notificationsEnabled = true;
  bool _changingLanguage = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings), centerTitle: true),
      body: ListView(
        children: [
          // --- СЕКЦИЯ: ВНЕШНИЙ ВИД И УВЕДОМЛЕНИЯ ---
          _buildSectionHeader(context, l10n.generalSettings),

          SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: Text(l10n.darkTheme),
            subtitle: Text(l10n.darkThemeHelp),
            value: _isDarkMode,
            onChanged: (bool value) {
              // setState(() {
              //   _isDarkMode = value;
              // });
              // TODO: Вызов метода контроллера темы / AppState
            },
          ),

          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(l10n.notifications),
            subtitle: Text(l10n.notificationsHelp),
            value: _notificationsEnabled,
            onChanged: (bool value) {
              // setState(() {
              //   _notificationsEnabled = value;
              // });
            },
          ),

          const Divider(),

          // --- СЕКЦИЯ: ЯЗЫК И РЕГИОН ---
          _buildSectionHeader(context, l10n.preferences),

          ListTile(
            leading: const Icon(Icons.language_outlined),
            title: Text(l10n.appLanguage),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(switch (SettingsService.locale.value?.languageCode) {
                  'ru' => 'Русский',
                  'en' => 'English',
                  _ => l10n.systemLanguage,
                }, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: _changingLanguage ? null : _showLanguageDialog,
          ),

          const Divider(),

          for (final contribution
              in PluginUiScope.maybeOf(context)?.settings ??
                  <PluginSettingsContribution>[]) ...[
            _buildSectionHeader(context, contribution.titleFor(context)),
            KeyedSubtree(
              key: ValueKey(contribution.id),
              child: contribution.builder(context),
            ),
          ],
          const Divider(),

          ValueListenableBuilder<bool>(
            valueListenable: SettingsService.hasBlur,
            builder: (context, isBlurEnabled, child) {
              return SwitchListTile(
                secondary: const Icon(Icons.blur_on),
                title: Text(l10n.blurEffect),
                subtitle: Text(l10n.blurEffectHelp),
                value: isBlurEnabled,
                onChanged: (bool value) {
                  SettingsService.setHasBlur(value);
                },
              );
            },
          ),
          const Divider(),

          // --- СЕКЦИЯ: О ПРИЛОЖЕНИИ ---
          _buildSectionHeader(context, l10n.aboutSystem),

          if (AppUpdateService.supported) const AppUpdatesSettings(),

          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.aboutApp),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'Pulse',
                applicationVersion: '0.2.5',
                applicationLegalese: '© 2026 Developer',
                children: [
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: _openGitHub,
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l10n.githubRepository),
                  ),
                  SelectableText(
                    _githubUrl.toString(),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openGitHub() async {
    try {
      if (await launchUrl(_githubUrl, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Keep the repository URL available to copy if the browser cannot open.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.githubOpenError)));
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Future<void> _showLanguageDialog() async {
    setState(() => _changingLanguage = true);
    try {
      final code = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.l10n.appLanguage),
          children: [
            for (final (code, label) in [
              ('system', context.l10n.systemLanguage),
              ('ru', 'Русский'),
              ('en', 'English'),
            ])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, code),
                child: Text(label),
              ),
          ],
        ),
      );
      if (code != null) {
        await SettingsService.setLocale(code == 'system' ? null : Locale(code));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.languageSaveError)));
      }
    } finally {
      if (mounted) setState(() => _changingLanguage = false);
    }
  }
}
