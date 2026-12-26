import 'package:flutter/material.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/l10n/l10n.dart';
import 'app_update_dialog.dart';

class AppUpdatesSettings extends StatelessWidget {
  const AppUpdatesSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final service = UpdateScope.maybeOf(context);
    if (service == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.updatesError)));
        }
      }
    }

    return Column(
      children: [
        if (!service.android)
          SwitchListTile(
            secondary: const Icon(Icons.system_update_alt),
            title: Text(l10n.updatesAutomatic),
            subtitle: Text(l10n.updatesAutomaticHelp),
            value: service.automatic,
            onChanged: service.ready && !service.busy
                ? (value) => run(() => service.setAutomatic(value))
                : null,
          ),
        ListTile(
          leading: const Icon(Icons.refresh),
          title: Text(l10n.updatesCheck),
          subtitle: Text(
            service.error != null
                ? l10n.updatesError
                : '${l10n.updatesCurrentVersion} ${service.version ?? '…'}',
          ),
          onTap: service.ready && !service.busy
              ? () => showAppUpdateDialog(context, service)
              : null,
        ),
      ],
    );
  }
}
