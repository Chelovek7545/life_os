import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/l10n/app_localizations.dart';

const _body = ValueKey('resource-note-body');
const _save = ValueKey('resource-note-save');
const _fullscreen = ValueKey('resource-note-fullscreen');

Widget editor({
  Future<void> Function(String, String)? save,
  Future<String> Function(String, String)? create,
  String title = 'Note',
}) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: MarkdownNoteEditor(
      embedded: true,
      title: title,
      path: '/Notes/Note.md',
      initialContent: 'Saved body',
      startEditing: true,
      onSave: save,
      onCreate: create,
    ),
  ),
);

Future<void> saveShortcut(WidgetTester tester, {bool meta = false}) async {
  final modifier = meta
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
  await tester.sendKeyUpEvent(modifier);
  await tester.pumpAndSettle();
}

void main() {
  for (final meta in [false, true]) {
    for (final fullscreen in [false, true]) {
      testWidgets(
        '${meta ? 'Cmd' : 'Ctrl'}+S saves in every mode, fullscreen $fullscreen',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 900));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final saved = <(String, String)>[];
          await tester.pumpWidget(
            editor(save: (path, text) async => saved.add((path, text))),
          );
          await tester.pumpAndSettle();
          if (fullscreen) {
            await tester.tap(find.byKey(_fullscreen));
            await tester.pumpAndSettle();
          }
          final state = tester.state(find.byType(MarkdownNoteEditor));
          final controller = tester
              .widget<TextField>(find.byKey(_body))
              .controller!;
          for (final mode in [
            'Live Preview',
            'Редактирование',
            'Две панели',
            'Предпросмотр',
          ]) {
            await tester.tap(find.widgetWithText(TextButton, mode));
            await tester.pumpAndSettle();
            final text = 'Changed in $mode';
            if (mode == 'Предпросмотр') {
              controller.text = text;
            } else {
              await tester.enterText(find.byKey(_body), text);
            }
            await tester.pumpAndSettle();
            await saveShortcut(tester, meta: meta);
            expect(saved.lastOrNull, ('/Notes/Note.md', text));
            expect(tester.state(find.byType(MarkdownNoteEditor)), same(state));
            expect(
              tester.widget<FilledButton>(find.byKey(_save)).onPressed,
              isNull,
            );
            final count = saved.length;
            await saveShortcut(tester, meta: meta);
            expect(
              saved.length,
              count,
              reason: 'Unchanged notes are not written',
            );
          }
          expect(saved.length, 4);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'save shortcut ignores repeats during writing and retries errors',
    (tester) async {
      final writing = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        editor(
          save: (_, _) async {
            calls++;
            if (calls == 1) {
              await writing.future;
              throw StateError('Write failed');
            }
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_body), 'Unsaved body');
      await saveShortcut(tester);
      expect(calls, 1);
      await saveShortcut(tester);
      expect(calls, 1);
      writing.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('Write failed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('resource-note-unsaved')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(_body));
      await saveShortcut(tester);
      expect(calls, 2);
      expect(find.byKey(const ValueKey('resource-note-unsaved')), findsNothing);
      expect(find.textContaining('Write failed'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('save shortcut creates once from the title field then updates', (
    tester,
  ) async {
    final created = <(String, String)>[];
    final saved = <(String, String)>[];
    await tester.pumpWidget(
      editor(
        title: '',
        create: (title, text) async {
          created.add((title, text));
          return '/Notes/$title.md';
        },
        save: (path, text) async => saved.add((path, text)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_body), 'Draft');
    await saveShortcut(tester);
    expect(created, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('markdown-note-title')),
      'New note',
    );
    await saveShortcut(tester);
    expect(created, [('New note', 'Draft')]);
    await tester.enterText(find.byKey(_body), 'Updated draft');
    await saveShortcut(tester);
    expect(created.length, 1);
    expect(saved, [('/Notes/New note.md', 'Updated draft')]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
