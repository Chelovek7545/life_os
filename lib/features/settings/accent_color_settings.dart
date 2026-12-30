import 'package:flutter/material.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/core/ui/app_color_picker.dart';
import 'package:life_os/core/utils/color_format.dart';
import 'package:life_os/l10n/l10n.dart';

import 'accent_color_store.dart';
import 'settings_service.dart';

class AccentColorSettings extends StatefulWidget {
  const AccentColorSettings({super.key});

  @override
  State<AccentColorSettings> createState() => _AccentColorSettingsState();
}

class _AccentColorSettingsState extends State<AccentColorSettings> {
  Future<void> _change(Color color) =>
      _save(() => SettingsService.setAccentColor(color));

  Future<void> _save(Future<void> Function() save) async {
    try {
      await save();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.accentSaveError)));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
    valueListenable: SettingsService.accentColor,
    builder: (context, selected, _) {
      final l10n = context.l10n;
      final presets = [
        (AccentColorStore.defaultColor, l10n.accentOrange),
        (const Color(0xFF3B82F6), l10n.accentBlue),
        (const Color(0xFF8B5CF6), l10n.accentViolet),
        (const Color(0xFF10B981), l10n.accentGreen),
        (const Color(0xFF06B6D4), l10n.accentCyan),
        (const Color(0xFFF43F5E), l10n.accentRose),
        (const Color(0xFFF59E0B), l10n.accentAmber),
      ];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  l10n.accentColor,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  l10n.accentColorHelp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (color, label) in presets)
                      Semantics(
                        selected: selected == color,
                        child: IconButton(
                          key: ValueKey('accent-preset-${color.toHex()}'),
                          tooltip: label,
                          onPressed: () => _change(color),
                          style: IconButton.styleFrom(
                            minimumSize: const Size.square(48),
                            padding: const EdgeInsets.all(6),
                            side: BorderSide(
                              color: selected == color
                                  ? context.colors.onSurface
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          icon: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.colors.borderGlass,
                              ),
                            ),
                            child: const SizedBox.square(dimension: 28),
                          ),
                        ),
                      ),
                  ],
                ),
                AppColorPicker(
                  key: const ValueKey('accent-custom-color'),
                  color: selected,
                  onChanged: _change,
                  enabled: true,
                  label: l10n.accentCustomColor,
                  labelStyle: context.typography.bodySm,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.accentFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Text(
                          l10n.accentPreview,
                          style: TextStyle(color: context.colors.onAccentFill),
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const ValueKey('accent-reset'),
                      style: TextButton.styleFrom(
                        textStyle: context.typography.bodySm,
                      ),
                      onPressed: selected == AccentColorStore.defaultColor
                          ? null
                          : () => _save(SettingsService.resetAccentColor),
                      icon: const Icon(Icons.restart_alt),
                      label: Text(l10n.accentReset),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
