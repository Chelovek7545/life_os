import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:projects_api/projects_api.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import '../../../support/project_resources_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DependencyContainer app;
  late Project project;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'pulse-project-resources-',
    );
    app = await createResourceTestApp(p.join(directory.path, 'Pulse'));
    project = Project.create(name: 'Ремонт');
    await app.projectsRepository.addProject(project);
  });
  tearDown(() async {
    await app.dispose();
    expect(p.isWithin(Directory.systemTemp.path, directory.path), isTrue);
    await directory.delete(recursive: true);
  });

  test(
    'moving an attachment preserves project identity, pins and open Canvas references',
    () async {
      final api = app.projectResourcesRepository;
      final bytes = Uint8List.fromList(utf8.encode('a,b\n1,2'));
      final resource = await api.importResource(
        project.id,
        'budget.csv',
        bytes,
      );
      await api.setResourcePinned(project.id, resource, true);
      final board = await api.createProjectCanvas(project.id);
      final model = await app.pulseScreenViewModel.openCanvas(
        app.pulseScreenViewModel.canvases.firstWhere(
          (entry) => entry.id == board.id,
        ),
      );
      addTearDown(model.dispose);
      expect(
        model.notes.any(
          (note) => p.equals(note.source?.path ?? '', resource.path),
        ),
        isTrue,
      );
      final storage = app.graphStorageRepository;
      final referringNote = await storage.createNote(
        'Budget reference',
        '[Budget](../Attachments/budget.csv)',
      );
      final folder = await storage.createAttachmentFolder(
        storage.attachmentsPath,
        'Research',
      );
      final original = (await storage.listAttachments()).single;
      final moved = await storage.moveAttachment(original, folder);
      expect(
        await File(referringNote.absolutePath).readAsString(),
        '[Budget](../Attachments/Research/budget.csv)',
      );
      await model.flush();
      final current = (await api.resourcesForProject(
        project.id,
      )).singleWhere((item) => item.id == resource.id);
      expect(current.path, moved.path);
      expect(current.available, isTrue);
      expect(await api.pinnedResourceIds(project.id), contains(resource.key));
      expect(await File(resource.path).exists(), isFalse);
      expect(await storage.readAttachment(moved.path), bytes);
      expect(
        model.notes.any(
          (note) => p.equals(note.source?.path ?? '', moved.path),
        ),
        isTrue,
      );
      await model.flush();
      final session = await storage.openCatalogCanvas(board.id);
      final raw = await session.read();
      expect(raw, isNot(contains('Attachments/budget.csv')));
      expect(raw, contains('Attachments/Research/budget.csv'));
      final destinationConflict = await storage.importAttachment(
        'budget.csv',
        Uint8List.fromList([7, 42]),
      );
      await expectLater(
        storage.moveAttachment(destinationConflict, folder),
        throwsA(isA<FileSystemException>()),
      );
      expect(await storage.readAttachment(moved.path), bytes);
      expect(await storage.readAttachment(destinationConflict.path), [7, 42]);
      final renamed = await storage.renameResourceFolder(
        ResourceFolderKind.attachments,
        folder,
        'Renamed',
      );
      await model.flush();
      final newPath = p.join(renamed, 'budget.csv');
      expect(
        await File(referringNote.absolutePath).readAsString(),
        '[Budget](../Attachments/Renamed/budget.csv)',
      );
      expect(
        (await api.resourcesForProject(
          project.id,
        )).singleWhere((item) => item.id == resource.id).path,
        newPath,
      );
      expect(
        model.notes.any((note) => p.equals(note.source?.path ?? '', newPath)),
        isTrue,
      );
      expect(await api.pinnedResourceIds(project.id), contains(resource.key));
    },
  );

  test(
    'moving an external attachment reference leaves its source untouched',
    () async {
      final storage = app.graphStorageRepository;
      final external = File(p.join(directory.path, 'outside.txt'));
      await external.writeAsString('Original external file');
      final original = await storage.linkAttachment(
        'outside.txt',
        external.path,
      );
      final folder = await storage.createAttachmentFolder(
        storage.attachmentsPath,
        'References',
      );
      final moved = await storage.moveAttachment(original, folder);
      expect(moved.path, external.path);
      expect(moved.directory, folder);
      expect(moved.linked, isTrue);
      expect(await external.readAsString(), 'Original external file');
      expect(await File(original.libraryPath!).exists(), isFalse);
      expect(
        (await storage.listAttachments()).single.libraryPath,
        moved.libraryPath,
      );
      await expectLater(
        storage.moveAttachment(moved, directory.path),
        throwsArgumentError,
      );
    },
  );

  test(
    'file, YAML and canvas metadata are combined without storing note links in SQLite',
    () async {
      final api = app.projectResourcesRepository;
      final file = await api.importResource(
        project.id,
        'budget.csv',
        Uint8List.fromList(utf8.encode('a,b\n1,2')),
      );
      final note = await app.graphStorageRepository.createNote(
        'План',
        '---\nrating: 4.5\n---\nBody',
      );
      final noteItem = (await api.availableResources()).singleWhere(
        (r) => r.path == note.absolutePath,
      );
      await api.attachResource(project.id, noteItem);
      final canvas = await app.pulseScreenViewModel.createCanvas(
        title: 'Ideas',
      );
      final canvasItem = (await api.availableResources()).singleWhere(
        (r) => r.id == canvas.id,
      );
      await api.attachResource(project.id, canvasItem);
      final storage = app.graphStorageRepository;
      await storage.createLink(
        storage.linksState.rootPath,
        LinkMetadata(
          title: 'Research',
          url: 'https://example.com',
          projects: [project.id],
        ),
      );
      final resources = await api.resourcesForProject(project.id);
      expect(resources.map((r) => r.kind).toSet(), ResourceKind.values.toSet());
      expect(
        (await app.resourceLinksStore.links()).single.filePath,
        'Attachments/budget.csv',
      );
      final text = await app.graphStorageRepository.readContent(
        note.absolutePath,
      );
      expect(NoteProperties.parse(text).projects, [project.id]);
      expect(text, contains('rating: 4.5'));
      expect(text, endsWith('Body'));
      expect(app.pulseScreenViewModel.canvases.single.projectIds, [project.id]);
      await api.detachResource(project.id, file);
      expect(await File(file.path).exists(), isTrue);
    },
  );

  test(
    'switching the Pulse root preserves a registered file ID and project links',
    () async {
      final api = app.projectResourcesRepository;
      final original = await api.importResource(
        project.id,
        'root.csv',
        Uint8List.fromList(utf8.encode('a,b\n1,2')),
      );
      final nextRoot = p.join(directory.path, 'OtherPulse');
      await api.setResourcePinned(project.id, original, true);
      await app.graphStorageRepository.selectTarget(
        GraphStorageTarget(mode: GraphStorageMode.local, localPath: nextRoot),
      );
      await api.flush();
      final next = (await api.resourcesForProject(project.id)).single;
      expect(next.id, original.id);
      expect(await api.pinnedResourceIds(project.id), {next.key});
      expect(p.isWithin(nextRoot, next.path), isTrue);
      expect(await File(next.path).readAsString(), 'a,b\n1,2');
      expect(await File(original.path).exists(), isTrue);
    },
  );

  test(
    'editing projects of an open canvas preserves a pending node move',
    () async {
      final api = app.projectResourcesRepository;
      final canvas = await api.createProjectCanvas(project.id);
      final summary = app.pulseScreenViewModel.canvases.single;
      final session = await app.graphStorageRepository.openCatalogCanvas(
        canvas.id,
      );
      final before =
          jsonDecode((await session.read())!) as Map<String, dynamic>;
      final previousX = (before['nodes'] as List).single['x'];
      final graph = await app.pulseScreenViewModel.openCanvas(summary);
      final second = Project.create(name: 'Другой проект');
      await app.projectsRepository.addProject(second);
      graph.moveNode(project.id, 100, 90);
      graph.commitMove(project.id, 100, 90);
      await api.attachResource(second.id, canvas);
      await graph.flush();
      final after = jsonDecode((await session.read())!) as Map<String, dynamic>;
      expect((after['nodes'] as List).single['x'], isNot(previousX));
      expect(after['pulse']['projects'], containsAll([project.id, second.id]));
      await graph.dispose();
    },
  );

  test(
    'project canvas extends without duplicates or moving existing cards; copy shares files',
    () async {
      final api = app.projectResourcesRepository;
      final file = await api.importResource(
        project.id,
        'budget.csv',
        Uint8List.fromList(utf8.encode('a,b\n1,2')),
      );
      final canvas = await api.createProjectCanvas(project.id);
      final session = await app.graphStorageRepository.openCatalogCanvas(
        canvas.id,
      );
      final initial =
          jsonDecode((await session.read())!) as Map<String, dynamic>;
      final originals = {
        for (final node in initial['nodes'] as List) node['id']: node,
      };
      expect(originals.length, 2);
      final child = Project.create(
        name: 'Подпроект',
        parentProjectId: project.id,
      );
      await app.projectsRepository.addProject(child);
      await api.extendProjectCanvas(project.id, canvas.id);
      await api.extendProjectCanvas(project.id, canvas.id);
      final expanded =
          jsonDecode((await session.read())!) as Map<String, dynamic>;
      final nodes = expanded['nodes'] as List;
      expect(nodes, hasLength(3));
      for (final node in nodes) {
        final before = originals[node['id']];
        if (before != null) {
          for (final key in ['x', 'y', 'width', 'height']) {
            expect(node[key], before[key]);
          }
        }
      }
      final copy = await api.copyResource(project.id, canvas);
      expect(copy.id, isNot(canvas.id));
      final copied =
          jsonDecode(
                (await (await app.graphStorageRepository.openCatalogCanvas(
                  copy.id,
                )).read())!,
              )
              as Map<String, dynamic>;
      expect(copied['nodes'], expanded['nodes']);
      expect(await app.graphStorageRepository.listAttachments(), hasLength(1));
      expect(await File(file.path).exists(), isTrue);
    },
  );

  test(
    'project deletion cleans file metadata and keeps all source files',
    () async {
      final api = app.projectResourcesRepository;
      final note = await app.graphStorageRepository.createNote('План', 'Body');
      final noteItem = (await api.availableResources()).singleWhere(
        (r) => r.path == note.absolutePath,
      );
      await api.attachResource(project.id, noteItem);
      final canvas = await api.createProjectCanvas(project.id);
      final storage = app.graphStorageRepository;
      final link = await storage.createLink(
        storage.linksState.rootPath,
        LinkMetadata(
          title: 'Linked resource',
          url: 'https://example.com',
          projects: [project.id],
        ),
      );
      final cleaned = app.pulseScreenViewModel.canvasesStream.firstWhere(
        (boards) => boards.length == 1 && boards.single.projectIds.isEmpty,
      );
      await app.projectsRepository.deleteProject(project.id);
      await cleaned.timeout(const Duration(seconds: 5));
      await api.flush();
      expect(
        NoteProperties.parse(
          await app.graphStorageRepository.readContent(note.absolutePath),
        ).projects,
        isEmpty,
      );
      expect(
        (await app.pulseScreenViewModel.canvasStore!.openCatalogCanvas(
          canvas.id,
        )).path,
        canvas.path,
      );
      expect(app.pulseScreenViewModel.canvases.single.projectIds, isEmpty);
      expect(await File(note.absolutePath).exists(), isTrue);
      expect(await File(canvas.path).exists(), isTrue);
      expect(await File(link.path).exists(), isTrue);
      expect(
        LinkMetadata.parse(await File(link.path).readAsString()).projects,
        isEmpty,
      );
    },
  );

  test(
    'invalid imports register their original path and do not copy bytes',
    () async {
      final original = File(p.join(directory.path, 'broken.png'));
      await original.writeAsBytes([1, 2, 3]);
      final item = await app.projectResourcesRepository.importResource(
        project.id,
        'broken.png',
        Uint8List.fromList([1, 2, 3]),
        originalPath: original.path,
      );
      expect(item.path, original.path);
      final files = await app.graphStorageRepository.listAttachments();
      expect(files.single.linked, isTrue);
      expect(
        await File(
          p.join(app.graphStorageRepository.attachmentsPath, 'broken.png'),
        ).exists(),
        isFalse,
      );
    },
  );

  test(
    'project note creation links YAML; pins survive reopening the app',
    () async {
      final note = await app.projectResourcesRepository.createProjectNote(
        project.id,
        'New resource',
      );
      final text = await app.graphStorageRepository.readContent(note.path);
      expect(NoteProperties.parse(text).projects, [project.id]);
      await app.projectResourcesRepository.setResourcePinned(
        project.id,
        note,
        true,
      );
      final root = p.join(directory.path, 'Pulse');
      await app.dispose();
      app = await createResourceTestApp(root);
      await app.projectsRepository.addProject(project);
      expect(
        await app.projectResourcesRepository.pinnedResourceIds(project.id),
        {note.key},
      );
      await app.projectResourcesRepository.setResourcePinned(
        project.id,
        note,
        false,
      );
      expect(
        await app.projectResourcesRepository.pinnedResourceIds(project.id),
        isEmpty,
      );
      expect(await File(note.path).exists(), isTrue);
    },
  );
}
