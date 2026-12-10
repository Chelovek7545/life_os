import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/projects/presentation/widgets/project_resources_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:life_os/core/theme/app_theme.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'package:life_os/features/projects/presentation/widgets/project_resource_browser.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';

class _Resources extends Fake implements ProjectResourcesApi {
  final changes = StreamController<void>.broadcast();
  List<ProjectResource> items = [
    const ProjectResource(
      id: 'image',
      kind: ResourceKind.file,
      title: 'Фото',
      path: '/Pulse/Attachments/photo.png',
      projectIds: ['p'],
      fileType: ResourceFileType.image,
    ),
    const ProjectResource(
      id: 'note',
      kind: ResourceKind.note,
      title: 'Заметка',
      path: '/Pulse/Notes/note.md',
      projectIds: ['p'],
    ),
    const ProjectResource(
      id: 'board',
      kind: ResourceKind.canvas,
      title: 'Доска',
      path: '/Pulse/Boards/board.canvas',
      projectIds: ['p'],
    ),
  ];
  String? detached;
  String? extended;
  final importedProjects = <String>[];
  final pinned = <String>{};
  @override
  Future<Set<String>> pinnedResourceIds(String projectId) async => {...pinned};
  @override
  Future<void> setResourcePinned(
    String projectId,
    ProjectResource resource,
    bool pin,
  ) async {
    if (pin) {
      pinned.add(resource.key);
    } else {
      pinned.remove(resource.key);
    }
    changes.add(null);
  }

  @override
  Stream<void> watchResources() => changes.stream;
  @override
  Future<List<ProjectResource>> resourcesForProject(String projectId) async =>
      items;
  @override
  Future<void> detachResource(
    String projectId,
    ProjectResource resource,
  ) async {
    detached = resource.id;
    items = items.where((r) => r.id != resource.id).toList();
    changes.add(null);
  }

  @override
  Future<void> extendProjectCanvas(String projectId, String canvasId) async {
    extended = canvasId;
  }

  @override
  Future<ProjectResource> createProjectNote(
    String projectId,
    String title,
  ) async {
    final note = ProjectResource(
      id: 'created',
      kind: ResourceKind.note,
      title: title,
      path: '/Pulse/Notes/new.md',
      projectIds: [projectId],
    );
    items.add(note);
    changes.add(null);
    return note;
  }

