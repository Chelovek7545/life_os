import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Uint8List csv(String value) =>
      Uint8List.fromList(utf8.encode('Name,Value\n$value,42'));

  test('concurrent and repeated reads share decoded workbook data', () async {
    final cache = CanvasAttachmentCache();
    addTearDown(cache.dispose);
    var reads = 0;
    final bytes = Completer<Uint8List>();
    Future<Uint8List> read(String _) {
      reads++;
      return bytes.future;
    }

    final first = cache.load('sheet.csv', read);
    final second = cache.load('sheet.csv', read);
    expect(identical(first, second), isTrue);
    bytes.complete(csv('before'));
    final content = await first;
    expect(content, isNotNull);
    expect(await second, same(content));
    expect(await cache.load('sheet.csv', read), same(content));
    expect(reads, 1);
  });

  test('file revision and reader identity invalidate cached data', () async {
    final cache = CanvasAttachmentCache();
    addTearDown(cache.dispose);
    var reads = 0;
    Future<Uint8List> read(String _) async {
      reads++;
      return csv('one');
    }

    Future<Uint8List> otherRead(String _) async {
      reads++;
      return csv('other');
    }

    final first = await cache.load(
      'sheet.csv',
      read,
      modifiedAt: DateTime(2026, 12, 1),
    );
    expect(
      await cache.load('sheet.csv', read, modifiedAt: DateTime(2026, 12, 1)),
      same(first),
    );
    expect(
      await cache.load('sheet.csv', read, modifiedAt: DateTime(2026, 12, 2)),
      isNot(same(first)),
    );
    expect(
      await cache.load(
        'sheet.csv',
        otherRead,
        modifiedAt: DateTime(2026, 12, 1),
      ),
      isNot(same(first)),
    );
    expect(reads, 3);
    cache.clear();
    await cache.load('sheet.csv', read, modifiedAt: DateTime(2026, 12, 1));
    expect(reads, 4);
  });

  test(
    'least recently used entries are evicted and large content is not retained',
    () async {
      final cache = CanvasAttachmentCache(maxEntries: 2);
      addTearDown(cache.dispose);
      var reads = 0;
      Future<Uint8List> read(String path) async {
        reads++;
        return csv(path);
      }

      final first = await cache.load('one.csv', read);
      await cache.load('two.csv', read);
      expect(await cache.load('one.csv', read), same(first));
      await cache.load('three.csv', read);
      await cache.load('two.csv', read);
      expect(reads, 4);
      final small = CanvasAttachmentCache(maxBytes: 1);
      addTearDown(small.dispose);
      await small.load('large.csv', read);
      await small.load('large.csv', read);
      expect(reads, 6);
    },
  );

  test(
    'invalidated pending reads cannot overwrite their replacement',
    () async {
      final cache = CanvasAttachmentCache();
      addTearDown(cache.dispose);
      final requests = <Completer<Uint8List>>[];
      Future<Uint8List> read(String _) {
        final request = Completer<Uint8List>();
        requests.add(request);
        return request.future;
      }

      final old = cache.load('sheet.csv', read);
      cache.invalidate('sheet.csv');
      final current = cache.load('sheet.csv', read);
      requests[1].complete(csv('new'));
      final latest = await current;
      requests[0].complete(csv('old'));
      expect(await old, isNot(same(latest)));
      expect(await cache.load('sheet.csv', read), same(latest));
      expect(requests, hasLength(2));
    },
  );

  test('failed reads are retried instead of cached', () async {
    final cache = CanvasAttachmentCache();
    addTearDown(cache.dispose);
    var reads = 0;
    Future<Uint8List> read(String _) async {
      if (++reads == 1) throw const FormatException('unavailable');
      return csv('restored');
    }

    await expectLater(cache.load('sheet.csv', read), throwsFormatException);
    expect(await cache.load('sheet.csv', read), isNotNull);
    expect(reads, 2);
  });
}
