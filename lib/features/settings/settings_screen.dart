import 'package:plugin_ui/plugin_ui.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/settings_icon.dart';
import 'package:life_os/core/ui/glassPopUpMenuButton.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:life_os/core/updates/app_update_service.dart';
import 'app_updates_settings.dart';
import 'accent_color_settings.dart';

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
  final bool _notificationsEnabled = true;
  bool _changingLanguage = false;
  bool _savingTheme = false;
  final _themeFocus = FocusNode(debugLabel: 'Theme mode');
  final _themeMenuKey = GlobalKey<PopupMenuButtonState<PopUpMenuAction>>();

  @override
  void dispose() {
    _themeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings), centerTitle: true),
      body: ListView(
        children: [
          // --- СЕКЦИЯ: ВНЕШНИЙ ВИД И УВЕДОМЛЕНИЯ ---
          _buildSectionHeader(context, l10n.generalSettings),

          if (PluginUiScope.maybeOf(context) case final registry?)
            PluginPanelSlot(registry: registry, slot: 'settings.general'),

          const AccentColorSettings(),

          _themeSelector(),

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

          _languageSelector(),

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

  String _themeLabel(BuildContext context, ThemeMode mode) => switch (mode) {
    ThemeMode.system => context.l10n.themeSystem,
    ThemeMode.light => context.l10n.themeLight,
    ThemeMode.dark => context.l10n.themeDark,
  };

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto_outlined,
    ThemeMode.light => Icons.light_mode_outlined,
    ThemeMode.dark => Icons.dark_mode_outlined,
  };

  Widget _themeSelector() => ValueListenableBuilder<ThemeMode>(
    valueListenable: SettingsService.themeMode,
    builder: (context, mode, _) => LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 600 ||
            MediaQuery.textScalerOf(context).scale(14) > 18;
        Widget field(double width) => SizedBox(
          width: width,
          child: GlassPopUpMenuButton(
            key: const ValueKey('theme-mode-dropdown'),
            buttonKey: _themeMenuKey,
            enabled: !_savingTheme,
            tooltip: mode == ThemeMode.system
                ? context.l10n.themeSystemHelp
                : context.l10n.appTheme,
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            constraints: BoxConstraints.tightFor(width: width),
            overflowActions: [
              for (final option in [
                ThemeMode.system,
                ThemeMode.light,
                ThemeMode.dark,
              ])
                PopUpMenuAction(
                  key: ValueKey('theme-mode-${option.name}'),
                  icon: _themeIcon(option),
                  label: _themeLabel(context, option),
                  selected: option == mode,
                  onTap: () => _saveTheme(option),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.colors.inputGlass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.colors.inputBorderGlass),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _themeLabel(context, mode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.bodySm,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: context.colors.primary,
                  ),
                ],
              ),
            ),
          ),
        );
        return ListTile(
          key: const ValueKey('settings-theme-mode'),
          focusNode: _themeFocus,
          titleAlignment: ListTileTitleAlignment.top,
          leading: Icon(_themeIcon(mode)),
          title: Text(context.l10n.appTheme),
          subtitle: stacked
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: LayoutBuilder(
                    builder: (_, fieldConstraints) => Align(
                      alignment: Alignment.centerLeft,
                      child: field(
                        fieldConstraints.maxWidth.clamp(0.0, 320.0).toDouble(),
                      ),
                    ),
                  ),
                )
              : null,
          trailing: stacked ? null : field(180),
          onTap: _savingTheme
              ? null
              : () => _themeMenuKey.currentState?.showButtonMenu(),
        );
      },
    ),
  );

  Widget _languageSelector() => LayoutBuilder(
    builder: (context, constraints) {
      final label = switch (SettingsService.locale.value?.languageCode) {
        'ru' => 'Русский',
        'en' => 'English',
        _ => context.l10n.systemLanguage,
      };
      final stacked =
          constraints.maxWidth < 600 &&
          MediaQuery.textScalerOf(context).scale(14) > 18;
      return ListTile(
        leading: const Icon(Icons.language_outlined),
        title: Text(context.l10n.appLanguage),
        subtitle: stacked ? Text(label) : null,
        trailing: stacked
            ? const Icon(Icons.chevron_right)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
        onTap: _changingLanguage ? null : _showLanguageDialog,
      );
    },
  );

  Future<void> _saveTheme(ThemeMode mode) async {
    setState(() => _savingTheme = true);
    try {
      await SettingsService.setThemeMode(mode);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.themeSaveError)));
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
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
