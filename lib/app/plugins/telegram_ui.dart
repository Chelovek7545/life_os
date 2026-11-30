import 'package:flutter/material.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:telegram_plugin/telegram_plugin.dart';
import 'package:life_os/core/ui/telegram_bot_toggle_button.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/l10n.dart';

AppPlugin registerTelegramUi(
  LocalBotService service,
  PluginUiRegistry registry,
) {
  final plugin = _TelegramAppPlugin(service, registry);
  return UiPluginRegistration(
    plugin: plugin,
    registry: registry,
    actions: [
      PluginActionContribution(
        id: 'telegram.toggle',
        locations: {
          PluginActionLocation.appBar,
          PluginActionLocation.navigationRail,
        },
        builder: (_, compact) => TelegramBotToggleButton(
          isRunning: service.isRunning,
          compact: compact,
          onPressed: plugin.toggle,
        ),
      ),
    ],
    settings: [
      PluginSettingsContribution(
        id: 'telegram.settings',
        title: 'Telegram',
        builder: (context) => Column(
          children: [
            PluginTextSetting(
              value: SettingsService.tgToken,
              title: context.l10n.telegramBotToken,
              localizedTitle: (context) => context.l10n.telegramBotToken,
              emptyLabel: context.l10n.settingNotSet,
              configuredLabel: context.l10n.settingConfigured,
              localizedSaveError: (context, details) =>
                  context.l10n.settingSaveFailed(details),
              icon: Icons.key_outlined,
              obscure: true,
              save: SettingsService.setTgToken,
            ),
            PluginTextSetting(
              value: SettingsService.tgAllowedUsers,
              title: context.l10n.telegramAllowedUsers,
              localizedTitle: (context) => context.l10n.telegramAllowedUsers,
              localizedSaveError: (context, details) =>
                  context.l10n.settingSaveFailed(details),
              icon: Icons.lock_outline,
              emptyLabel: context.l10n.telegramAllowedUsersEmpty,
              save: SettingsService.setTgAllowedUsers,
              localizedValidate: (context, text) {
                if (text.isEmpty) return null;
                final values = text.split(RegExp(r'[,;\s]+'));
                if (values.any((value) => (int.tryParse(value) ?? 0) <= 0)) {
                  return context.l10n.telegramAllowedUsersInvalid;
                }
                return null;
              },
            ),
          ],
        ),
      ),
    ],
  );
}

class _TelegramAppPlugin extends TelegramPlugin {
  _TelegramAppPlugin(super.service, this.registry);
  final PluginUiRegistry registry;
  bool _switching = false;
  @override
  Future<void> start() async {
    service.onTokenRequested = () async {
      registry.notify(
        PluginNotice(
          'Добавьте токен в настройках',
          localizedMessage: (context) => context.l10n.telegramAddToken,
        ),
      );
      return null;
    };
    service.onIssue = (issue) => registry.notify(
      PluginNotice(
        issue.message,
        isError: true,
        localizedMessage: (context) => switch (issue) {
          TelegramBotIssue.allowedUsersMissing =>
            context.l10n.telegramAddAllowedUsers,
          TelegramBotIssue.invalidToken => context.l10n.telegramInvalidToken,
          TelegramBotIssue.pollConflict => context.l10n.telegramPollingConflict,
          TelegramBotIssue.pollFailure => context.l10n.telegramPollingFailed,
        },
      ),
    );
    await super.start();
  }

  Future<void> toggle() async {
    if (_switching) return;
    _switching = true;
    try {
      if (service.isRunning.value) {
        await service.stopBot();
      } else {
        await service.startBot();
      }
    } catch (error) {
      registry.notify(
        PluginNotice(
          'Не удалось переключить Telegram-бота: $error',
          isError: true,
          localizedMessage: (context) =>
              context.l10n.telegramToggleFailed(error.toString()),
        ),
      );
    } finally {
      _switching = false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await super.stop();
    } finally {
      service.onTokenRequested = null;
      service.onIssue = null;
    }
  }
}
