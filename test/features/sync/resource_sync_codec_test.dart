import 'dart:typed_data';

import 'package:projects_api/projects_api.dart';
import 'package:sync_plugin/sync_logic.dart';
import 'package:test/test.dart';

void main() {
  final project = Project.create(name: 'Owner');
  final file = SyncResourceFile(
    'file-id',
    'table',
    SyncAttachment('data.csv', SyncAttachment.digestOf(Uint8List(0)), 0),
  );
  final link = SyncResourceLink(file.id, 'project', project.id);
  SyncRevision revision(
    String id,
    String type,
    String entityId,
    String? payload, {
    List<String> parents = const [],
    int schema = 13,
  }) => SyncRevision(
    id: id,
    deviceId: 'peer',
    entityType: type,
    entityId: entityId,
    payload: payload,
    parents: parents,
    schemaVersion: schema,
  );
  final fileRevision = revision('file', 'resourceFile', file.id, file.encode());
  final linkRevision = revision('link', 'resourceLink', link.id, link.encode());
  final ownerRevision = revision(
    'project',
    'project',
    project.id,
    HierarchySyncCodec.project(project),
  );

  test('pins require schema 14, portable paths and an existing project', () {
    final pin = SyncResourcePin(project.id, 'note', 'Folder/Note.md');
    final r = revision('pin', 'resourcePin', pin.id, pin.encode(), schema: 14);
    expect(SyncResourcePin(project.id, 'note', 'folder/note.md').id, pin.id);
    expect(SyncResourcePin.decode(pin.encode()).encode(), pin.encode());
    expect(
      () => SyncResourcePin(project.id, 'note', '../outside.md'),
      throwsFormatException,
    );
    expect(
      () => revision('old-pin', 'resourcePin', pin.id, pin.encode()).validate(),
      throwsFormatException,
    );
    expect(SyncGraph([r]).pending, contains(r.id));
    expect(SyncGraph([r, ownerRevision]).pending, isEmpty);
  });

  test('resource payloads reject unknown fields and require schema 13', () {
    expect(SyncResourceFile.decode(file.encode()).encode(), file.encode());
    expect(SyncResourceLink.decode(link.encode()).encode(), link.encode());
    expect(
      () => SyncResourceFile.decode(
        file.encode().replaceFirst('{', '{"unknown":true,'),
      ),
      throwsFormatException,
    );
    expect(
      () => SyncResourceLink.decode(
        link.encode().replaceFirst('"${link.id}"', '"incorrect"'),
      ),
      throwsFormatException,
    );
    expect(
      () => revision(
        'old',
        'resourceFile',
        file.id,
        file.encode(),
        schema: 12,
      ).validate(),
      throwsFormatException,
    );
  });

  test(
    'a link waits for both its file and owner, regardless of arrival order',
    () {
      expect(SyncGraph([linkRevision]).pending, contains('link'));
      expect(SyncGraph([fileRevision, linkRevision]).pending, contains('link'));
      expect(
        SyncGraph([ownerRevision, linkRevision]).pending,
        contains('link'),
      );
      final complete = SyncGraph([linkRevision, fileRevision, ownerRevision]);
      expect(complete.pending, isEmpty);
      expect(complete.applied, contains('link'));
    },
  );

  test(
    'known owner deletion permits cleanup; unlinking permits reattachment',
    () {
      final deleted = revision(
        'project-deleted',
        'project',
        project.id,
        null,
        parents: ['project'],
      );
      final unlink = revision(
        'unlinked',
        'resourceLink',
        link.id,
        null,
        parents: ['link'],
      );
      final removed = SyncGraph([
        fileRevision,
        linkRevision,
        ownerRevision,
        deleted,
        unlink,
      ]);
      expect(removed.pending, isEmpty);
      expect(removed.winner(linkRevision.key)!.deleted, isTrue);
      final reattached = SyncGraph([
        fileRevision,
        linkRevision,
        ownerRevision,
        unlink,
        revision(
          'reattached',
          'resourceLink',
          link.id,
          link.encode(),
          parents: ['unlinked'],
        ),
      ]);
      expect(reattached.pending, isEmpty);
      expect(reattached.winner(linkRevision.key)!.deleted, isFalse);
    },
  );
}
