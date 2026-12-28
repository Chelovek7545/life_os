import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';

const _title = ValueKey('resource-note-title');
const _input = ValueKey('resource-note-title-input');
const _body = ValueKey('resource-note-body');
const _confirm = ValueKey('resource-note-title-confirm');
const _save = ValueKey('resource-note-save');

Widget editor({
  Future<String> Function(String, String)? rename,
  Future<void> Function(String, String)? save,
  VoidCallback? close,
  Stream<NotePathChange>? pathChanges,
  GlobalKey<MarkdownNoteEditorState>? editorKey,
  double textScale = 1,
}) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: MarkdownNoteEditor(
      key: editorKey,
      embedded: true,
      title: 'Original',
      path: '/Notes/Original.md',
      initialContent: 'Saved body',
      startEditing: true,
      onRename: rename,
      onSave: save,
      onClosed: close,
      pathChanges: pathChanges,
    ),
  ),
);

void main() {
  for (final (width, scale) in [(1100.0, 1.0), (360.0, 1.7)]) {
    testWidgets('title edits inline and Escape cancels at $width / $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var renames = 0;
      var closed = false;
      await tester.pumpWidget(
        editor(
          textScale: scale,
          rename: (path, title) async {
            renames++;
            return '/Notes/$title.md';
          },
          save: (_, _) async {},
          close: () => closed = true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_body), 'Unsaved body');
      final bodyController = tester
          .widget<TextField>(find.byKey(_body))
          .controller!;
      final selection = bodyController.selection;
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      await tester.tap(find.byKey(_title));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      final input = tester.widget<TextField>(find.byKey(_input));
      expect(input.focusNode!.hasFocus, isTrue);
      expect(
        input.controller!.selection,
        const TextSelection(baseOffset: 0, extentOffset: 8),
      );
      await tester.enterText(find.byKey(_input), 'Cancelled');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(_input), findsNothing);
      expect(find.byKey(_title), findsOneWidget);
      expect(renames, 0);
      expect(closed, isFalse);
      expect(bodyController.text, 'Unsaved body');
      expect(bodyController.selection, selection);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('rename errors stay inline and the same draft can be retried', (
    tester,
  ) async {
    final requests = <(String, String)>[];
    final key = GlobalKey<MarkdownNoteEditorState>();
    await tester.pumpWidget(
      editor(
        editorKey: key,
        save: (_, _) async {},
        rename: (path, title) async {
          requests.add((path, title));
          if (title == 'Taken') throw const MarkdownNoteNameConflict();
          if (title == 'Invalid/') {
            throw MarkdownNoteRenameValidation(
              MarkdownNoteRenameProblem.invalidName,
            );
          }
          return '/Notes/$title.md';
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_body), 'Unsaved body');
    await tester.tap(find.byKey(_title));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_input), '');
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(find.byKey(_confirm)).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNull);
    for (final (title, error) in [
      ('Taken', 'В этой папке уже есть заметка с таким названием.'),
      ('Invalid/', 'Укажите допустимое имя файла без пути.'),
    ]) {
      await tester.enterText(find.byKey(_input), title);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining(error), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(_input)).controller!.text,
        title,
      );
      expect(
        tester.widget<TextField>(find.byKey(_input)).focusNode!.hasFocus,
        isTrue,
      );
      expect(key.currentState!.path, '/Notes/Original.md');
      expect(find.byType(AlertDialog), findsNothing);
    }
    await tester.enterText(find.byKey(_input), '  Renamed  ');
    await tester.tap(find.byKey(_confirm));
    await tester.pumpAndSettle();
    expect(requests, [
      ('/Notes/Original.md', 'Taken'),
      ('/Notes/Original.md', 'Invalid/'),
      ('/Notes/Original.md', 'Renamed'),
    ]);
    expect(key.currentState!.path, '/Notes/Renamed.md');
    expect(find.byKey(_input), findsNothing);
    expect(find.widgetWithText(InkWell, 'Renamed'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(_body)).controller!.text,
      'Unsaved body',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Save waits for rename and writes the body to the new path', (
    tester,
  ) async {
    final rename = Completer<String>();
    final saved = <(String, String)>[];
    final changes = StreamController<NotePathChange>.broadcast(sync: true);
    final key = GlobalKey<MarkdownNoteEditorState>();
    await tester.pumpWidget(
      editor(
        editorKey: key,
        pathChanges: changes.stream,
        rename: (_, _) => rename.future,
        save: (path, body) async => saved.add((path, body)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_body), 'Unsaved body');
    await tester.tap(find.byKey(_title));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_input), 'Renamed');
    await tester.tap(find.byKey(_save));
    await tester.pump();
    expect(saved, isEmpty);
    expect(tester.widget<TextField>(find.byKey(_input)).enabled, isFalse);
    expect(await key.currentState!.requestClose(), isFalse);
    changes.add(
      const NotePathChange('/Notes/Original.md', '/Notes/Renamed.md'),
    );
    rename.complete('/Notes/Renamed.md');
    await tester.pumpAndSettle();
    expect(saved, [('/Notes/Renamed.md', 'Unsaved body')]);
    expect(find.byKey(_input), findsNothing);
    expect(find.byKey(const ValueKey('resource-note-unsaved')), findsNothing);
    expect(find.byKey(_body), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await changes.close();
  });

  testWidgets('pending title survives fullscreen and close offers to save it', (
    tester,
  ) async {
    var closed = false;
    final renamed = <String>[];
    final saved = <String>[];
    await tester.pumpWidget(
      editor(
        rename: (_, title) async {
          renamed.add(title);
          return '/Notes/$title.md';
        },
        save: (path, _) async => saved.add(path),
        close: () => closed = true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_title));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_input), 'Pending');
    final controller = tester.widget<TextField>(find.byKey(_input)).controller!;
    controller.selection = const TextSelection.collapsed(offset: 3);
    final fullscreen = find.byKey(const ValueKey('resource-note-fullscreen'));
    await tester.tap(fullscreen);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byKey(_input)).controller,
      same(controller),
    );
    expect(controller.text, 'Pending');
    expect(controller.selection.baseOffset, 3);
    await tester.tap(fullscreen);
    await tester.pumpAndSettle();
    expect(controller.text, 'Pending');
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('unsaved-changes-dialog')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Сохранить').last);
    await tester.pumpAndSettle();
    expect(renamed, ['Pending']);
    expect(saved, ['/Notes/Pending.md']);
    expect(closed, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('read-only notes keep their title as text', (tester) async {
    await tester.pumpWidget(editor());
    await tester.pumpAndSettle();
    expect(find.byKey(_title), findsNothing);
    expect(find.byKey(_input), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.text('Original'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
