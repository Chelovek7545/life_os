import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/dependency_container.dart';
import 'package:life_os/features/sync/data/sync_project_resources.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:projects_api/projects_api.dart';
import 'package:sync_plugin/sync_logic.dart';
import '../../support/project_resources_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(
    () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning,
  );
  late Directory directory;
  late DependencyContainer a, b;
  late Project project;
  late ProjectResource resource;
  Future<void> transfer(
    ResourceAttachmentTransfer source,
    ResourceAttachmentTransfer target,
  ) async {
    final existing = {for (final entry in await target.list()) entry.key};
    for (final entry in await source.list()) {
      if (!existing.contains(entry.key)) {
        await target.save(entry, await source.read(entry));
      }
    }
  }

  Future<void> exchange() async {
    await a.projectResourcesRepository.reconcileLocal();
    await b.projectResourcesRepository.reconcileLocal();
    await a.projectResourcesSync.reconcile();
    await b.projectResourcesSync.reconcile();
    await SyncEngine().exchange(a.taskSyncStore, b.taskSyncStore);
    final aFiles = ResourceAttachmentTransfer(a.projectResourcesSync);
    final bFiles = ResourceAttachmentTransfer(b.projectResourcesSync);
    await transfer(aFiles, bFiles);
    await transfer(bFiles, aFiles);
    await a.projectResourcesSync.reconcile(afterReceive: true);
    await b.projectResourcesSync.reconcile(afterReceive: true);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pulse-resource-sync-');
    a = await createResourceTestApp(
      p.join(directory.path, 'computer'),
      dataset: 'dataset',
    );
    b = await createResourceTestApp(
      p.join(directory.path, 'tablet'),
      dataset: 'dataset',
    );
    project = Project.create(name: 'Проект');
    await a.projectsRepository.addProject(project);
    resource = await a.projectResourcesRepository.importResource(
      project.id,
      'table.csv',
      Uint8List.fromList(utf8.encode('a,b\n1,2')),
    );
  });
  tearDown(() async {
    await a.dispose();
    await b.dispose();
    expect(p.isWithin(Directory.systemTemp.path, directory.path), isTrue);
    await directory.delete(recursive: true);
  });

  test(
    'bytes and links arrive with the same file ID and a localized path',
    () async {
      await exchange();
      final incoming = (await b.projectResourcesRepository.resourcesForProject(
        project.id,
      )).single;
      expect(incoming.id, resource.id);
      expect(incoming.path, isNot(resource.path));
      expect(
        p.isWithin(p.join(directory.path, 'tablet'), incoming.path),
        isTrue,
      );
      expect(await File(incoming.path).readAsString(), 'a,b\n1,2');
      await exchange();
      expect(await b.resourceLinksStore.links(), hasLength(1));
      expect(await b.resourceLinksStore.files(), hasLength(1));
    },
  );

  test(
    'legacy file, note and canvas pins sync with local paths; unpin and repin are idempotent',
    () async {
      final note = await a.projectResourcesRepository.createProjectNote(
        project.id,
        'Pinned note',
      );
      final canvas = await a.projectResourcesRepository.createProjectCanvas(
        project.id,
      );
      for (final item in [resource, note, canvas]) {
        await a.projectResourcesRepository.setResourcePinned(
          project.id,
          item,
          true,
        );
      }
      await exchange();
      final remoteNotePath = p.join(
        b.graphStorageRepository.graphMarkdownState.vaultPath,
        p.basename(note.path),
      );
      expect(await b.projectResourcesRepository.pinnedResourceIds(project.id), {
        resource.key,
        canvas.key,
        'note:$remoteNotePath',
      });
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        false,
      );
      await exchange();
      expect(
        await b.projectResourcesRepository.pinnedResourceIds(project.id),
        isNot(contains(resource.key)),
      );
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        true,
      );
      await exchange();
      final before = (await b.taskSyncStore.state()).heads.keys
          .where((key) => key.startsWith('resourcePin/'))
          .length;
      await exchange();
      expect(
        await b.projectResourcesRepository.pinnedResourceIds(project.id),
        contains(resource.key),
      );
      expect(
        (await b.taskSyncStore.state()).heads.keys.where(
          (key) => key.startsWith('resourcePin/'),
        ),
        hasLength(before),
      );
      expect(
        (await b.taskSyncStore.state()).heads.entries.where(
          (e) => e.key.startsWith('resourcePin/') && e.value.length > 1,
        ),
        isEmpty,
      );
    },
  );

  test(
    'independent pin edits on two devices merge without replacing the project set',
    () async {
      final copy = await a.projectResourcesRepository.copyResource(
        project.id,
        resource,
      );
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        true,
      );
      await exchange();
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        false,
      );
      await b.projectResourcesRepository.setResourcePinned(
        project.id,
        copy,
        true,
      );
      await exchange();
      expect(await a.projectResourcesRepository.pinnedResourceIds(project.id), {
        copy.key,
      });
      expect(await b.projectResourcesRepository.pinnedResourceIds(project.id), {
        copy.key,
      });
      expect(
        (await a.taskSyncStore.state()).heads.entries.where(
          (e) => e.key.startsWith('resourcePin/') && e.value.length > 1,
        ),
        isEmpty,
      );
    },
  );

  test(
    'unlink and reattach propagate without deleting bytes or duplicating links',
    () async {
      await exchange();
      final original = (await b.projectResourcesRepository.resourcesForProject(
        project.id,
      )).single;
      await a.projectResourcesRepository.detachResource(project.id, resource);
      await exchange();
      expect(
        await b.projectResourcesRepository.resourcesForProject(project.id),
        isEmpty,
      );
      expect(await File(original.path).exists(), isTrue);
      await a.projectResourcesRepository.attachResource(project.id, resource);
      await exchange();
      expect(
        (await b.projectResourcesRepository.resourcesForProject(
          project.id,
        )).single.id,
        resource.id,
      );
      expect(await b.taskSyncStore.readPending(), isEmpty);
    },
  );

  test(
    'concurrent pin edits use conflict resolution without resurrecting an unpin',
    () async {
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        true,
      );
      await exchange();
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        false,
      );
      await a.projectResourcesSync.reconcile();
      await b.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        false,
      );
      await b.projectResourcesSync.reconcile();
      await b.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        true,
      );
      await b.projectResourcesSync.reconcile();
      await exchange();
      final pin = SyncResourcePin(project.id, 'file', resource.id);
      final heads =
          (await a.taskSyncStore.state()).heads['resourcePin/${pin.id}']!;
      expect(heads, hasLength(2));
      final unpin = heads.singleWhere((head) => head.deleted);
      await a.taskSyncStore.resolve(
        unpin,
        heads.map((head) => head.id).toSet(),
      );
      await exchange();
      await exchange();
      expect(
        await a.projectResourcesRepository.pinnedResourceIds(project.id),
        isEmpty,
      );
      expect(
        await b.projectResourcesRepository.pinnedResourceIds(project.id),
        isEmpty,
      );
      expect(await b.taskSyncStore.readConflicts(), isEmpty);
    },
  );

  test(
    'content updates preserve shared membership and prior observed bytes',
    () async {
      final second = Project.create(name: 'Второй проект');
      await a.projectsRepository.addProject(second);
      await a.projectResourcesRepository.attachResource(second.id, resource);
      await exchange();
      await File(resource.path).writeAsString('a,b\n3,4');
      await exchange();
      final firstLink = (await b.projectResourcesRepository.resourcesForProject(
        project.id,
      )).single;
      final secondLink =
          (await b.projectResourcesRepository.resourcesForProject(
            second.id,
          )).single;
      expect(firstLink.id, resource.id);
      expect(firstLink.path, secondLink.path);
      expect(await File(firstLink.path).readAsString(), 'a,b\n3,4');
      final versions = await b.projectResourcesSync.knownVersions();
      expect(versions.map((v) => v.attachment.digest).toSet(), hasLength(2));
      for (final version in versions) {
        expect(await b.projectResourcesSync.snapshotBytes(version), isNotNull);
      }
      await exchange();
      expect(await b.resourceLinksStore.files(), hasLength(1));
    },
  );

  test(
    'independent copies with identical bytes stay different logical files',
    () async {
      final copy = await a.projectResourcesRepository.copyResource(
        project.id,
        resource,
      );
      expect(copy.id, isNot(resource.id));
      await exchange();
      final incoming = await b.projectResourcesRepository.resourcesForProject(
        project.id,
      );
      expect(incoming.map((r) => r.id).toSet(), {copy.id, resource.id});
      expect(incoming.map((r) => r.path).toSet(), hasLength(2));
    },
  );

  test(
    'concurrent file edits retain both byte versions until conflict resolution',
    () async {
      await exchange();
      final incoming = (await b.projectResourcesRepository.resourcesForProject(
        project.id,
      )).single;
      await File(resource.path).writeAsString('a,b\nleft,2');
      await File(incoming.path).writeAsString('a,b\nright,2');
      await exchange();
      final key = 'resourceFile/${resource.id}';
      final heads = (await a.taskSyncStore.readConflicts())[key]!;
      expect(heads, hasLength(2));
      for (final head in heads) {
        final version = SyncResourceFile.decode(head.payload!);
        final aBytes = await a.projectResourcesSync.snapshotBytes(version);
        final bBytes = await b.projectResourcesSync.snapshotBytes(version);
        expect(aBytes != null || bBytes != null, isTrue);
      }
      final chosen = heads.first;
      await a.taskSyncStore.resolve(chosen, heads.map((h) => h.id).toSet());
      await exchange();
      expect(await b.taskSyncStore.readConflicts(), isEmpty);
      final resolved = (await b.projectResourcesRepository.resourcesForProject(
        project.id,
      )).single;
      final version = SyncResourceFile.decode(chosen.payload!);
      expect(
        version.attachment.matches(await File(resolved.path).readAsBytes()),
        isTrue,
      );
    },
  );

  test(
    'project deletion synchronizes only unlinking and retains shared file',
    () async {
      final second = Project.create(name: 'Второй проект');
      await a.projectsRepository.addProject(second);
      await a.projectResourcesRepository.attachResource(second.id, resource);
      await a.projectResourcesRepository.setResourcePinned(
        project.id,
        resource,
        true,
      );
      await a.projectResourcesRepository.setResourcePinned(
        second.id,
        resource,
        true,
      );
      await exchange();
      await a.projectsRepository.deleteProject(project.id);
      await exchange();
      expect(await b.projectsRepository.getProjectById(project.id), isNull);
      expect(await b.resourceLinksStore.links(projectId: project.id), isEmpty);
      final surviving = (await b.projectResourcesRepository.resourcesForProject(
        second.id,
      )).single;
      expect(surviving.id, resource.id);
      expect(await File(surviving.path).exists(), isTrue);
      expect(await b.taskSyncStore.readPending(), isEmpty);
      expect(
        await b.projectResourcesRepository.pinnedResourceIds(project.id),
        isEmpty,
      );
      expect(await b.projectResourcesRepository.pinnedResourceIds(second.id), {
        resource.key,
      });
    },
  );
}
