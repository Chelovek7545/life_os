import 'package:life_os/core/theme/app_theme_by_claude.dart';
import 'package:plugin_ui/plugin_ui.dart';
import 'package:flutter/material.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/main_screen.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/graph_ui_delegate.dart';

class MyApp extends StatelessWidget {
  final DependencyContainer diContainer;

  const MyApp({super.key, required this.diContainer});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale?>(
    valueListenable: SettingsService.locale,
    child: MainScreen(diContainer: diContainer),
    builder: (context, locale, home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Life OS',
      locale: locale,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        AppGraphUiDelegate(),
        AppGraphCanvasDelegate(),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      scrollBehavior: const AppScrollBehavior(

      ),
      //      themeMode: ThemeMode.dark,
      theme: AppTheme.darkTheme,
      // ThemeData(

      //   colorScheme: ColorScheme.fromSeed(
      //     brightness: Brightness.dark,
      //     seedColor:   Colors.deepPurple),
      //   useMaterial3: true,
      // ),
      // darkTheme: ThemeData(
      //   brightness: Brightness.dark,
      //   primaryColor: Colors.black,
      //   scaffoldBackgroundColor: Colors.black,
      //   colorScheme: const ColorScheme.dark(primary: Colors.indigo),
      // ),
      builder: (context, child) =>
          PluginUiScope(registry: diContainer.ui, child: child!),
      home: home,
    ),
  );
}
