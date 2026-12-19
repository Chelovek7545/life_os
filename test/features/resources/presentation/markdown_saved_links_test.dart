import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_link_target.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_saved_reference.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_link_dialog.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'links_panel_test.dart' show LinksFake;

class _Links extends LinksFake {
  bool fail = false;
  int writes = 0;
  int updates = 0;
  @override
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata) async {
    if (fail) throw StateError('Write failed');
    updates++;
    return super.updateLink(original, metadata);
  }

  @override
  Future<LinkNote> createLink(String directory, LinkMetadata metadata) async {
    if (fail) throw StateError('Write failed');
    writes++;
    return super.createLink(directory, metadata);
  }
}

Widget editor(
  LinksFake api,
  String text, {
  Future<void> Function(String, String)? onSave,
}) => MaterialApp(
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: MarkdownNoteEditor(
      title: 'Note',
      path: '/Notes/Note.md',
      initialContent: text,
      startEditing: true,
      embedded: true,
      links: api,
      onSave: onSave ?? (_, _) async {},
    ),
  ),
);

Future<void> openLink(WidgetTester tester) async {
  final action = find.byKey(const ValueKey('note-format-link'));
  await tester.ensureVisible(action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

TextEditingController document(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('resource-note-body')))
    .controller!;

void main() {
  testWidgets(
    'Quick copies the URL and saves selected tags with the shared record',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Links();
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(editor(api, ''));
      await tester.pumpAndSettle();
      await openLink(tester);
      await tester.enterText(
        find.byKey(const ValueKey('note-link-label')),
        'Tagged article',
      );
      await tester.enterText(
        find.byKey(const ValueKey('note-link-address')),
        'https://tags.example/article',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-copy')));
      await tester.pumpAndSettle();
      expect(copied, 'https://tags.example/article');
      await tester.tap(find.byKey(const ValueKey('note-link-tags')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-link-tag-input')),
        'custom',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-tags')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-tags')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxMenuButton, 'research'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-tags')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(
        api.linksState.links.last.metadata!.tags,
        containsAll(['custom', 'research']),
      );
      expect(
        document(tester).text,
        '[Tagged article](${savedLinkAddress(api.linksState.links.last.metadata!.id)})',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );
  for (final (width, height, scale) in [
    (360.0, 720.0, 1.0),
    (360.0, 640.0, 1.7),
    (1000.0, 600.0, 1.0),
  ]) {
    testWidgets(
      'link dialog fits Quick and Saved at $width x $height, scale $scale',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, height));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final api = _Links();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showMarkdownLinkDialog(
                    context,
                    image: false,
                    initialLabel: 'Article',
                    initialAddress: 'https://example.com',
                    links: api,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Recent'), findsNothing);
        expect(find.byKey(const ValueKey('note-link-tags')), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('note-link-library')),
        );
        await tester.tap(find.byKey(const ValueKey('note-link-library')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('note-link-search')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('note-link-quick')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('note-link-label')))
              .controller!
              .text,
          'Article',
        );
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('note-link-address')),
              )
              .controller!
              .text,
          'https://example.com',
        );
        if (width == 360 && scale == 1) {
          final label = find.byKey(const ValueKey('note-link-label'));
          await tester.ensureVisible(label);
          await tester.tap(label);
          await tester.pumpAndSettle();
          final input = find.descendant(
            of: label,
            matching: find.byType(EditableText),
          );
          final focus = tester.widget<EditableText>(input).focusNode;
          tester.view.viewInsets = const FakeViewPadding(bottom: 600);
          await tester.pumpAndSettle();
          expect(tester.widget<EditableText>(input).focusNode, same(focus));
          expect(focus.hasFocus, isTrue);
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
        }
        await tester.pumpWidget(const SizedBox());
        await api.changes.close();
      },
    );
  }
  testWidgets(
    'a legacy saved link receives a stable ID only after insertion is confirmed',
    (tester) async {
      final api = _Links();
      final legacy = await api.createLink(
        api.root,
        const LinkMetadata(title: 'Legacy', url: 'https://legacy.example'),
      );
      await tester.pumpWidget(editor(api, ''));
      await tester.pumpAndSettle();
      Future<void> choose() async {
        await openLink(tester);
        await tester.tap(find.byKey(const ValueKey('note-link-library')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('note-link-search')),
          'Legacy',
        );
        await tester.pumpAndSettle();
      }

      await choose();
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(api.updates, 0);
      expect(api.linksState.links.last.metadata!.id, isEmpty);
      await choose();
      api.fail = true;
      final item = find.byKey(ValueKey(('note-saved-link', legacy.path)));
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-link-search')), findsOneWidget);
      expect(document(tester).text, isEmpty);
      expect(api.updates, 0);
      api.fail = false;
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(api.updates, 1);
      expect(api.linksState.links.last.path, legacy.path);
      final id = api.linksState.links.last.metadata!.id;
      expect(id, isNotEmpty);
      expect(document(tester).text, '[Legacy](${savedLinkAddress(id)})');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );

  test('references survive file moves and duplicate IDs stay unresolved', () {
    final data = const LinkMetadata(
      id: 'stable',
      title: 'Title',
      url: 'https://example.com',
    );
    LinkNote file(String path) => LinkNote(
      path: path,
      relativePath: path,
      modifiedAt: DateTime(2026),
      source: data.toYaml(),
      metadata: data,
    );
    final moved = file('Links/Another folder/Moved.link');
    expect(resolveSavedLink(LinksState(links: [moved]), 'stable'), same(moved));
    expect(
      resolveSavedLink(
        LinksState(links: [moved, file('Links/Conflict.link')]),
        'stable',
      ),
      isNull,
    );
    expect(savedLinkId(savedLinkAddress('unicode-тест')), 'unicode-тест');
    expect(savedLinkId('pulse-link:%FF'), isNull);
    expect(savedLinkId('https://example.com'), isNull);
  });
  testWidgets(
    'a shared link updates all occurrences and writes back from the note',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Links();
      const source =
          'Intro [Cached](pulse-link:paper) and [Cached](pulse-link:paper). Tail';
      await tester.pumpWidget(editor(api, source));
      await tester.pumpAndSettle();
      final controller = document(tester);
      expect(controller.text, contains('[Neural organoids](pulse-link:paper)'));
      final save = find.byKey(const ValueKey('resource-note-save'));
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
      final original = api.linksState.links.first;
      await api.updateLink(
        original,
        original.metadata!.copyWith(
          title: 'New title',
          url: 'https://changed.example/paper',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        controller.text,
        'Intro [New title](pulse-link:paper) and [New title](pulse-link:paper). Tail',
      );
      expect(controller.selection.start, controller.text.length);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      final preview = tester.widget<Markdown>(
        find.byWidgetPredicate((widget) => widget is Markdown),
      );
      expect(
        preview.data,
        contains('[New title](https://changed.example/paper)'),
      );
      expect(preview.data, isNot(contains('pulse-link:')));
      await tester.tap(find.widgetWithText(TextButton, 'Live Preview'));
      await tester.pumpAndSettle();
      controller.selection = TextSelection.collapsed(
        offset: controller.text.indexOf('New title') + 1,
      );
      await openLink(tester);
      await tester.enterText(
        find.byKey(const ValueKey('note-link-label')),
        'Edited in note',
      );
      await tester.enterText(
        find.byKey(const ValueKey('note-link-address')),
        'https://edited.example/paper',
      );
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(api.linksState.links.first.metadata!.id, 'paper');
      expect(api.linksState.links.first.metadata!.title, 'Edited in note');
      expect(
        api.linksState.links.first.metadata!.url,
        'https://edited.example/paper',
      );
      expect('Edited in note'.allMatches(controller.text), hasLength(2));
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(editor(api, source));
      await tester.pumpAndSettle();
      expect(
        document(tester).text,
        contains('[Edited in note](pulse-link:paper)'),
      );
      await api.deleteLink(api.linksState.links.first);
      await tester.pumpAndSettle();
      expect(
        document(tester).text,
        contains('[Сохранённая ссылка недоступна](pulse-link:paper)'),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );

  test(
    'caption updates preserve undo and never rewrite code or ordinary links',
    () {
      final api = _Links();
      const source =
          '[Old](pulse-link:paper)\n`[Code](pulse-link:paper)`\n[Web](https://example.com/paper)';
      final refreshed = refreshSavedLinkCaptions(
        const TextEditingValue(
          text: source,
          selection: TextSelection.collapsed(offset: source.length),
        ),
        api.linksState,
        'Missing',
      );
      expect(
        refreshed.text,
        startsWith('[Neural organoids](pulse-link:paper)'),
      );
      expect(refreshed.text, contains('`[Code](pulse-link:paper)`'));
      expect(refreshed.text, endsWith('[Web](https://example.com/paper)'));
      expect(refreshed.selection.start, refreshed.text.length);
      final controller = MarkdownSourceController(text: source);
      controller.text = '$source changed';
      controller.rebasePresentation(
        (value) => refreshSavedLinkCaptions(value, api.linksState, 'Missing'),
      );
      controller.undo();
      expect(controller.text, refreshed.text);
      controller.redo();
      expect(controller.text, '${refreshed.text} changed');
      controller.dispose();
      const justLink = '[Old](pulse-link:paper)';
      final atEnd = refreshSavedLinkCaptions(
        const TextEditingValue(
          text: justLink,
          selection: TextSelection.collapsed(offset: justLink.length),
        ),
        api.linksState,
        'Missing',
      );
      expect(atEnd.selection.start, atEnd.text.length);
    },
  );
  test(
    'finds inline and bare links using source offsets, with code/YAML excluded',
    () {
      MarkdownLinkTarget? at(String source, String word) => markdownLinkAt(
        TextEditingValue(
          text: source,
          selection: TextSelection.collapsed(offset: source.indexOf(word) + 1),
        ),
      );
      final link = at(
        'Before [Pa\\[per\\]](https://example.com/a(b)) after',
        'per',
      );
      expect(link!.label, 'Pa[per]');
      expect(link.address, 'https://example.com/a(b)');
      expect(
        at('See https://example.com/a(b).', 'example')!.address,
        'https://example.com/a(b)',
      );
      expect(
        at('[Title](<https://example.com> "description")', 'Title')!.address,
        'https://example.com',
      );
      expect(at('---\nurl: https://example.com\n---\nBody', 'example'), isNull);
      expect(at('```md\n[x](https://example.com)\n```', 'example'), isNull);
      expect(at('`https://example.com`', 'example'), isNull);
      expect(at('![Photo](https://example.com)', 'Photo'), isNull);
      expect(at('[broken](https://example.com', 'broken'), isNull);
    },
  );

  testWidgets(
    'inserts a saved link with selected label and undo, without creating a copy',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Links();
      String? savedPath, savedText;
      await tester.pumpWidget(
        editor(
          api,
          'Read this',
          onSave: (path, text) async {
            savedPath = path;
            savedText = text;
          },
        ),
      );
      await tester.pumpAndSettle();
      final controller = document(tester);
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 9,
      );
      await openLink(tester);
      await tester.tap(find.byKey(const ValueKey('note-link-library')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-link-search')),
        'organoids',
      );
      await tester.pumpAndSettle();
      expect(find.text('Science article'), findsNothing);
      await tester.tap(find.text('Neural organoids'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-link-dialog')), findsNothing);
      expect(controller.text, '[Neural organoids](pulse-link:paper)');
      expect(api.writes, 0);
      expect(savedText, isNull);
      await tester.tap(find.byKey(const ValueKey('resource-note-save')));
      await tester.pumpAndSettle();
      expect(savedPath, '/Notes/Note.md');
      expect(savedText, controller.text);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, 'Read this');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );

  testWidgets(
    'saves an existing inline link, retains failed input and avoids duplicates',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Links()..fail = true;
      const text = '[Paper](https://new.example.com/a(b))';
      await tester.pumpWidget(editor(api, text));
      await tester.pumpAndSettle();
      final controller = document(tester)
        ..selection = const TextSelection.collapsed(offset: 3);
      await openLink(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('note-link-address')))
            .controller!
            .text,
        'https://new.example.com/a(b)',
      );
      await tester.tap(find.byKey(const ValueKey('note-link-save-to-library')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.text('Не удалось сохранить ссылку. Обновите список и повторите.'),
        findsOneWidget,
      );
      expect(controller.text, text);
      api.fail = false;
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(api.writes, 1);
      expect(
        api.linksState.links.last.metadata!.url,
        'https://new.example.com/a(b)',
      );
      expect(
        controller.text,
        '[Paper](${savedLinkAddress(api.linksState.links.last.metadata!.id)})',
      );
      controller.selection = const TextSelection.collapsed(offset: 3);
      await openLink(tester);
      expect(find.textContaining('Название и адрес общие'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(api.writes, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );

  testWidgets(
    'selection menu saves a bare URL and binds the note to its record',
    (tester) async {
      final api = _Links();
      const text = 'Read https://example.net/resource';
      await tester.pumpWidget(editor(api, text));
      await tester.pumpAndSettle();
      final controller = document(tester)
        ..selection = const TextSelection(
          baseOffset: 5,
          extentOffset: text.length,
        );
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('resource-note-body')),
      );
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      final menu =
          field.contextMenuBuilder!(editable.context, editable)
              as AdaptiveTextSelectionToolbar;
      menu.buttonItems!
          .firstWhere((item) => item.label == 'Сохранить в Links')
          .onPressed!();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-link-confirm')));
      await tester.pumpAndSettle();
      expect(api.writes, 1);
      expect(
        api.linksState.links.last.metadata!.url,
        'https://example.net/resource',
      );
      expect(
        controller.text,
        'Read [https://example.net/resource](${savedLinkAddress(api.linksState.links.last.metadata!.id)})',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await api.changes.close();
    },
  );
}