  @override
  Future<ProjectResource> importResource(
    String projectId,
    String name,
    Uint8List bytes, {
    String? originalPath,
  }) async {
    importedProjects.add(projectId);
    return ProjectResource(
      id: name,
      kind: ResourceKind.file,
      title: name,
      path: name,
      projectIds: [projectId],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (Platform.environment['RESOURCE_PREVIEW_PATH'] != null) {
      await (FontLoader(
            'Inter',
          )..addFont(rootBundle.load('fonts/Inter-VariableFont_opsz,wght.ttf')))
          .load();
      await (FontLoader('SpaceGrotesk')..addFont(
            rootBundle.load('fonts/SpaceGrotesk-VariableFont_wght.ttf'),
          ))
          .load();
      final icons = File(
        'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (await icons.exists()) {
        await (FontLoader('MaterialIcons')..addFont(
              icons.readAsBytes().then((b) => ByteData.sublistView(b)),
            ))
            .load();
      }
    }
  });
  testWidgets(
    'project tabs keep their geometry; resource controls live in the tabs row',
    (tester) async {
      final api = _Resources();
      addTearDown(api.changes.close);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = Project.create(name: 'Project');
      api.items = [
        ProjectResource(
          id: 'a',
          kind: ResourceKind.note,
          title: 'Alpha',
          path: '/Pulse/Notes/a.md',
          modifiedAt: DateTime(2026, 1, 1),
        ),
        ProjectResource(
          id: 'z',
          kind: ResourceKind.note,
          title: 'Zulu',
          path: '/Pulse/Notes/z.md',
          modifiedAt: DateTime(2026, 1, 3),
        ),
        ProjectResource(
          id: 'm',
          kind: ResourceKind.note,
          title: 'Middle',
          path: '/Pulse/Notes/m.md',
          modifiedAt: DateTime(2026, 1, 2),
        ),
      ];
      for (final width in [340.0, 760.0]) {
        await tester.binding.setSurfaceSize(Size(width, 1000));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(width < 400 ? 1.6 : 1)),
              child: child!,
            ),
            home: Scaffold(
              body: ProjectDetailsPanel(
                tree: ProjectTree([project], []),
                projectId: project.id,
                onClose: () {},
                onEdit: (_) {},
                onOpenTask: (_) {},
                onTaskStatus: (_, _) async {},
                notesBuilder: (_, id) => ProjectResourcesPanel(
                  api: api,
                  projectId: id,
                  onOpenNote: (_) async {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final tabs = find.byKey(const ValueKey('projects.details.tabs'));
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.1')));
        await tester.pumpAndSettle();
        final taskTabs = tester.getRect(tabs);
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.3')));
        await tester.pumpAndSettle();
        expect(tester.getRect(tabs), taskTabs);
        final browser = find.byType(ProjectResourceBrowser);
        final search = find.descendant(
          of: browser,
          matching: find.byType(TextField),
        );
        final sort = find.byKey(const ValueKey('resources.view.sort'));
        final mode = find.byKey(const ValueKey('resources.view.mode'));
        expect(find.descendant(of: browser, matching: sort), findsNothing);
        expect(
          tester.getTopLeft(sort).dy,
          lessThan(tester.getTopLeft(search).dy),
        );
        expect(tester.getSize(sort).width, tester.getSize(sort).height);
        expect(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('resources.sidebar.toggle')),
              )
              .dx,
          lessThan(tester.getTopLeft(search).dx),
        );
        // A fresh project panel begins in grid mode; return to it between widths.
        final modeButton = tester.widget<IconButton>(mode);
        if (modeButton.tooltip == 'Сетка') {
          await tester.tap(mode);
          await tester.pumpAndSettle();
        }
        await tester.tap(mode);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: browser, matching: find.byType(SliverGrid)),
          findsNothing,
        );
        await tester.tap(sort);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Название'));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('Alpha')).dy,
          lessThan(tester.getTopLeft(find.text('Middle')).dy),
        );
        expect(
          tester.getTopLeft(find.text('Middle')).dy,
          lessThan(tester.getTopLeft(find.text('Zulu')).dy),
        );
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.2')));
        await tester.pumpAndSettle();
        expect(tester.getRect(tabs), taskTabs);
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.3')));
        await tester.pumpAndSettle();
        expect(tester.widget<IconButton>(mode).tooltip, 'Сетка');
        expect(tester.getRect(tabs), taskTabs);
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'resource sidebar toggles; cards scroll under the stationary blurred search',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final oldBlur = SettingsService.hasBlur.value;
      SettingsService.hasBlur.value = true;
      addTearDown(() => SettingsService.hasBlur.value = oldBlur);
      final api = _Resources();
      addTearDown(api.changes.close);
      api.items = [
        for (var i = 0; i < 16; i++)
          ProjectResource(
            id: 'n$i',
            kind: ResourceKind.note,
            title: 'Resource $i',
            path: '/Pulse/Notes/$i.md',
            tags: const ['work'],
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          theme: AppTheme.darkTheme,
          scrollBehavior: const AppScrollBehavior(
            stretchOverscroll: false,
            showScrollbar: false,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProjectResourcesPanel(
              api: api,
              projectId: 'p',
              onOpenNote: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Теги'), findsOneWidget);
      final search = find.byType(TextField);
      final top = tester.getTopLeft(search).dy;
      expect(
        tester.getTopLeft(find.byType(CustomScrollView)).dy,
        lessThanOrEqualTo(top),
      );
      final filter = tester.widget<BackdropFilter>(
        find.byKey(const ValueKey('resources.search.blur')),
      );
      expect(filter.enabled, isTrue);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(search).dy, top);
      expect(
        find.byKey(const ValueKey('resources.header.gradient')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('resources.sidebar.toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Теги'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('resources.sidebar.toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Теги'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'browser categories, tags, views and pinning use real resources',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1120, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Resources();
      addTearDown(api.changes.close);
      api.items = [
        ProjectResource(
          id: 'note',
          kind: ResourceKind.note,
          title: 'План релиза',
          path: '/Pulse/Notes/release.md',
          tags: const ['release', 'mobile'],
          modifiedAt: DateTime(2026, 12, 10),
          previewText: 'Подготовить обновление приложения',
        ),
        ProjectResource(
          id: 'board',
          kind: ResourceKind.canvas,
          title: 'Рабочая доска',
          path: '/Pulse/Boards/board.canvas',
          modifiedAt: DateTime(2026, 12, 9),
          canvasPreview: {
            'nodes': [
              for (var i = 0; i < 5; i++)
                {
                  'id': 'n$i',
                  'type': 'text',
                  'text': 'Card',
                  'x': i * 200,
                  'y': i.isEven ? 0 : 160,
                  'width': 140,
                  'height': 90,
                },
            ],
            'edges': [
              for (var i = 0; i < 4; i++)
                {'id': 'e$i', 'fromNode': 'n$i', 'toNode': 'n${i + 1}'},
            ],
          },
        ),
        const ProjectResource(
          id: 'pdf',
          kind: ResourceKind.file,
          title: 'Техническое задание.pdf',
          path: '/Pulse/brief.pdf',
        ),
        const ProjectResource(
          id: 'table',
          kind: ResourceKind.file,
          title: 'Roadmap 0.5.0',
          path: '/Pulse/roadmap.csv',
          fileType: ResourceFileType.table,
        ),
        const ProjectResource(
          id: 'image',
          kind: ResourceKind.file,
          title: 'architecture.png',
          path: '/Pulse/architecture.png',
          fileType: ResourceFileType.image,
        ),
      ];
      api.pinned.add('canvas:board');
      final capture = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          theme: AppTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RepaintBoundary(
              key: capture,
              child: ProjectResourcesPanel(
                api: api,
                projectId: 'p',
                onOpenNote: (_) async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Закреплённые'), findsOneWidget);
      final previewPath = Platform.environment['RESOURCE_PREVIEW_PATH'];
      if (previewPath != null) {
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(previewPath).parent.create(recursive: true);
          await File(previewPath).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('Документы (PDF)').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('file:pdf')), findsOneWidget);
      expect(find.byKey(const ValueKey('note:note')), findsNothing);
      await tester.tap(find.text('Все ресурсы').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('# release').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note:note')), findsOneWidget);
      expect(find.byKey(const ValueKey('file:pdf')), findsNothing);
      await tester.tap(find.text('# release').first);
      await tester.tap(find.byTooltip('Список'));
      await tester.pumpAndSettle();
      final note = find.byKey(const ValueKey('note:note'));
      await tester.ensureVisible(note);
      await tester.tap(
        find.descendant(
          of: note,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Закрепить'));
      await tester.pumpAndSettle();
      expect(api.pinned, contains('note:note'));
      await tester.binding.setSurfaceSize(const Size(760, 800));
      await tester.pumpAndSettle();
      expect(find.text('Теги'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(const Size(340, 620));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.7)),
            child: child!,
          ),
          home: Scaffold(
            body: ProjectResourcesPanel(
              api: api,
              projectId: 'p',
              onOpenNote: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a file picker cannot attach to a newly selected project', (
    tester,
  ) async {
    final api = _Resources();
    final picker = Completer<List<XFile>>();
    addTearDown(api.changes.close);
    Widget panel(String projectId) => MaterialApp(
      locale: const Locale('ru'),
      theme: ThemeData.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ProjectResourcesPanel(
          api: api,
          projectId: projectId,
          onOpenNote: (_) async {},
          pickFiles: () => picker.future,
        ),
      ),
    );
    await tester.pumpWidget(panel('p'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить файл'));
    await tester.pump();
    await tester.pumpWidget(panel('other'));
    picker.complete([
      XFile.fromData(
        Uint8List.fromList('a,b\n1,2'.codeUnits),
        name: 'data.csv',
      ),
    ]);
    await tester.pumpAndSettle();
    expect(api.importedProjects, isEmpty);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new note action opens the created project note', (tester) async {
    final api = _Resources();
    addTearDown(api.changes.close);
    ProjectResource? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ProjectResourcesPanel(
            api: api,
            projectId: 'p',
            onOpenNote: (note) async => opened = note,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Новая заметка'), findsNothing);
    expect(find.text('Новый канвас'), findsNothing);
    expect(find.text('Добавить фото'), findsNothing);
    expect(find.text('Добавить таблицу'), findsNothing);
    expect(find.text('Загрузить файл'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('resource.add')));
    await tester.pumpAndSettle();
    for (final icon in [
      Icons.description_outlined,
      Icons.share_outlined,
      Icons.image_outlined,
      Icons.table_chart_outlined,
      Icons.file_upload_outlined,
      Icons.add_link_outlined,
    ]) {
      expect(
        find.descendant(
          of: find.byType(PopupMenuItem<String>),
          matching: find.byIcon(icon),
        ),
        findsOneWidget,
      );
    }
    await tester.tap(find.text('Новая заметка'));
    // The operation indicator keeps animating while the title dialog is open.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Идея',
    );
    await tester.tap(find.text('Создать'));
    await tester.pumpAndSettle();
    expect(opened?.title, 'Идея');
    expect(opened?.projectIds, ['p']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'project resources renders all types, opens notes and unlinks without deleting',
    (tester) async {
      final api = _Resources();
      String? opened;
      addTearDown(api.changes.close);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          theme: ThemeData.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProjectResourcesPanel(
              api: api,
              projectId: 'p',
              onOpenNote: (resource) async {
                opened = resource.id;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Фото'), findsOneWidget);
      expect(find.text('Заметка'), findsOneWidget);
      expect(find.text('Доска'), findsOneWidget);
      await tester.tap(find.text('Заметка'));
      await tester.pumpAndSettle();
      expect(opened, 'note');
      final card = find.byKey(const ValueKey('file:image'));
      await tester.tap(
        find.descendant(
          of: card,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отвязать от проекта'));
      await tester.pumpAndSettle();
      expect(api.detached, 'image');
      expect(find.text('Фото'), findsNothing);
      expect(find.text('Заметка'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'canvas menu exposes explicit project extension; narrow layout has no overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(310, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Resources();
      addTearDown(api.changes.close);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          theme: ThemeData.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProjectResourcesPanel(
              api: api,
              projectId: 'p',
              onOpenNote: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('canvas:board'));
      await tester.scrollUntilVisible(
        card,
        250,
        scrollable: find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      );
      await Scrollable.ensureVisible(tester.element(card), alignment: .6);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: card,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Дополнить из проекта'));
      await tester.pumpAndSettle();
      expect(api.extended, 'board');
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Android resource opener uses document-aware channel for a local file',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('pulse/graph_files');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'openLocal');
        expect(call.arguments, {
          'path': '/data/user/0/com.pulse.life_os/app_flutter/Pulse/video.mp4',
        });
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      expect(
        await const AndroidGraphFiles().openFile(
          '/data/user/0/com.pulse.life_os/app_flutter/Pulse/video.mp4',
        ),
        isTrue,
      );
    },
  );
}
