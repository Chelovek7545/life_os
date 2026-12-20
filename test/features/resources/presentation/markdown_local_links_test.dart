import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_local_link_picker.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'markdown_saved_links_test.dart' show openLink, document;

final sourcePath = p.join(p.absolute('Pulse'), 'Notes', 'Source.md');
final targetPath = p.join(p.dirname(sourcePath), 'Research', 'Target #1.md');
final attachmentPath = p.join(
  p.dirname(p.dirname(sourcePath)),
  'Attachments',
  'Budget #1 (2026) %.csv',
);

Widget app({
  Future<List<CanvasAttachment>> Function()? files,
  required List<String> opened,
  String initialContent = '',
  Stream<NotePathChange>? pathChanges,
  GlobalKey<MarkdownNoteEditorState>? editorKey,
  VoidCallback? onClosed,
  Future<void> Function(String, String)? onSave,
}) => MaterialApp(
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: MarkdownNoteEditor(
      key: editorKey,
      title: 'Source',
      path: sourcePath,
      initialContent: initialContent,
      startEditing: true,
      embedded: true,
      onSave: onSave ?? (_, _) async {},
      pathChanges: pathChanges,
      onClosed: onClosed,
      noteSuggestions: () => [
        VaultNote(
          absolutePath: targetPath,
          relativePath: 'Research/Target #1.md',
          title: 'Target note',
          modifiedAt: DateTime(2026),
        ),
      ],
      fileSuggestions: files,
      onOpenLocalLink: (path) async {
        opened.add(path);
      },
    ),
  ),
);

void main() {
  testWidgets(
    'open drafts, selections and undo/redo follow target and source moves without becoming dirty',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final changes = StreamController<NotePathChange>.broadcast(sync: true);
      final key = GlobalKey<MarkdownNoteEditorState>();
      var closed = false;
      await tester.pumpWidget(
        app(
          opened: [],
          editorKey: key,
          initialContent: '[Target](Research/Target%20%231.md)',
          pathChanges: changes.stream,
          onClosed: () => closed = true,
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(
        field,
        '[Target](Research/Target%20%231.md) edited',
      );
      final controller = document(tester) as MarkdownSourceController;
      final nextTarget = p.join(p.dirname(targetPath), 'Renamed.md');
      final nextSource = p.join(p.dirname(sourcePath), 'Other', 'Source.md');
      changes.add(NotePathChange(targetPath, nextTarget));
      changes.add(NotePathChange(sourcePath, nextSource));
      changes.add(NotePathChange(sourcePath, nextSource));
      await tester.pumpAndSettle();
      expect(key.currentState!.path, nextSource);
      expect(controller.text, '[Target](../Research/Renamed.md) edited');
      expect(controller.selection.extentOffset, controller.text.length);
      controller.undo();
      expect(controller.text, '[Target](../Research/Renamed.md)');
      controller.redo();
      expect(controller.text, '[Target](../Research/Renamed.md) edited');
      controller.undo();
      await tester.pumpAndSettle();
      expect(await key.currentState!.requestClose(), isTrue);
      expect(closed, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await changes.close();
    },
  );

  testWidgets('a rename during saving rebases the saved baseline too', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final changes = StreamController<NotePathChange>.broadcast(sync: true);
    final gate = Completer<void>();
    final key = GlobalKey<MarkdownNoteEditorState>();
    await tester.pumpWidget(
      app(
        opened: [],
        editorKey: key,
        initialContent: '[Target](Research/Target%20%231.md)',
        pathChanges: changes.stream,
        onClosed: () {},
        onSave: (_, _) => gate.future,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Сохранить'));
    await tester.pump();
    changes.add(
      NotePathChange(targetPath, p.join(p.dirname(targetPath), 'New.md')),
    );
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(document(tester).text, '[Target](Research/New.md)');
    expect(await key.currentState!.requestClose(), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await changes.close();
  });
  for (final notes in [true, false]) {
    testWidgets(
      'local picker fits narrow screens and enlarged text, notes=$notes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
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
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showMarkdownLocalLinkPicker(
                    context,
                    notes: notes,
                    noteSuggestions: () => [],
                    fileSuggestions: () async => [],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Ничего не найдено'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  test(
    'relative file and note URLs preserve special characters and reject web URLs as paths',
    () {
      for (final target in [targetPath, attachmentPath]) {
        final address = localMarkdownAddress(target, sourcePath);
        expect(address, contains('%23'));
        expect(localMarkdownPath(address, sourcePath), p.normalize(target));
      }
      expect(localMarkdownPath('https://example.com', sourcePath), isNull);
      expect(localMarkdownPath('pulse-link:paper', sourcePath), isNull);
      final absolute = localMarkdownAddress(targetPath, '.new-note.md');
      expect(absolute, startsWith('file:'));
      expect(localMarkdownPath(absolute, sourcePath), p.normalize(targetPath));
    },
  );

  testWidgets(
    'a chosen note inserts immediately and opens from Preview and Ctrl-click',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final opened = <String>[];
      await tester.pumpWidget(app(opened: opened));
      await tester.pumpAndSettle();
      await openLink(tester);
      await tester.tap(find.byKey(const ValueKey('note-link-choose-note')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-local-link-search')),
        'Target',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(('note-local-link', targetPath))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-link-dialog')), findsNothing);
      expect(document(tester).text, '[Target note](Research/Target%20%231.md)');
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      tester
          .widget<Markdown>(
            find.byWidgetPredicate((widget) => widget is Markdown),
          )
          .onTapLink!('Target note', 'Research/Target%20%231.md', '');
      await tester.pumpAndSettle();
      expect(opened, [p.normalize(targetPath)]);
      await tester.tap(find.widgetWithText(TextButton, 'Live Preview'));
      await tester.pumpAndSettle();
      final editable = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final caret = editable.getLocalRectForCaret(
        const TextPosition(offset: 3),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.tapAt(editable.localToGlobal(caret.center));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(opened, [p.normalize(targetPath), p.normalize(targetPath)]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'files load lazily, retry a failed listing and insert relative URLs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var reads = 0;
      final opened = <String>[];
      await tester.pumpWidget(
        app(
          opened: opened,
          files: () async {
            if (++reads == 1) throw StateError('Unavailable');
            return [
              CanvasAttachment(
                path: attachmentPath,
                name: p.basename(attachmentPath),
                kind: CanvasAttachmentKind.spreadsheet,
                modifiedAt: DateTime(2026),
              ),
            ];
          },
        ),
      );
      await tester.pumpAndSettle();
      await openLink(tester);
      expect(reads, 0);
      await tester.tap(find.byKey(const ValueKey('note-link-choose-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-local-link-search')),
        'Budget',
      );
      await tester.pumpAndSettle();
      expect(reads, 2);
      await tester.tap(
        find.byKey(ValueKey(('note-local-link', attachmentPath))),
      );
      await tester.pumpAndSettle();
      final text = document(tester).text;
      expect(
        text,
        contains('../Attachments/Budget%20%231%20%282026%29%20%25.csv'),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
