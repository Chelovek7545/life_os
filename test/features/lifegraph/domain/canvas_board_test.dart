import 'dart:convert';
import 'package:test/test.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/canvas_document.dart';

Map<String, Object?> card(String id, {String type = 'text', String? entity}) =>
    {
      'id': id,
      'type': type,
      'x': -100,
      'y': 200,
      'width': 300,
      'height': 170,
      if (type == 'text') 'text': 'external text',
      if (type == 'file') 'file': 'Notes/one.md',
      if (entity != null) 'pulse': {'entityId': entity, 'kind': 'task'},
    };

void main() {
  test('legacy hidden cards become removals without stored geometry', () {
    final geometry = {'x': 20, 'y': 30, 'width': 160, 'height': 60};
    final legacy = CanvasBoardDocument(
      jsonEncode({
        'nodes': [],
        'edges': [],
        'pulse': {
          'version': 1,
          'hiddenTasks': {
            'task': {...geometry, 'standalone': true},
          },
          'nodeGeometry': {'task': geometry},
        },
      }),
    );
    expect(legacy.removedTaskIds, {'task'});

    final rewritten = legacy.merge({
      'nodes': [],
      'edges': [],
      'pulse': {
        'version': 1,
        'removedTaskIds': ['task'],
      },
    });
    final board = CanvasBoardDocument(jsonEncode(rewritten));
    expect(board.removedTaskIds, {'task'});
    expect(board.entityGeometry, isEmpty);
    expect((board.data['pulse'] as Map).containsKey('hiddenTasks'), isFalse);
  });

  CanvasBoardDocument board(List nodes, [List edges = const []]) =>
      CanvasBoardDocument(
        jsonEncode({
          'nodes': nodes,
          'edges': edges,
          'customRoot': {'keep': true},
        }),
      );

  test(
    'reads markdown cards and files while retaining unsupported content',
    () {
      final document = board([
        card('text'),
        card('file', type: 'file'),
        card('entity', entity: 'uuid'),
        {...card('image', type: 'file'), 'file': 'pic.png'},
        {...card('heading', type: 'file'), 'subpath': '#one'},
      ]);
      final notes = document.notes((path) => '/vault/$path');
      expect(notes.map((n) => n.id), ['text', 'file', 'image', 'heading']);
      expect(notes[1].document.source!.path, '/vault/Notes/one.md');
      expect(notes[2].document.source!.sourceId, 'attachment');
      expect(notes[2].document.source!.path, '/vault/pic.png');
      expect(notes.last.document.source!.sourceId, 'unsupported');
      expect(notes.first.x, -100);
    },
  );
  test(
    'unknown nodes display as opaque cards and survive movement and saving',
    () {
      final document = board([
        {
          ...card('unknown', type: 'future-format'),
          'payload': {
            'version': 7,
            'data': [1, 2],
          },
        },
        {...card('broken'), 'text': 42, 'file': 'opaque', 'subpath': '#future'},
        {...card('file', type: 'file'), 'file': 'file.unrecognized'},
        {
          ...card('unsafe', type: 'file'),
          'file': '../outside.png',
          'text': {'caption': 'opaque'},
        },
      ]);
      String resolve(String path) {
        if (path.contains('..')) throw ArgumentError('Unsafe path');
        return '/vault/$path';
      }

      final notes = document.notes(resolve);
      expect(notes.map((note) => note.document.source!.sourceId), [
        'unsupported',
        'unsupported',
        'attachment',
        'unsupported',
      ]);
      final generated = createCanvasDocument(
        entities: [],
        notes: notes,
        filePath: (path) => path.substring('/vault/'.length),
        metadata: {},
      );
      ((generated['nodes'] as List).first as Map)['x'] = 360;
      final result = document.merge(generated);
      final saved = CanvasBoardDocument(jsonEncode(result));
      expect(saved.nodes.map((node) => node['id']), [
        'unknown',
        'broken',
        'file',
        'unsafe',
      ]);
      expect(saved.nodes.first['type'], 'future-format');
      expect(saved.nodes.first['x'], 360);
      expect(saved.nodes.first['payload'], {
        'version': 7,
        'data': [1, 2],
      });
      expect(saved.nodes[1]['text'], 42);
      expect(saved.nodes[1], document.nodes[1]);
      expect(saved.nodes[3]['file'], '../outside.png');
      expect(saved.nodes[3], document.nodes[3]);
      expect(
        saved.notes(resolve).map((note) => note.document.source!.sourceId),
        ['unsupported', 'unsupported', 'attachment', 'unsupported'],
      );
      final removed = saved.merge({'nodes': [], 'edges': []});
      expect(removed['nodes'], isEmpty);
    },
  );
  test(
    'merges known cards by entity UUID and keeps unknown fields and edges',
    () {
      final document = board(
        [
          {...card('obsidian-id', entity: 'uuid'), 'custom': 42},
          card('group', type: 'group'),
          card('sticker'),
        ],
        [
          {
            'id': 'user-edge',
            'fromNode': 'group',
            'toNode': 'obsidian-id',
            'label': 'keep',
          },
        ],
      );
      final merged = document.merge({
        'nodes': [
          card('pulse:uuid', entity: 'uuid'),
          {...card('note:sticker'), 'text': 'edited'},
        ],
        'edges': [],
        'pulse': {'version': 1},
      });
      expect((merged['nodes'] as List).map((n) => n['id']), [
        'obsidian-id',
        'group',
        'sticker',
      ]);
      expect((merged['nodes'] as List).first['custom'], 42);
      expect((merged['nodes'] as List).last['text'], 'edited');
      expect((merged['edges'] as List).single['label'], 'keep');
      expect(merged['customRoot'], {'keep': true});
    },
  );
  test('deleted note removes incident edges but preserves unrelated ones', () {
    final document = board(
      [card('sticker'), card('group', type: 'group')],
      [
        {'id': 'removed', 'fromNode': 'sticker', 'toNode': 'group'},
        {'id': 'kept', 'fromNode': 'group', 'toNode': 'group'},
      ],
    );
    final result = document.merge({'nodes': [], 'edges': []});
    expect((result['nodes'] as List).single['id'], 'group');
    expect((result['edges'] as List).single['id'], 'kept');
  });

  test(
    'managed groups retain Obsidian fields and only lose their own links',
    () {
      final document = board(
        [
          card('sticker'),
          {
            ...card('pulse:frame', type: 'group'),
            'label': 'План',
            'color': '2',
            'background': 'image.png',
          },
        ],
        [
          {'id': 'frame-link', 'fromNode': 'sticker', 'toNode': 'pulse:frame'},
        ],
      );
      final generated = {
        'nodes': [card('note:sticker')],
        'edges': [],
      };
      final updated = document.merge(
        generated,
        groups: [
          {
            ...card('pulse:frame', type: 'group'),
            'x': 20,
            'label': 'Обновлённый план',
          },
        ],
      );
      expect(
        (updated['nodes'] as List).first,
        containsPair('background', 'image.png'),
      );
      expect((updated['nodes'] as List).first, containsPair('color', '2'));
      expect((updated['nodes'] as List).first, containsPair('x', 20));
      expect(updated['edges'], hasLength(1));
      final removed = document.merge(generated, groups: []);
      expect((removed['nodes'] as List).single['id'], 'sticker');
      expect(removed['edges'], isEmpty);
    },
  );
  test(
    'external snapshots restore their link and can return to a file card',
    () {
      final document = board([
        {
          ...card('external'),
          'pulse': {
            'noteId': 'external',
            'externalPath': '/vault/one.md',
            'custom': 1,
          },
        },
      ]);
      final note = document
          .notes((_) => throw StateError('Not relative'))
          .single;
      expect(note.document.source!.path, '/vault/one.md');
      expect(note.text, 'external text');
      final merged = document.merge({
        'nodes': [
          {
            ...card('note:external', type: 'file'),
            'pulse': {'noteId': 'external'},
          },
        ],
        'edges': [],
      });
      final file = (merged['nodes'] as List).single;
      expect(file['pulse'].containsKey('externalPath'), isFalse);
      expect(file['pulse']['custom'], 1);
      expect(file.containsKey('text'), isFalse);
      expect(
        CanvasBoardDocument(
          jsonEncode(merged),
        ).notes((p) => '/vault/$p').single.document.source!.path,
        '/vault/Notes/one.md',
      );
    },
  );
  test('hierarchy endpoints are mapped to actual Obsidian card IDs', () {
    final document = board([
      card('a', entity: 'one'),
      card('b', entity: 'two'),
    ]);
    final result = document.merge({
      'nodes': [
        card('pulse:one', entity: 'one'),
        card('pulse:two', entity: 'two'),
      ],
      'edges': [
        {
          'id': 'pulse-hierarchy:one:two',
          'fromNode': 'pulse:one',
          'toNode': 'pulse:two',
        },
      ],
    });
    expect((result['edges'] as List).single['fromNode'], 'a');
    expect((result['edges'] as List).single['toNode'], 'b');
  });
  test('invalid documents fail before any write', () {
    expect(() => CanvasBoardDocument('not json'), throwsFormatException);
    expect(() => board([card('a'), card('a')]), throwsFormatException);
    expect(
      () => board([card('a', entity: 'one'), card('b', entity: 'one')]),
      throwsFormatException,
    );
    expect(
      () => board([
        {...card('a'), 'width': 0},
      ]),
      throwsFormatException,
    );
  });
  test('future extensions and foreign sphere documents are rejected', () {
    final document = board([]);
    document.data['pulse'] = {'version': 2, 'sphereId': 'one'};
    expect(() => document.validateScope('one'), throwsFormatException);
    document.data['pulse'] = {'version': 1, 'sphereId': 'two'};
    expect(() => document.validateScope('one'), throwsFormatException);
  });
}
