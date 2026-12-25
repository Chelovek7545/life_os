import 'package:plugin_ui/plugin_ui.dart';
import 'package:flutter/material.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/main_screen.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:life_os/l10n/graph_ui_delegate.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:life_os/core/updates/update_scope.dart';
import 'package:life_os/core/updates/windows_update_service.dart';

class MyApp extends StatefulWidget {
  final DependencyContainer diContainer;

  const MyApp({super.key, required this.diContainer});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _UpdateRoutes extends NavigatorObserver {
  final routes = <Route<dynamic>>{};
  bool get hasPopup => routes.any((route) => route is PopupRoute);
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    routes.remove(oldRoute);
    if (newRoute != null) routes.add(newRoute);
  }
}

class _MyAppState extends State<MyApp> {
  DependencyContainer get diContainer => widget.diContainer;
  final _navigator = GlobalKey<NavigatorState>();
  final _routes = _UpdateRoutes();
  final _updates = WindowsUpdateService();

  @override
  void initState() {
    super.initState();
    _updates.prepareForUpdate = _prepareUpdate;
    _updates.shutdownForUpdate = _shutdownForUpdate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updates.initialize(SettingsService.locale.value?.languageCode);
      }
    });
  }

  Future<bool> _prepareUpdate() async {
    final context = _navigator.currentContext;
    if (context == null || !mounted) return false;
    final l10n = context.l10n;
    final blocked = _routes.hasPopup || !_updates.canInstall;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.updatesInstallTitle),
        content: Text(
          blocked ? l10n.updatesCloseEditors : l10n.updatesInstallPrompt,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          if (!blocked)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.updatesInstall),
            ),
        ],
      ),
    );
    if (accepted != true ||
        !mounted ||
        !_updates.canInstall ||
        _routes.hasPopup) {
      return false;
    }
    _updates.lockInteraction();
    try {
      await diContainer.flushForUpdate();
      return true;
    } catch (error, stack) {
      _updates.unlockInteraction();
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(l10n.updatesSaveError),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.close),
              ),
            ],
          ),
        );
      }
      return false;
    }
  }

  Future<void> _shutdownForUpdate() async {
    try {
      await diContainer.dispose();
    } catch (error, stack) {
      _updates.unlockInteraction();
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      final context = _navigator.currentContext;
      if (context != null && context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(context.l10n.updatesShutdownError),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.close),
              ),
            ],
          ),
        );
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale?>(
    valueListenable: SettingsService.locale,
    child: MainScreen(diContainer: diContainer),
    builder: (context, locale, home) => MaterialApp(
      navigatorKey: _navigator,
      navigatorObservers: [_routes],
      debugShowCheckedModeBanner: false,
      title: 'Life OS',
      locale: locale,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        AppGraphUiDelegate(),
        AppGraphCanvasDelegate(),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      scrollBehavior: const AppScrollBehavior(),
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
      builder: (context, child) => PluginUiScope(
        registry: diContainer.ui,
        child: UpdateScope(
          service: _updates,
          child: ListenableBuilder(
            listenable: _updates,
            builder: (context, _) => Stack(
              fit: StackFit.expand,
              children: [
                ExcludeFocus(excluding: _updates.locked, child: child!),
                if (_updates.locked) ...[
                  const ModalBarrier(dismissible: false, color: Colors.black54),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
      home: home,
    ),
  );
}
