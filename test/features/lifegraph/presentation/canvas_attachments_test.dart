import 'dart:ui' as ui;
import 'dart:convert';
import 'dart:io';

import 'package:excel_community/excel_community.dart' as excel;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/canvas_attachment_preview.dart';
import 'package:life_os/features/lifegraph/presentation/life_graph_screen.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart';
import 'package:life_os/features/resources/presentation/widgets/canvas_attachments_panel.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/sync/data/sync_canvas_attachments.dart';
import 'package:lifegraph_plugin/canvas_board.dart';
import 'package:lifegraph_plugin/graph_storage_settings.dart';
import 'package:graph_canvas/graph_canvas.dart' as graph;
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

import '../../../support/test_app.dart';

late Uint8List _image;

Uint8List _workbook() {
  final book = excel.Excel.createExcel();
  book.rename('Sheet1', 'Бюджет');
  book['Бюджет'].appendRow([
    excel.TextCellValue('Расходы'),
    excel.IntCellValue(125),
  ]);
  book['План'].appendRow([excel.TextCellValue('Следующий месяц')]);
  return Uint8List.fromList(book.encode()!);
}

Uint8List _longTable(bool workbook) {
  final rows = [
    for (var row = 1; row <= 30; row++)
      [
        for (var col = 0; col < 8; col++)
          col == 0
              ? 'row$row'
              : col == 7
              ? 'right$row'
              : 'value$row-$col',
      ],
  ];
  if (!workbook) {
    return Uint8List.fromList(
      utf8.encode(rows.map((row) => row.join(',')).join('\n')),
    );
  }
  final book = excel.Excel.createExcel();
  for (final row in rows) {
    book['Sheet1'].appendRow([
      for (final value in row) excel.TextCellValue(value),
    ]);
  }
  return Uint8List.fromList(book.encode()!);
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var index = 0; index < 60; index++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
  }
  expect(finder, findsWidgets);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 160, 100),
      Paint()..color = const Color(0xFFFFB59C),
    );
    final drawing = recorder.endRecording();
    final picture = await drawing.toImage(160, 100);
    try {
      _image = (await picture.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    } finally {
      picture.dispose();
      drawing.dispose();
    }
  });
  late Directory temporary;
  late GraphStorageTarget previous;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('pulse_attachments_');
    previous = SettingsService.graphStorageTarget.value;
    SettingsService.graphStorageTarget.value = GraphStorageTarget(
      mode: GraphStorageMode.local,
      localPath: p.join(temporary.path, 'Pulse'),
    );
  });
  tearDown(() async {
    SettingsService.graphStorageTarget.value = previous;
    final actual = await temporary.resolveSymbolicLinks();
    final tempRoot = await Directory.systemTemp.resolveSymbolicLinks();
    if (!p.isWithin(tempRoot, actual)) {
      throw StateError('Invalid test directory');
    }
    await temporary.delete(recursive: true);
  });

  test('CSV preserves quoted cells, delimiters, newlines and Cyrillic', () {
    final comma = decodeCanvasCsv(
      Uint8List.fromList(
        utf8.encode(
          '\uFEFFИмя,Код,Комментарий\r\n"Иван, Петров",001,"Две\nстроки"\r\n',
        ),
      ),
    );
    expect(comma['CSV']![1], ['Иван, Петров', '001', 'Две\nстроки']);
    final semicolon = decodeCanvasCsv(
      Uint8List.fromList(utf8.encode('Название;Цена\n"Товар ""А""";12,50\n')),
    );
    expect(semicolon['CSV']![1], ['Товар "А"', '12,50']);
    final utf16 = Uint8List.fromList([
      255,
      254,
      for (final code in 'sep=;\r\nПлан;Сумма\r\nМай;25'.codeUnits) ...[
        code & 255,
        code >> 8,
      ],
    ]);
    expect(decodeCanvasCsv(utf16)['CSV']![1], ['Май', '25']);
  });

  testWidgets(
    'preview reuses cached files after unmount and reloads changed revisions',
    (tester) async {
      final cache = CanvasAttachmentCache();
      addTearDown(cache.dispose);
      var reads = 0;
      var text = 'original';
      Future<Uint8List> read(String _) async {
        reads++;
        return Uint8List.fromList(utf8.encode('Name\n$text'));
      }

      Future<void> mount(DateTime revision) => tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 300,
            child: CanvasAttachmentPreview(
              path: 'sheet.csv',
              read: read,
              cache: cache,
              modifiedAt: revision,
            ),
          ),
        ),
      );
      await mount(DateTime(2026, 12, 1));
      await _until(tester, find.text('original'));
      await tester.pumpWidget(const SizedBox());
      await mount(DateTime(2026, 12, 1));
      await _until(tester, find.text('original'));
      expect(reads, 1);
      text = 'changed';
      await mount(DateTime(2026, 12, 2));
      await _until(tester, find.text('changed'));
      expect(reads, 2);
      text = 'reloaded';
      cache.clear();
      await mount(DateTime(2026, 12, 2));
      await _until(tester, find.text('reloaded'));
      expect(reads, 3);
    },
  );

  testWidgets(
    'unsupported files and external links complete without exceptions or reads',
    (tester) async {
      var reads = 0;
      for (final (path, linked) in [
        ('outside/file.unknown', false),
        ('outside/image.png', true),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              width: 300,
              height: 200,
              child: CanvasAttachmentPreview(
                path: path,
                linked: linked,
                read: (_) async {
                  reads++;
                  return _image;
                },
              ),
            ),
          ),
        );
        final loader = tester.widget<FutureBuilder<Object?>>(
          find.descendant(
            of: find.byType(CanvasAttachmentPreview),
            matching: find.byType(FutureBuilder<Object?>),
          ),
        );
        await expectLater(loader.future, completion(isNull));
        await tester.pumpAndSettle();
        expect(find.text('Недопустимые данные'), findsOneWidget);
        expect(reads, 0);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'unsupported and corrupted files show compact invalid data cards',
    (tester) async {
      Future<void> mount(String path) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 120,
                height: 70,
                child: CanvasAttachmentPreview(
                  path: path,
                  read: (_) async => Uint8List.fromList([0, 1, 2]),
                ),
              ),
            ),
          ),
        ),
      );
      await mount('image.unknown');
      await _until(tester, find.text('Недопустимые данные'));
      await mount('broken.png');
      await _until(tester, find.text('Недопустимые данные'));
      await mount('broken.xlsx');
      await _until(tester, find.text('Недопустимые данные'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Explorer drops copy valid files and link invalid files at the camera position',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      final (app, model) = (await tester.runAsync(() async {
        final app = await createTestApp(enableObsidian: false);
        final board = await app.pulseScreenViewModel.createCanvas(
          title: 'Перетаскивание',
        );
        return (app, await app.pulseScreenViewModel.openCanvas(board));
      }))!;
      addTearDown(() => disposeTestApp(tester, app));
      await tester.pumpWidget(
        MaterialApp(home: LifeGraphScreen(viewModel: model)),
      );
      await tester.pumpAndSettle();
      final camera = tester
          .widget<graph.GraphView>(find.byType(graph.GraphView))
          .camera!;
      camera.zoomBy(1.7);
      await tester.pumpAndSettle();
      final dropPoint =
          tester.getCenter(find.byType(graph.GraphView)) + const Offset(95, 55);
      final expected = camera.scenePoint(dropPoint)!;
      final target = tester.widget<DropTarget>(
        find.byKey(const ValueKey('canvas-file-drop')),
      );
      expect(target.enable, isTrue);
      final data = Uint8List.fromList(utf8.encode('Название;Сумма\nПлан;42'));
      await tester.runAsync(() async {
        final csvFile = File(p.join(temporary.path, 'report.csv'));
        final unknownFile = File(p.join(temporary.path, 'photo.heic'));
        final brokenPhoto = File(p.join(temporary.path, 'broken.png'));
        final brokenWorkbook = File(p.join(temporary.path, 'broken.xlsx'));
        await csvFile.writeAsBytes(data);
        await unknownFile.writeAsBytes([1, 2]);
        await brokenPhoto.writeAsBytes([1, 2]);
        await brokenWorkbook.writeAsBytes([1, 2]);
        const channel = MethodChannel('desktop_drop');
        final messenger = tester.binding.defaultBinaryMessenger;
        final nativePoint = dropPoint * tester.view.devicePixelRatio;
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            MethodCall('entered', [nativePoint.dx, nativePoint.dy]),
          ),
          null,
        );
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            MethodCall('performOperation', [
              csvFile.path,
              unknownFile.path,
              brokenPhoto.path,
              brokenWorkbook.path,
            ]),
          ),
          null,
        );
        for (var index = 0; index < 200 && model.notes.length < 4; index++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await _until(tester, find.text('Недопустимые данные'));
      await _until(tester, find.text('42'));
      expect(model.notes.first.position, expected);
      expect(model.notes, hasLength(4));
      expect(model.notes[1].position, expected + const Offset(32, 32));
      expect(model.notes.first.source!.path, contains('Attachments'));
      expect(
        model.notes.skip(1).map((note) => note.source!.sourceId),
        everyElement('attachment-link'),
      );
      expect(model.notes[1].source!.path, p.join(temporary.path, 'photo.heic'));
      await tester.runAsync(() async {
        final root = app.graphStorageRepository.attachmentsPath;
        for (final name in ['photo.heic', 'broken.png', 'broken.xlsx']) {
          expect(await File(p.join(root, name)).exists(), isFalse);
          expect(await File(p.join(temporary.path, name)).readAsBytes(), [
            1,
            2,
          ]);
        }
      });
      var reloaded = false;
      final reloading = (() async {
        await model.flush();
        await model.reloadCanvasBoard();
        reloaded = true;
      })();
      for (var index = 0; index < 100 && !reloaded; index++) {
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(reloaded, isTrue);
      await reloading;
      expect(model.notes[1].source!.path, p.join(temporary.path, 'photo.heic'));
      expect(model.notes[2].source!.sourceId, 'attachment-link');
      final listed = (await tester.runAsync(
        app.graphStorageRepository.listAttachments,
      ))!;
      expect(
        listed.map((file) => file.kind),
        containsAll([
          CanvasAttachmentKind.spreadsheet,
          CanvasAttachmentKind.unsupported,
        ]),
      );
      expect(listed.where((file) => file.linked), hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'attachments are copied, catalogued and restored as Canvas file cards',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final storage = app.graphStorageRepository;
      final pulse = app.pulseScreenViewModel;
      final board = await pulse.createCanvas(title: 'Файлы');
      final model = await pulse.openCanvas(board);
      final photo = await model.addAttachment(
        'Фото.png',
        _image,
        const Offset(-240, 40),
      );
      final sheet = await model.addAttachment(
        'Бюджет.xlsx',
        _workbook(),
        const Offset(200, 80),
      );
      final duplicate = await storage.importAttachment('Фото.png', _image);
      expect(duplicate.name, 'Фото (1).png');
      expect(
        await storage.readAttachment(model.notes.first.source!.path),
        _image,
      );
      expect(await storage.listAttachments(), hasLength(3));
      final restored = decodeCanvasWorkbook(
        await storage.readAttachment(model.notes.last.source!.path),
      );
      expect(restored['Бюджет']!.single, ['Расходы', '125']);
      await expectLater(
        storage.importAttachment('../escape.png', _image),
        throwsArgumentError,
      );
      await model.flush();
      final file = File(
        p.join(temporary.path, 'Pulse', 'Boards', '${board.id}.canvas'),
      );
      final document = CanvasBoardDocument(await file.readAsString());
      expect(document.nodes.every((node) => node['type'] == 'file'), isTrue);
      expect(
        document.nodes.every(
          (node) => (node['file'] as String).startsWith('Attachments/'),
        ),
        isTrue,
      );
      await model.dispose();
      final reopened = await pulse.openCanvas(board);
      expect(reopened.notes.map((note) => note.id), [photo, sheet]);
      expect(reopened.notes.first.position, const Offset(-240, 40));
      expect(reopened.notes.every((note) => note.isReadOnly), isTrue);
      expect(
        reopened.notes.every((note) => note.source?.sourceId == 'attachment'),
        isTrue,
      );
      await reopened.removeCanvasSelection(const [], [photo]);
      expect(await File(reopened.notes.single.source!.path).exists(), isTrue);
      expect(await storage.listAttachments(), hasLength(3));
      await app.resourcesViewModel.refreshAttachments();
      expect(app.resourcesViewModel.attachments, hasLength(3));
      await reopened.dispose();
    },
  );

  test(
    'attachment folders retain empty directories and nested imports when root changes',
    () async {
      final app = await createTestApp(enableObsidian: false);
      addTearDown(app.dispose);
      final storage = app.graphStorageRepository;
      // Initialize the physical library without touching the user's Pulse.
      await app.pulseScreenViewModel.createCanvas(title: 'Folders');
      final root = storage.attachmentsPath;
      final folder = await storage.createAttachmentFolder(root, 'Research');
      final empty = await storage.createAttachmentFolder(folder, 'Empty');
      final imported = await storage.importAttachmentToFolder(
        folder,
        'Photo.png',
        _image,
      );
      final duplicate = await storage.importAttachmentToFolder(
        folder,
        'Photo.png',
        _image,
      );
      expect(duplicate.name, 'Photo (1).png');
      expect(await storage.readAttachment(imported.path), _image);
      final library = await storage.readAttachmentLibrary();
      expect(library.directories, containsAll([folder, empty]));
      expect(library.files.map((file) => file.path), contains(imported.path));
      expect(library.files.every((file) => file.directory == folder), isTrue);
      final transport = SyncCanvasAttachments(storage);
      final payloads = await transport.list();
      expect(payloads, hasLength(2));
      expect(await transport.read(payloads.first), _image);
      expect(await transport.localPath(payloads.first), startsWith(folder));
      await expectLater(
        storage.createAttachmentFolder(root, 'Research'),
        throwsA(isA<MarkdownNoteNameConflict>()),
      );
      await expectLater(
        storage.createAttachmentFolder(root, '../escape'),
        throwsArgumentError,
      );
      await expectLater(
        storage.createAttachmentFolder(temporary.path, 'Escape'),
        throwsArgumentError,
      );
      await expectLater(
        storage.importAttachmentToFolder(temporary.path, 'Escape.png', _image),
        throwsArgumentError,
      );
      expect(
        await File(p.join(temporary.path, 'Escape.png')).exists(),
        isFalse,
      );
      final nextRoot = p.join(temporary.path, 'NextPulse');
      await storage.selectTarget(
        GraphStorageTarget(mode: GraphStorageMode.local, localPath: nextRoot),
      );
      final next = await storage.readAttachmentLibrary();
      expect(
        next.directories,
        contains(p.join(nextRoot, 'Attachments', 'Research', 'Empty')),
      );
      expect(
        await storage.readAttachment(
          p.join(nextRoot, 'Attachments', 'Research', 'Photo.png'),
        ),
        _image,
      );
      expect(await File(imported.path).exists(), isTrue);
    },
  );

  for (final workbook in [false, true]) {
    testWidgets(
      'canvas ${workbook ? 'Excel' : 'CSV'} scrolls to the last row and preserves camera gestures',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final name = workbook ? 'rows.xlsx' : 'rows.csv';
        final (app, model, id) = (await tester.runAsync(() async {
          final app = await createTestApp(enableObsidian: false);
          final board = await app.pulseScreenViewModel.createCanvas(
            title: 'Полная таблица',
          );
          final model = await app.pulseScreenViewModel.openCanvas(board);
          final id = await model.addAttachment(
            name,
            _longTable(workbook),
            const Offset(200, 200),
          );
          return (app, model, id);
        }))!;
        addTearDown(() => disposeTestApp(tester, app));
        await tester.pumpWidget(
          MaterialApp(home: LifeGraphScreen(viewModel: model)),
        );
        final preview = find.byType(CanvasAttachmentPreview);
        await _until(tester, find.text('row1'));
        await tester.pumpAndSettle();
        final camera = tester
            .widget<graph.GraphView>(find.byType(graph.GraphView))
            .camera!;
        camera.focusCard(id, note: true);
        await tester.pumpAndSettle();
        final center = camera.viewportCenter;
        final position = model.notes.single.position;
        final cursor = tester.getCenter(preview) + const Offset(0, 30);
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: cursor,
            scrollDelta: const Offset(0, 2500),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('row30').hitTestable(), findsOneWidget);
        expect(camera.viewportCenter, center);
        expect(model.notes.single.position, position);
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: cursor,
            scrollDelta: const Offset(2500, 0),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('right30').hitTestable(), findsOneWidget);
        expect(camera.viewportCenter, center);
        final trackpad = TestPointer(41, PointerDeviceKind.trackpad);
        await tester.sendEventToBinding(trackpad.panZoomStart(cursor));
        await tester.sendEventToBinding(
          trackpad.panZoomUpdate(cursor, pan: const Offset(36, 18)),
        );
        await tester.sendEventToBinding(
          trackpad.panZoomUpdate(cursor, pan: const Offset(104, 52)),
        );
        await tester.sendEventToBinding(trackpad.panZoomEnd());
        await tester.pumpAndSettle();
        expect(camera.viewportCenter!.dx, lessThan(center!.dx));
        expect(camera.viewportCenter!.dy, lessThan(center.dy));
        expect(model.notes.single.position, position);
        await tester.dragFrom(
          tester.getCenter(find.text(name)),
          const Offset(80, 40),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(model.notes.single.position.dx, greaterThan(position.dx));
        expect(model.notes.single.position.dy, greaterThan(position.dy));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('canvas imports photos and Library previews Excel sheets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (app, model) = (await tester.runAsync(() async {
      final app = await createTestApp(enableObsidian: false);
      final board = await app.pulseScreenViewModel.createCanvas(
        title: 'Файлы на холсте',
      );
      return (app, await app.pulseScreenViewModel.openCanvas(board));
    }))!;
    addTearDown(() => disposeTestApp(tester, app));
    await tester.pumpWidget(
      MaterialApp(
        home: LifeGraphScreen(
          viewModel: model,
          pickAttachments: (_) async => [
            XFile.fromData(_image, path: 'Фото.png'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить карточку'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => tester.tap(find.text('Добавить фото')));
    await _until(tester, find.byType(CanvasAttachmentPreview));
    await _until(tester, find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(model.notes.single.source?.sourceId, 'attachment');

    await tester.runAsync(() async {
      await model.addAttachment(
        'Бюджет.xlsx',
        _workbook(),
        const Offset(250, 80),
      );
      await app.resourcesViewModel.refreshAttachments();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResourcesScreen(viewModel: app.resourcesViewModel),
        ),
      ),
    );
    final panel = find.byKey(const ValueKey('markdown-gallery'));
    final budgetPath = model.notes.last.source!.path;
    final budget = find.byKey(ValueKey('attachment:$budgetPath'));
    await tester.ensureVisible(panel);
    await _until(tester, find.text('Расходы'));
    await tester.tap(
      budget,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Путь к файлу'));
    await tester.pumpAndSettle();
    expect(find.text(budgetPath), findsOneWidget);
    expect(find.text('Скопировать путь'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(budget);
    await tester.pump();
    final dialog = find.byType(Dialog);
    await _until(
      tester,
      find.descendant(of: dialog, matching: find.text('Расходы')),
    );
    final plan = find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextButton, 'План'),
    );
    await _until(tester, plan);
    await tester.tap(plan);
    await _until(tester, find.text('Следующий месяц'));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 760);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CanvasAttachmentsPanel(viewModel: app.resourcesViewModel),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.byType(CanvasAttachmentsPanel));
    await _until(tester, find.text('Расходы'));
    expect(tester.takeException(), isNull);
  });
}
