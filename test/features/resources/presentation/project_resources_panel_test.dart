import 'dart:async';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/projects/presentation/widgets/project_resources_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';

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
