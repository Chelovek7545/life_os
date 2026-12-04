import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:obsidian_plugin/obsidian_plugin.dart';
import 'package:life_os/app/plugins/obsidian_ui.dart';
import 'package:life_os/features/settings/vault_settings_adapter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/settings/settings_screen.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsScreen', () {
    late PluginUiRegistry ui;
    late ObsidianVault vault;
    late AppPlugin plugin;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SettingsService.showLibraryObsidianVault.value = true;
      ui = PluginUiRegistry();
      vault = ObsidianVault();
      plugin = registerObsidianUi(vault, AppVaultSettings(), ui);
      await plugin.start();
    });
    tearDown(() async {
      SettingsService.showLibraryObsidianVault.value = true;
      await plugin.stop();
      await vault.dispose();
      ui.dispose();
    });
    Widget app([Locale locale = const Locale('ru')]) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => PluginUiScope(registry: ui, child: child!),
      home: const SettingsScreen(),
    );
    testWidgets('renders app bar with title', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('Настройки'), findsOneWidget);
    });

    testWidgets('renders section headers', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('ОСНОВНЫЕ'), findsOneWidget);
      expect(find.text('ПРЕДПОЧТЕНИЯ'), findsOneWidget);
      expect(find.text('ИНТЕГРАЦИЯ С OBSIDIAN'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('О СИСТЕМЕ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('О СИСТЕМЕ'), findsOneWidget);
    });

    testWidgets('renders theme toggle', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('Тёмная тема'), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
    });

    testWidgets('renders notifications toggle', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('Уведомления'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
    });

    testWidgets('renders language selector', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('Язык приложения'), findsOneWidget);
      expect(find.byIcon(Icons.language_outlined), findsOneWidget);
    });

    testWidgets('renders blur toggle', (tester) async {
      await tester.pumpWidget(app());

      await tester.scrollUntilVisible(
        find.text('Эффект размытия (Blur)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Эффект размытия (Blur)'), findsOneWidget);
      expect(find.byIcon(Icons.blur_on), findsOneWidget);
    });

    testWidgets('renders obsidian vault path row', (tester) async {
      await tester.pumpWidget(app());

      expect(find.text('Путь к хранилищу Obsidian (Vault)'), findsOneWidget);
      final row = find.ancestor(
        of: find.text('Путь к хранилищу Obsidian (Vault)'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: row, matching: find.text('Не указан')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(Icons.folder_open_outlined),
        ),
        findsOneWidget,
      );
      expect(find.text('Доски сфер'), findsNothing);
      expect(find.text('Markdown-заметки'), findsNothing);
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.edit_outlined)),
        findsOneWidget,
      );
    });

    testWidgets(
      'Obsidian path editor follows the language and keeps its draft',
      (tester) async {
        await tester.pumpWidget(app());
        await tester.tap(find.text('Путь к хранилищу Obsidian (Vault)'));
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        await tester.enterText(field, 'Notes/Личное');

        await tester.pumpWidget(app(const Locale('en')));
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(
          find.descendant(
            of: dialog,
            matching: find.text('Obsidian vault path'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<TextField>(field).controller!.text,
          'Notes/Личное',
        );
        expect(find.widgetWithText(FilledButton, 'Save'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);
        expect(find.text('Not set'), findsOneWidget);
      },
    );

    testWidgets('renders about section', (tester) async {
      await tester.pumpWidget(app());

      // 'О программе' уходит за экран после добавления секции Obsidian.
      await tester.scrollUntilVisible(
        find.text('О программе'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('О программе'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });

    testWidgets(
      'Obsidian panel switch persists and restores the saved choice',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'library_show_obsidian_vault': false,
        });
        await SettingsService.init();
        await tester.pumpWidget(app());
        final toggle = find.widgetWithText(
          SwitchListTile,
          'Показывать Obsidian Vault',
        );
        await tester.scrollUntilVisible(
          toggle,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(SettingsService.showLibraryObsidianVault.value, isTrue);
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'library_show_obsidian_vault',
          ),
          isTrue,
        );
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(SettingsService.showLibraryObsidianVault.value, isFalse);
        SettingsService.showLibraryObsidianVault.value = true;
        await SettingsService.init();
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      },
    );
  });
}
