import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/theme/app_palette_generator.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:life_os/core/ui/pulse_greeting.dart';
import 'package:life_os/core/ui/pulse_intro.dart';
import 'package:life_os/core/ui/glassPopUpMenuButton.dart';
import 'package:life_os/features/lifegraph/data/pulse_board_layout_store.dart';
import 'package:life_os/features/lifegraph/presentation/pulse_board_layout.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/l10n.dart';

import 'accent_color_settings.dart';
import 'settings_service.dart';

class PersonalizationTile extends StatelessWidget {
  const PersonalizationTile({super.key, required this.layouts});
  final PulseBoardLayoutStore layouts;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.person_outline_rounded),
    title: Text(context.l10n.personalization),
    subtitle: ValueListenableBuilder<String>(
      valueListenable: SettingsService.displayName,
      builder: (context, name, _) => PulseGreetingText(name: name),
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => WelcomeScreen(layouts: layouts)),
    ),
  );
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.layouts, this.onFinished});

  final PulseBoardLayoutStore layouts;
  // When opened from Settings, finish by popping this route.
  final ValueChanged<bool>? onFinished;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _name = TextEditingController(text: SettingsService.displayName.value);
  Color _accent = SettingsService.accentColor.value;
  Locale? _locale = SettingsService.locale.value;
  ThemeMode _themeMode = SettingsService.themeMode.value;
  late final _current = widget.layouts.runExclusive(widget.layouts.read);
  PulseBoardLayout? _selection;
  bool _saving = false;
  bool get _firstRun => widget.onFinished != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<bool> _confirmReplacement(AppLocalizations strings) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.welcomeReplace),
          content: Text(strings.welcomeReplaceHelp),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.welcomeReplaceAction),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _finish(AppLocalizations strings, {bool skip = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final name = skip ? '' : _name.text;
    try {
      if (!skip) {
        final selection = _selection;
        if (selection != null) {
          final store = widget.layouts;
          final current = await store.runExclusive(store.read);
          if (!mounted) return;
          if (current != null && !await _confirmReplacement(strings)) return;
          if (!mounted) return;
          await store.runExclusive(() async {
            final latest = await store.read();
            // Don't replace a layout received by sync during confirmation.
            if (!const DeepCollectionEquality().equals(
              current?.active.toJson(),
              latest?.active.toJson(),
            )) {
              throw StateError('Pulse layout changed during setup.');
            }
            await store.write(
              PulseBoardLayouts(selection, latest?.saved ?? {}),
            );
          });
        }
        await SettingsService.setLocale(_locale);
        await SettingsService.setAccentColor(_accent);
        await SettingsService.setThemeMode(_themeMode);
      }
      await SettingsService.setDisplayName(name);
      if (!mounted) return;
      if (_firstRun) {
        widget.onFinished!(!skip && !MediaQuery.disableAnimationsOf(context));
      } else {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.welcomeSaveError)));
        // A preferences failure must not lock the user out of Pulse.
        if (skip) widget.onFinished!(false);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = switch (_themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    final locale =
        _locale ??
        basicLocaleListResolution(
          WidgetsBinding.instance.platformDispatcher.locales,
          AppLocalizations.supportedLocales,
        );
    return PopScope(
      canPop: !_saving,
      child: Localizations.override(
        context: context,
        locale: locale,
        child: Theme(
          data: dark
              ? AppTheme.dark(palette: AppPaletteGenerator.dark(_accent))
              : AppTheme.light(palette: AppPaletteGenerator.light(_accent)),
          child: Builder(builder: _page),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final colors = context.colors;
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Scaffold(
      backgroundColor: colors.surfaceDim,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.55),
            radius: .85,
            colors: [
              Color.alphaBlend(
                colors.accentFill.withValues(alpha: .14),
                colors.surfaceDim,
              ),
              colors.surfaceDim,
            ],
          ),
        ),
        child: SafeArea(
          child: AbsorbPointer(
            absorbing: _saving,
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bounds.maxHeight),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 480),
                      margin: EdgeInsets.all(compact ? 12 : 24),
                      padding: EdgeInsets.all(compact ? 16 : 32),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.borderGlass),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: _form(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final colors = context.colors;
    final strings = context.l10n;
    final typography = context.typography;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                Image.asset(
                  'assets/icons/app_icon.png',
                  width: 32,
                  height: 32,
                  excludeFromSemantics: true,
                ),
                Text('Pulse', style: typography.headlineLgMobile),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _languageMenu(context),
                TextButton(
                  onPressed: _saving
                      ? null
                      : () {
                          if (_firstRun) {
                            _finish(strings, skip: true);
                          } else {
                            Navigator.pop(context);
                          }
                        },
                  child: Text(
                    _firstRun ? strings.welcomeSkip : strings.cancel,
                    style: const TextStyle(fontFamily: 'Inter'),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        ValueListenableBuilder(
          valueListenable: _name,
          builder: (_, value, _) {
            final greeting = PulseGreetingText(
              name: value.text,
              style: typography.headlineLg.copyWith(fontFamily: 'Inter'),
              maxLines: 2,
            );
            return _firstRun ? PulseIntro.greeting(greeting) : greeting;
          },
        ),
        const SizedBox(height: 24),
        TextField(
          key: const ValueKey('welcome.name'),
          controller: _name,
          readOnly: _saving,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _finish(strings),
          decoration: InputDecoration(
            labelText: strings.welcomeName,
            hintText: strings.welcomeNameHint,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            counterText: '',
            suffixIcon: ValueListenableBuilder(
              valueListenable: _name,
              builder: (_, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).deleteButtonTooltip,
                      onPressed: _name.clear,
                      icon: const Icon(Icons.close, size: 18),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(strings.appTheme, style: typography.bodyMd),
        const SizedBox(height: 8),
        _themeSelector(context),
        const SizedBox(height: 16),
        Text(strings.accentColor, style: typography.bodyMd),
        const SizedBox(height: 6),
        AccentPresets(
          selected: _accent,
          compact: MediaQuery.sizeOf(context).width < 430,
          onChanged: (color) => setState(() => _accent = color),
        ),
        const SizedBox(height: 14),
        Text(strings.welcomeLayout, style: typography.bodyMd),
        const SizedBox(height: 8),
        FutureBuilder(
          future: _current,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text(strings.pulseBoardSaveError);
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final current = snapshot.data?.active;
            final choices = [
              if (current != null) (strings.welcomeCurrent, current),
              (strings.pulseBoardOverview, PulseBoardLayout.overview),
              (strings.pulseBoardDaily, PulseBoardLayout.daily),
            ];
            final selected = _selection ?? current ?? PulseBoardLayout.overview;
            return LayoutBuilder(
              builder: (_, bounds) {
                final columns = bounds.maxWidth >= choices.length * 118
                    ? choices.length
                    : 1;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, layout) in choices)
                      SizedBox(
                        width: (bounds.maxWidth - 8 * (columns - 1)) / columns,
                        child: _LayoutChoice(
                          label: label,
                          layout: layout,
                          selected: selected == layout,
                          onTap: () => setState(() {
                            _selection = layout == choices.first.$2
                                ? null
                                : layout;
                          }),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _saving ? null : () => _finish(strings),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor: colors.accentFill,
            foregroundColor: colors.onAccentFill,
          ),
          child: Text(
            _firstRun ? strings.welcomeStart : strings.save,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (_firstRun) ...[
          const SizedBox(height: 10),
          Text(
            strings.welcomeHelp,
            textAlign: TextAlign.center,
            style: typography.bodySm,
          ),
        ],
      ],
    );
  }

  Widget _themeSelector(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final options = [
        (
          ThemeMode.system,
          context.l10n.themeSystem,
          Icons.brightness_auto_outlined,
        ),
        (ThemeMode.light, context.l10n.themeLight, Icons.light_mode_outlined),
        (ThemeMode.dark, context.l10n.themeDark, Icons.dark_mode_outlined),
      ];
      final selected = options.firstWhere((option) => option.$1 == _themeMode);
      return GlassPopUpMenuButton(
        key: const ValueKey('welcome.theme'),
        tooltip: context.l10n.appTheme,
        enabled: !_saving,
        position: PopupMenuPosition.under,
        offset: const Offset(0, 6),
        constraints: BoxConstraints.tightFor(width: bounds.maxWidth),
        overflowActions: [
          for (final (mode, label, icon) in options)
            PopUpMenuAction(
              key: ValueKey('welcome.theme.${mode.name}'),
              label: label,
              icon: icon,
              selected: mode == _themeMode,
              onTap: () => setState(() => _themeMode = mode),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.colors.inputGlass,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.inputBorderGlass),
          ),
          child: Row(
            children: [
              Icon(selected.$3, size: 20, color: context.colors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(selected.$2, style: context.typography.bodySm),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            ],
          ),
        ),
      );
    },
  );

  Widget _languageMenu(BuildContext context) => PopupMenuButton<String>(
    tooltip: context.l10n.appLanguage,
    initialValue: _locale?.languageCode ?? 'system',
    onSelected: (code) =>
        setState(() => _locale = code == 'system' ? null : Locale(code)),
    itemBuilder: (context) => [
      PopupMenuItem(value: 'system', child: Text(context.l10n.systemLanguage)),
      const PopupMenuItem(value: 'ru', child: Text('Русский')),
      const PopupMenuItem(value: 'en', child: Text('English')),
    ],
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          const Icon(Icons.language_rounded, size: 18),
          Text(
            context.l10n.localeName.toUpperCase(),
            style: const TextStyle(fontFamily: 'Inter'),
          ),
        ],
      ),
    ),
  );
}

class _LayoutChoice extends StatelessWidget {
  const _LayoutChoice({
    required this.label,
    required this.layout,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final PulseBoardLayout layout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          foregroundColor: ink,
          backgroundColor: selected
              ? colors.accentFill.withValues(alpha: .09)
              : null,
          side: BorderSide(color: selected ? ink : colors.inputBorderGlass),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            SizedBox(
              width: 80,
              height: 48,
              child: Stack(
                children: [
                  for (final item in layout.wide)
                    Positioned(
                      left: item.cells.x * 5.0,
                      top: item.cells.y * 3.0,
                      width: item.cells.w * 5.0 - 2,
                      height: item.cells.h * 3.0 - 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ink.withValues(
                            alpha: item == layout.wide.first ? .95 : .35,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Inter'),
            ),
          ],
        ),
      ),
    );
  }
}
