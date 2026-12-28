import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/features/resources/presentation/widgets/links_panel.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;
import 'package:resources_plugin/resources_plugin.dart' show ResourcesViewModel;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../support/memory_graph_sources.dart';

class _Library extends MemoryVault
    implements NotesLibrarySourcesApi, MarkdownNoteDeleteApi {
  @override
  VaultState? obsidianState;
  @override
  VaultState graphMarkdownState = VaultState();
  @override
  Future<void> deleteMarkdownNote(String path) async {
    files.remove(path);
    graphMarkdownState = VaultState(
      vaultPath: graphMarkdownState.vaultPath,
      notes: [
        for (final note in graphMarkdownState.notes)
          if (note.absolutePath != path) note,
      ],
    );
    source.emit(
      VaultState(vaultPath: '/Pulse', notes: graphMarkdownState.notes),
    );
  }

  @override
  Future<bool> noteTitleExists(String title) async =>
      files.containsKey('/Pulse/Notes/$title.md');

  @override
  Future<VaultNote> createNote(String title, String content) async {
    if (await noteTitleExists(title)) throw const MarkdownNoteNameConflict();
    final note = VaultNote(
      absolutePath: '/Pulse/Notes/$title.md',
      relativePath: '$title.md',
      title: title,
      modifiedAt: DateTime(2026, 11, 12),
      content: content,
    );
    await writeContent(note.absolutePath, content);
    graphMarkdownState = VaultState(
      vaultPath: '/Pulse/Notes',
      notes: [...graphMarkdownState.notes, note],
    );
    source.emit(
      VaultState(vaultPath: '/Pulse', notes: graphMarkdownState.notes),
    );
    return note;
  }
}

class _RenameLibrary extends _Library implements MarkdownNoteRenameApi {
  @override
  String resolveNotePath(String path) => path;

  @override
  Stream<NotePathChange> watchNoteRenames() => const Stream.empty();

  @override
  Future<String> renameMarkdownNote(String path, String title) async {
    final next = p.posix.join(p.posix.dirname(path), '$title.md');
    if (files.containsKey(next)) throw const MarkdownNoteNameConflict();
    files[next] = files.remove(path)!;
    VaultState renamed(VaultState state) => VaultState(
      vaultPath: state.vaultPath,
      notes: [
        for (final note in state.notes)
          if (note.absolutePath == path)
            VaultNote(
              absolutePath: next,
              relativePath: p.posix.relative(next, from: state.vaultPath),
              title: title,
              modifiedAt: note.modifiedAt,
              content: note.content,
            )
          else
            note,
      ],
    );
    graphMarkdownState = renamed(graphMarkdownState);
    if (obsidianState case final state?) obsidianState = renamed(state);
    source.emit(state);
    return next;
  }
}

class _MixedLibrary extends _Library
    implements CanvasAttachmentsApi, LinksLibraryApi {
  final linkChanges = StreamController<LinksState>.broadcast();
  final attachmentChanges = StreamController<void>.broadcast();
  @override
  final attachmentsPath = '/Pulse/Attachments';
  @override
  LinksState linksState = LinksState(
    rootPath: '/Pulse/Links',
    directories: ['/Pulse/Links', '/Pulse/Links/Research'],
    links: [
      LinkNote(
        path: '/Pulse/Links/Research/Reference.link',
        relativePath: 'Research/Reference.link',
        modifiedAt: DateTime(2026, 12, 12),
        source: '',
        metadata: const LinkMetadata(
          title: 'Reference site',
          url: 'https://example.com/unique-address',
          description: 'Useful research',
          tags: ['research'],
        ),
      ),
    ],
  );
  @override
  Future<List<CanvasAttachment>> listAttachments() async => [
    for (final (name, kind) in [
      ('Budget.csv', CanvasAttachmentKind.spreadsheet),
      ('Holiday.png', CanvasAttachmentKind.image),
      ('Archive.bin', CanvasAttachmentKind.unsupported),
    ])
      CanvasAttachment(
        path: '$attachmentsPath/$name',
        name: name,
        kind: kind,
        modifiedAt: DateTime(2026, 12, 12),
      ),
  ];
  @override
  Future<Uint8List> readAttachment(String path) async => path.endsWith('.png')
      ? base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6B9sAAAAASUVORK5CYII=',
        )
      : Uint8List.fromList(utf8.encode('Name,Value\nOne,1\n'));
  @override
  Stream<void> watchAttachments() => attachmentChanges.stream;
  @override
  Future<CanvasAttachment> importAttachment(String name, Uint8List bytes) =>
      throw UnimplementedError();
  @override
  Future<CanvasAttachment> linkAttachment(String name, String path) =>
      throw UnimplementedError();
  @override
  Stream<LinksState> watchLinks() => linkChanges.stream;
  @override
  Future<void> refreshLinks() async {}
  @override
  Future<LinkNote> createLink(String directory, LinkMetadata metadata) async {
    final link = LinkNote(
      path: '$directory/${metadata.title}.link',
      relativePath: '${metadata.title}.link',
      modifiedAt: DateTime(2026, 12, 12),
      source: metadata.toYaml(),
      metadata: metadata,
    );
    linksState = LinksState(
      rootPath: linksState.rootPath,
      directories: linksState.directories,
      links: [...linksState.links, link],
    );
    linkChanges.add(linksState);
    return link;
  }

  @override
  Future<LinkNote> updateLink(LinkNote original, LinkMetadata metadata) async {
    final link = LinkNote(
      path: original.path,
      relativePath: original.relativePath,
      modifiedAt: original.modifiedAt,
      source: metadata.toYaml(),
      metadata: metadata,
    );
    linksState = LinksState(
      rootPath: linksState.rootPath,
      directories: linksState.directories,
      links: [
        for (final item in linksState.links)
          item.path == original.path ? link : item,
      ],
    );
    linkChanges.add(linksState);
    return link;
  }

  @override
  Future<void> deleteLink(LinkNote original) async {
    linksState = LinksState(
      rootPath: linksState.rootPath,
      directories: linksState.directories,
      links: linksState.links
          .where((item) => item.path != original.path)
          .toList(),
    );
    linkChanges.add(linksState);
  }

  @override
  Future<String> createLinksFolder(String parent, String name) =>
      throw UnimplementedError();
  @override
  Future<String> moveLink(LinkNote original, String directory) =>
      throw UnimplementedError();
}

class _LinksOnlyLibrary extends _MixedLibrary {
  @override
  Future<List<CanvasAttachment>> listAttachments() async => [];
}

class _LazyLibrary extends _Library implements ObsidianLibraryApi {
  final ready = Completer<void>();
  int loads = 0;
  bool loaded = false;
  @override
  Future<void> loadObsidianLibrary() async {
    if (loaded) return;
    loads++;
    obsidianState = VaultState(vaultPath: '/Vault', isLoading: true);
    source.emit(state);
    await ready.future;
    loaded = true;
    obsidianState = VaultState(
      vaultPath: '/Vault',
      directories: ['/Vault/Research'],
      notes: [
        _note('/Vault/External.md', 'External note'),
        _note('/Vault/Research/Nested.md', 'Nested note'),
      ],
    );
    source.emit(state);
  }
}

VaultNote _note(String path, String title) => VaultNote(
  absolutePath: path,
  relativePath: '$title.md',
  title: title,
  modifiedAt: DateTime(2026, 11, 12),
  content: 'Body of $title',
);

void main() {
  testWidgets(
    'Obsidian loads on selection, stays outside All and browses its folders',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final oldVisible = SettingsService.showLibraryObsidianVault.value;
      SettingsService.showLibraryObsidianVault.value = true;
      addTearDown(
        () => SettingsService.showLibraryObsidianVault.value = oldVisible,
      );
      final files = _LazyLibrary()
        ..obsidianState = VaultState(vaultPath: '/Vault')
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [_note('/Pulse/Notes/Local note.md', 'Local note')],
        );
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      expect(files.loads, 0);
      expect(find.text('Local note'), findsOneWidget);
      Future<void> select(String kind) async {
        final chip = find.byKey(ValueKey('library-filter-$kind'));
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pump();
      }

      await select('obsidian');
      expect(files.loads, 1);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await select('all');
      files.ready.complete();
      await tester.pumpAndSettle();
      expect(find.text('External note'), findsNothing);
      expect(find.text('Local note'), findsOneWidget);
      await select('obsidian');
      await tester.pumpAndSettle();
      expect(files.loads, 1);
      expect(find.text('External note'), findsOneWidget);
      expect(find.text('Local note'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('library-list')));
      await tester.tap(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      final folder = find.byKey(const ValueKey('/Vault/Research'));
      await tester.ensureVisible(folder);
      await tester.tap(folder);
      await tester.pumpAndSettle();
      expect(find.text('Nested note'), findsOneWidget);
      expect(find.text('External note'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );
  for (final width in [400.0, 1100.0]) {
    testWidgets('Back closes note before returning through folders at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      final root = p.normalize('/Pulse/Notes');
      final parent = p.join(root, 'Parent');
      final nested = p.join(parent, 'Nested');
      final note = _note(p.join(nested, 'Draft.md'), 'Draft');
      final files = _Library()
        ..graphMarkdownState = VaultState(vaultPath: root, notes: [note])
        ..files[note.absolutePath] = 'Saved body';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-filter-notes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(parent)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(nested)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Draft'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(body, 'Unsaved body');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('unsaved-changes-dialog')),
        findsOneWidget,
      );
      expect(find.byType(MarkdownNoteEditor), findsOneWidget);
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownNoteEditor), findsNothing);
      expect(find.text('Draft'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(nested)), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(parent)), findsOneWidget);
      expect(files.files[note.absolutePath], 'Saved body');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await vm.close();
    });
  }

  for (final fullScreen in [false, true]) {
    testWidgets(
      'saving keeps the note open and resets its dirty state in full screen $fullScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final note = _note('/Pulse/Notes/Save in place.md', 'Save in place');
        final files = _Library()
          ..graphMarkdownState = VaultState(
            vaultPath: '/Pulse/Notes',
            notes: [note],
          )
          ..files[note.absolutePath] = 'Saved body';
        final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ResourcesScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save in place'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Редактирование'));
        await tester.pumpAndSettle();
        final body = find.byKey(const ValueKey('resource-note-body'));
        final save = find.byKey(const ValueKey('resource-note-save'));
        final window = find.byKey(
          const ValueKey('resource-note-fullscreen-window'),
        );
        final editor = tester.state(find.byType(MarkdownNoteEditor));
        await tester.enterText(body, 'First saved change');
        await tester.pumpAndSettle();
        if (fullScreen) {
          await tester.tap(
            find.byKey(const ValueKey('resource-note-fullscreen')),
          );
          await tester.pumpAndSettle();
        }
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(MarkdownNoteEditor)), same(editor));
        expect(files.files[note.absolutePath], 'First saved change');
        expect(
          tester.widget<TextField>(body).controller!.text,
          'First saved change',
        );
        expect(find.text('Изменения не сохранены'), findsNothing);
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
        expect(window, fullScreen ? findsOneWidget : findsNothing);
        await tester.tap(find.byKey(const ValueKey('note-format-undo')));
        await tester.pumpAndSettle();
        expect(find.text('Изменения не сохранены'), findsOneWidget);
        expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
        await tester.tap(find.byKey(const ValueKey('note-format-redo')));
        await tester.pumpAndSettle();
        expect(find.text('Изменения не сохранены'), findsNothing);
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
        await tester.enterText(body, 'Second saved change');
        await tester.pumpAndSettle();
        files.failWrite = true;
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(files.files[note.absolutePath], 'First saved change');
        expect(
          tester.widget<TextField>(body).controller!.text,
          'Second saved change',
        );
        expect(
          find.textContaining('Не удалось сохранить заметку.'),
          findsOneWidget,
        );
        expect(find.text('Изменения не сохранены'), findsOneWidget);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(files.files[note.absolutePath], 'Second saved change');
        expect(find.text('Изменения не сохранены'), findsNothing);
        expect(
          find.textContaining('Не удалось сохранить заметку.'),
          findsNothing,
        );
        expect(window, fullScreen ? findsOneWidget : findsNothing);
        await tester.tap(find.byTooltip('Закрыть'));
        await tester.pumpAndSettle();
        expect(find.byType(MarkdownNoteEditor), findsNothing);
        expect(
          find.byKey(const ValueKey('unsaved-changes-dialog')),
          findsNothing,
        );
        expect(window, findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await vm.close();
      },
    );
  }

  testWidgets('a pending save marks only the submitted snapshot as saved', (
    tester,
  ) async {
    final note = _note('/Pulse/Notes/Pending.md', 'Pending');
    final files = _Library()
      ..graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [note],
      )
      ..files[note.absolutePath] = 'Original';
    final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ResourcesScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактирование'));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('resource-note-body'));
    final save = find.byKey(const ValueKey('resource-note-save'));
    await tester.enterText(body, 'Submitted snapshot');
    await tester.pumpAndSettle();
    files.writeGate = Completer<void>();
    files.writeEntered = Completer<void>();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(files.writeEntered!.isCompleted, isTrue);
    expect(tester.widget<TextField>(body).enabled, isFalse);
    tester.widget<TextField>(body).controller!.text = 'Newer draft';
    files.writeGate!.complete();
    await tester.pumpAndSettle();
    expect(files.files[note.absolutePath], 'Submitted snapshot');
    expect(tester.widget<TextField>(body).controller!.text, 'Newer draft');
    expect(find.text('Изменения не сохранены'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(files.files[note.absolutePath], 'Newer draft');
    expect(find.text('Изменения не сохранены'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await vm.close();
  });

  testWidgets(
    'a hovered fullscreen tooltip does not mutate layout when its note moves to the overlay',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1536, 889.5));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      try {
        final note = _note('/Pulse/Notes/Hovered.md', 'Hovered');
        final files = _Library()
          ..graphMarkdownState = VaultState(
            vaultPath: '/Pulse/Notes',
            notes: [note],
          )
          ..files[note.absolutePath] = 'Saved body';
        final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LayoutBuilder(
              builder: (_, _) => Scaffold(
                body: Row(
                  children: [
                    const SizedBox(width: 80),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, _) => ResourcesScreen(viewModel: vm),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hovered'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Редактирование'));
        await tester.pumpAndSettle();
        final body = find.byKey(const ValueKey('resource-note-body'));
        final draft = List.generate(
          120,
          (i) => 'Line $i with long note content',
        ).join('\n\n');
        await tester.enterText(body, draft);
        final controller = tester.widget<TextField>(body).controller!;
        final selection = TextSelection.collapsed(
          offset: draft.indexOf('Line 20'),
        );
        controller.selection = selection;
        await tester.pumpAndSettle();
        tester.widget<TextField>(body).scrollController!.jumpTo(1000);
        await tester.pumpAndSettle();
        final sourceOffset = tester
            .widget<TextField>(body)
            .scrollController!
            .offset;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        final button = find.byKey(const ValueKey('resource-note-fullscreen'));
        final window = find.byKey(
          const ValueKey('resource-note-fullscreen-window'),
        );
        Future<void> hoverAndClick(String tooltip) async {
          await mouse.moveTo(Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(button));
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(find.text(tooltip), findsOneWidget);
          await mouse.down(tester.getCenter(button));
          await mouse.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await hoverAndClick('На весь экран');
        expect(window, findsOneWidget);
        expect(tester.widget<TextField>(body).controller!.text, draft);
        expect(tester.widget<TextField>(body).controller, same(controller));
        expect(controller.selection, selection);
        expect(
          tester.widget<TextField>(body).scrollController!.offset,
          closeTo(sourceOffset, 1),
        );
        await hoverAndClick('Выйти из полноэкранного режима');
        expect(window, findsNothing);
        expect(tester.widget<TextField>(body).controller!.text, draft);
        expect(controller.selection, selection);
        expect(
          tester.widget<TextField>(body).scrollController!.offset,
          closeTo(sourceOffset, 1),
        );
        await tester.tap(find.byKey(const ValueKey('note-format-undo')));
        await tester.pumpAndSettle();
        expect(controller.text, 'Saved body');
        await tester.tap(find.byKey(const ValueKey('note-format-redo')));
        await tester.pumpAndSettle();
        expect(controller.text, draft);
        await tester.tap(find.text('Предпросмотр'));
        await tester.pumpAndSettle();
        final preview = find.byWidgetPredicate((widget) => widget is Markdown);
        tester.widget<Markdown>(preview).controller!.jumpTo(500);
        await tester.pumpAndSettle();
        await hoverAndClick('На весь экран');
        expect(
          tester.widget<Markdown>(preview).controller!.offset,
          closeTo(500, 1),
        );
        await hoverAndClick('Выйти из полноэкранного режима');
        expect(
          tester.widget<Markdown>(preview).controller!.offset,
          closeTo(500, 1),
        );
        expect(controller.text, draft);
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(files.files[note.absolutePath], draft);
        await tester.pumpWidget(const SizedBox());
        await vm.close();
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final width in [1440.0, 360.0]) {
    testWidgets(
      'a note expands above the app and restores its draft at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final note = _note(
          '/Pulse/Notes/Fullscreen note.md',
          'Fullscreen note',
        );
        final files = _Library()
          ..graphMarkdownState = VaultState(
            vaultPath: '/Pulse/Notes',
            notes: [note],
          )
          ..files[note.absolutePath] = 'Saved body';
        final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
        var navigationClicks = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  const SizedBox(
                    height: 56,
                    child: Center(child: Text('Application toolbar')),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        if (width >= 900)
                          SizedBox(
                            width: 80,
                            child: Center(
                              child: TextButton(
                                onPressed: () => navigationClicks++,
                                child: const Text('Navigation'),
                              ),
                            ),
                          ),
                        Expanded(child: ResourcesScreen(viewModel: vm)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('library-filter-notes')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fullscreen note'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Редактирование'));
        await tester.pumpAndSettle();
        final body = find.byKey(const ValueKey('resource-note-body'));
        await tester.enterText(body, 'Draft before expanding');
        tester.widget<TextField>(body).controller!.selection =
            const TextSelection.collapsed(offset: 7);
        final editor = tester.state(find.byType(MarkdownNoteEditor));
        final controller = tester.widget<TextField>(body).controller;
        final side = find.byKey(const ValueKey('resource-note-side-panel'));
        final sideWidth = tester.getSize(side).width;
        final window = find.byKey(
          const ValueKey('resource-note-fullscreen-window'),
        );
        final maximize = find.byKey(const ValueKey('resource-note-fullscreen'));
        await tester.tap(maximize);
        await tester.pumpAndSettle();
        expect(window, findsOneWidget);
        expect(tester.getRect(window).left, 12);
        expect(tester.getRect(window).right, width - 12);
        expect(tester.getRect(window).top, 12);
        expect(tester.getRect(window).bottom, 888);
        expect(tester.state(find.byType(MarkdownNoteEditor)), same(editor));
        expect(tester.widget<TextField>(body).controller, same(controller));
        expect(
          tester.widget<TextField>(body).controller!.text,
          'Draft before expanding',
        );
        expect(
          tester.widget<TextField>(body).controller!.selection.baseOffset,
          7,
        );
        if (width >= 900) {
          await tester.tapAt(tester.getCenter(find.text('Navigation')));
          await tester.pumpAndSettle();
          expect(navigationClicks, 0);
        } else {
          tester.view.viewInsets = const FakeViewPadding(bottom: 320);
          await tester.pumpAndSettle();
          expect(tester.getRect(window).bottom, lessThanOrEqualTo(580));
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
        }
        await tester.enterText(body, 'Draft changed in full screen');
        await tester.tap(maximize);
        await tester.pumpAndSettle();
        expect(window, findsNothing);
        expect(tester.getSize(side).width, sideWidth);
        expect(
          tester.widget<TextField>(body).controller!.text,
          'Draft changed in full screen',
        );
        await tester.tap(maximize);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(window, findsNothing);
        expect(
          find.byKey(const ValueKey('unsaved-changes-dialog')),
          findsNothing,
        );
        await tester.tap(maximize);
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(window, findsNothing);
        await tester.tap(maximize);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Закрыть'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('unsaved-changes-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.text('Продолжить редактирование'));
        await tester.pumpAndSettle();
        expect(window, findsOneWidget);
        expect(
          tester.widget<TextField>(body).controller!.text,
          'Draft changed in full screen',
        );
        await tester.tap(find.byTooltip('Закрыть'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Сохранить').last);
        await tester.pumpAndSettle();
        expect(window, findsNothing);
        expect(find.byType(MarkdownNoteEditor), findsNothing);
        expect(files.files[note.absolutePath], 'Draft changed in full screen');
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('library-filter-notes')),
              )
              .selected,
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await vm.close();
      },
    );
  }

  testWidgets(
    'resizing the panel keeps its draft, clamps width and restores it after a narrow window',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final note = _note('/Pulse/Notes/Resizable.md', 'Resizable');
      final files = _Library()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        )
        ..files[note.absolutePath] = 'Saved body';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resizable'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(body, 'Draft survives resizing');
      final editor = tester.state(find.byType(MarkdownNoteEditor));
      final panel = find.byKey(const ValueKey('resource-note-side-panel'));
      final gallery = find.byKey(const ValueKey('markdown-gallery'));
      final handle = find.byKey(const ValueKey('resource-panel-resize'));
      final grip = find.byKey(const ValueKey('resource-panel-resize-grip'));
      expect(tester.getSize(grip).height, 48);
      expect(tester.getSize(handle).height, greaterThan(48));
      final originalWidth = tester.getSize(panel).width;
      final galleryWidth = tester.getSize(gallery).width;
      await tester.drag(handle, const Offset(140, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, lessThan(originalWidth - 80));
      expect(tester.getSize(gallery).width, greaterThan(galleryWidth + 80));
      expect(tester.state(find.byType(MarkdownNoteEditor)), same(editor));
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Draft survives resizing',
      );
      await tester.drag(handle, const Offset(2000, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, 360);
      await tester.drag(handle, const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, 940);
      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, originalWidth);
      await tester.drag(handle, const Offset(120, 0));
      await tester.pumpAndSettle();
      final chosenWidth = tester.getSize(panel).width;
      await tester.binding.setSurfaceSize(const Size(360, 900));
      await tester.pumpAndSettle();
      expect(handle, findsNothing);
      expect(tester.getSize(panel).width, 328);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, chosenWidth);
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Draft survives resizing',
      );
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resizable'));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).width, chosenWidth);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  testWidgets(
    'links share the resizable sidebar with notes and keep their actions and external updates',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final note = _note('/Pulse/Notes/Local note.md', 'Local note');
      final files = _LinksOnlyLibrary()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        )
        ..files[note.absolutePath] = 'Saved note body';
      await files.updateLink(
        files.linksState.links.single,
        files.linksState.links.single.metadata!.copyWith(
          notes: ['Local note.md'],
        ),
      );
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('markdown-search'));
      await tester.enterText(search, 'reference');
      await tester.pumpAndSettle();
      final barriers = find.byType(ModalBarrier).evaluate().length;
      final card = find.byKey(
        const ValueKey('link:/Pulse/Links/Research/Reference.link'),
      );
      await tester.tap(card);
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('library-links-panel'));
      final gallery = find.byKey(const ValueKey('markdown-gallery'));
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(ModalBarrier), findsNWidgets(barriers));
      expect(
        tester.getRect(gallery).right,
        lessThan(tester.getRect(panel).left),
      );
      expect(find.byKey(const ValueKey('links-list')), findsNothing);
      await tester.tap(find.byTooltip('Избранное'));
      await tester.pumpAndSettle();
      expect(files.linksState.links.single.metadata!.favorite, isTrue);
      await tester.drag(
        find.byKey(const ValueKey('resource-panel-resize')),
        const Offset(140, 0),
      );
      await tester.pumpAndSettle();
      final chosenWidth = tester.getSize(panel).width;
      final original = files.linksState.links.single;
      await files.updateLink(
        original,
        original.metadata!.copyWith(title: 'Changed reference'),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: panel, matching: find.text('Changed reference')),
        findsOneWidget,
      );
      final related = find.descendant(
        of: panel,
        matching: find.text('Local note'),
      );
      await tester.ensureVisible(related);
      await tester.pumpAndSettle();
      await tester.tap(related);
      await tester.pumpAndSettle();
      final notePanel = find.byKey(const ValueKey('resource-note-side-panel'));
      expect(panel, findsNothing);
      expect(tester.getSize(notePanel).width, chosenWidth);
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(body, 'Draft before switching to link');
      await tester.tap(card);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Продолжить редактирование'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Draft before switching to link',
      );
      expect(panel, findsNothing);
      await tester.tap(card);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Сохранить').last);
      await tester.pumpAndSettle();
      expect(files.files[note.absolutePath], 'Draft before switching to link');
      expect(tester.getSize(panel).width, chosenWidth);
      await tester.tap(find.byKey(const ValueKey('link-details-close')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.widget<TextField>(search).controller!.text, 'reference');
      await tester.tap(card);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: panel, matching: find.byTooltip('Другие действия')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Удалить'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Удалить'));
      await tester.pumpAndSettle();
      expect(files.linksState.links, isEmpty);
      expect(panel, findsNothing);
      expect(card, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await vm.close();
        await files.linkChanges.close();
        await files.attachmentChanges.close();
      });
    },
  );

  for (final (width, scale) in [(1280.0, 1.0), (360.0, 1.0), (360.0, 1.7)]) {
    testWidgets('link folders open in the sidebar at $width, text $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final files = _LinksOnlyLibrary();
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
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
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Ссылки'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ссылки'));
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('library-links-panel'));
      expect(panel, findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await tester.tap(
        find.descendant(of: panel, matching: find.text('Research')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('link-item-Research/Reference.link')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-details')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await vm.close();
        await files.linkChanges.close();
        await files.attachmentChanges.close();
      });
    });
  }

  testWidgets(
    'gallery rename keeps the open draft and deletion waits for its decision',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final note = _note('/Pulse/Notes/Original.md', 'Original');
      final files = _RenameLibrary()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        )
        ..files[note.absolutePath] = 'Saved body';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(body, 'Kept draft');
      final gallery = find.byKey(const ValueKey('markdown-gallery'));
      final actions = find.descendant(
        of: gallery,
        matching: find.byTooltip('Действия заметки'),
      );
      await tester.tap(actions);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Переименовать'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('markdown-rename-title')),
        'Renamed',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Переименовать'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(body).controller!.text, 'Kept draft');
      expect(
        find.descendant(
          of: find.byType(MarkdownNoteEditor),
          matching: find.text('Renamed'),
        ),
        findsOneWidget,
      );
      Future<void> delete() async {
        await tester.tap(actions);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Удалить заметку'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('markdown-delete-confirm')));
        await tester.pumpAndSettle();
      }

      await delete();
      await tester.tap(find.text('Продолжить редактирование'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(body).controller!.text, 'Kept draft');
      expect(files.files['/Pulse/Notes/Renamed.md'], 'Saved body');
      await delete();
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownNoteEditor), findsNothing);
      expect(files.files, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  testWidgets(
    'notes open on the right, protect switches and preserve search and drafts on resize',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final first = _note('/Pulse/Notes/First note.md', 'First note');
      final second = _note('/Pulse/Notes/Second note.md', 'Second note');
      final files = _Library()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [first, second],
        )
        ..files[first.absolutePath] = 'First saved body'
        ..files[second.absolutePath] = 'Second saved body';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: active,
              child: ResourcesScreen(viewModel: vm),
              builder: (_, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('markdown-search'));
      await tester.enterText(search, 'note');
      await tester.pumpAndSettle();
      final barriers = find.byType(ModalBarrier).evaluate().length;
      await tester.tap(find.text('First note'));
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('resource-note-side-panel'));
      final gallery = find.byKey(const ValueKey('markdown-gallery'));
      expect(panel, findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(ModalBarrier), findsNWidgets(barriers));
      expect(tester.getRect(panel).right, 1264);
      expect(
        tester.getRect(gallery).right,
        lessThan(tester.getRect(panel).left),
      );
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      await tester.enterText(body, 'Retained first draft');
      active.value = false;
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('unsaved-changes-dialog')),
        findsNothing,
      );
      active.value = true;
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Retained first draft',
      );
      final secondCard = find.descendant(
        of: gallery,
        matching: find.text('Second note'),
      );
      await tester.ensureVisible(secondCard);
      await tester.tap(secondCard);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('unsaved-changes-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.text('Продолжить редактирование'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Retained first draft',
      );
      await tester.tap(secondCard);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      expect(find.text('Second saved body', findRichText: true), findsWidgets);
      expect(files.files[first.absolutePath], 'First saved body');
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      await tester.enterText(body, 'Retained second draft');
      final editor = tester.state(find.byType(MarkdownNoteEditor));
      await tester.binding.setSurfaceSize(const Size(360, 900));
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(MarkdownNoteEditor)), same(editor));
      expect(
        tester.widget<TextField>(body).controller!.text,
        'Retained second draft',
      );
      expect(find.byType(Dialog), findsNothing);
      expect(search, findsNothing);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.widget<TextField>(search).controller!.text, 'note');
      expect(find.text('First note'), findsOneWidget);
      expect(files.files[second.absolutePath], 'Second saved body');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  for (final (width, scale) in [(1100.0, 1.0), (360.0, 1.0), (360.0, 1.7)]) {
    testWidgets('one library filters mixed resources at $width, text $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final files = _MixedLibrary()
        ..obsidianState = VaultState(
          vaultPath: '/Vault',
          notes: [_note('/Vault/Vault note.md', 'Vault note')],
        )
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [_note('/Pulse/Notes/Local note.md', 'Local note')],
        );
      final notes = MemoryCanvasNotes();
      notes.source.emit([
        const NoteDocument(id: 'sticker', text: 'Local sticker'),
      ]);
      final vm = ResourcesViewModel(notes: notes, vault: files);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      // The gallery is lazy; select Tables before waiting for its decoder.
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-tables')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('library-filter-tables')));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('attachment:/Pulse/Attachments/Budget.csv')),
        250,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('markdown-gallery')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      for (var step = 0; step < 100; step++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        if (find.text('One').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      expect(find.byType(MarkdownNotesPanel), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(LinksPanel), findsNothing);
      expect(find.byType(ChoiceChip), findsNWidgets(7));
      await tester.ensureVisible(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();

      Future<void> filter(String kind) async {
        final chip = find.byKey(ValueKey('library-filter-$kind'));
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      }

      await filter('tables');
      expect(find.text('Budget.csv'), findsOneWidget);
      expect(find.text('Holiday.png'), findsNothing);
      expect(find.text('Reference site'), findsNothing);
      expect(find.text('Local note'), findsNothing);
      await filter('photo');
      expect(find.text('Holiday.png'), findsOneWidget);
      expect(find.text('Budget.csv'), findsNothing);
      await filter('other');
      expect(find.text('Archive.bin'), findsOneWidget);
      expect(find.text('Local note'), findsNothing);
      expect(find.text('Local sticker'), findsNothing);
      expect(find.text('Vault note'), findsNothing);
      await filter('notes');
      final galleryScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('markdown-gallery')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      galleryScroll.position.jumpTo(galleryScroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Archive.bin'), findsNothing);
      expect(find.text('Local note'), findsOneWidget);
      expect(find.text('Local sticker'), findsOneWidget);
      expect(find.text('Vault note'), findsNothing);
      expect(find.text('Reference site'), findsNothing);
      await filter('obsidian');
      final search = find.byKey(const ValueKey('markdown-search'));
      await tester.enterText(search, 'Vault');
      await tester.pumpAndSettle();
      expect(find.text('Vault note'), findsOneWidget);
      expect(find.text('Local note'), findsNothing);
      expect(find.text('Local sticker'), findsNothing);
      await filter('all');
      expect(tester.widget<TextField>(search).controller!.text, 'Vault');
      expect(find.text('Vault note'), findsNothing);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      await filter('links');
      final research = find.byKey(const ValueKey('/Pulse/Links/Research'));
      await tester.ensureVisible(research);
      await tester.pumpAndSettle();
      await tester.tap(research);
      await tester.pumpAndSettle();
      expect(find.text('Reference site'), findsOneWidget);
      expect(find.text('Local note'), findsNothing);

      await tester.enterText(search, 'unique-address');
      await tester.pumpAndSettle();
      expect(find.text('Reference site'), findsOneWidget);
      await filter('photo');
      expect(find.text('Holiday.png'), findsNothing);
      expect(
        tester.widget<TextField>(search).controller!.text,
        'unique-address',
      );
      await filter('all');
      expect(find.text('Reference site'), findsOneWidget);
      await tester.enterText(search, 'External addition');
      await tester.pumpAndSettle();
      final addedLink = find.byKey(
        const ValueKey('link:/Pulse/Links/External addition.link'),
      );
      expect(addedLink, findsNothing);
      await files.createLink(
        '/Pulse/Links',
        const LinkMetadata(
          title: 'External addition',
          url: 'https://example.com/new',
        ),
      );
      await tester.pumpAndSettle();
      expect(addedLink, findsOneWidget);
      await tester.enterText(search, 'unique-address');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reference site'));
      await tester.tap(find.text('Reference site'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-details')), findsOneWidget);
      expect(find.text('Открыть ссылку'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LinksPanel), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await vm.close();
        await files.linkChanges.close();
        await files.attachmentChanges.close();
      });
    });
  }

  for (final trigger in ['close', 'escape', 'back']) {
    testWidgets('a dirty note asks before closing with $trigger', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final note = _note('/Pulse/Notes/Original.md', 'Original');
      final files = _Library()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        )
        ..files[note.absolutePath] = 'Saved text';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('resource-note-body'));
      final confirmation = find.byKey(const ValueKey('unsaved-changes-dialog'));
      await tester.enterText(body, 'Unsaved text');
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(body).controller!.text, 'Unsaved text');
      expect(confirmation, findsNothing);

      Future<void> requestClose() async {
        switch (trigger) {
          case 'close':
            await tester.tap(find.byTooltip('Закрыть'));
          case 'escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          case 'back':
            await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(confirmation, findsOneWidget);
      }

      await requestClose();
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(confirmation, findsOneWidget);
      await tester.tap(find.text('Продолжить редактирование'));
      await tester.pumpAndSettle();
      expect(confirmation, findsNothing);
      expect(tester.widget<TextField>(body).controller!.text, 'Unsaved text');
      expect(files.files[note.absolutePath], 'Saved text');

      await requestClose();
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownNoteEditor), findsNothing);
      expect(files.files[note.absolutePath], 'Saved text');

      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      // An unchanged note closes without asking, including from preview.
      switch (trigger) {
        case 'close':
          await tester.tap(find.byTooltip('Закрыть'));
        case 'escape':
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        case 'back':
          await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownNoteEditor), findsNothing);
      expect(confirmation, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    });
  }

  testWidgets('save on close retains a failed draft and waits for a retry', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final note = _note('/Pulse/Notes/Original.md', 'Original');
    final files = _Library()
      ..graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [note],
      )
      ..files[note.absolutePath] = 'Saved text'
      ..failWrite = true;
    final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ResourcesScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Original'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактирование'));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('resource-note-body'));
    final confirmation = find.byKey(const ValueKey('unsaved-changes-dialog'));
    await tester.enterText(body, 'Retained draft');

    Future<void> saveOnClose() async {
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: confirmation,
          matching: find.widgetWithText(FilledButton, 'Сохранить'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await saveOnClose();
    expect(tester.widget<TextField>(body).controller!.text, 'Retained draft');
    expect(
      find.textContaining('Не удалось сохранить заметку.'),
      findsOneWidget,
    );
    expect(files.files[note.absolutePath], 'Saved text');

    files.writeGate = Completer<void>();
    files.writeEntered = Completer<void>();
    await saveOnClose();
    expect(files.writeEntered!.isCompleted, isTrue);
    expect(find.text('Сохранение…'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(confirmation, findsNothing);
    expect(find.byType(MarkdownNoteEditor), findsOneWidget);
    files.writeGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownNoteEditor), findsNothing);
    expect(files.files[note.absolutePath], 'Retained draft');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await vm.close();
  });

  testWidgets('a new note keeps its draft until saving or explicit discard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final files = _Library()
      ..graphMarkdownState = VaultState(vaultPath: '/Pulse/Notes');
    final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ResourcesScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    final create = find.byKey(const ValueKey('markdown-create'));
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('markdown-note-title'));
    final body = find.byKey(const ValueKey('resource-note-body'));
    final confirmation = find.byKey(const ValueKey('unsaved-changes-dialog'));
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(confirmation, findsNothing);

    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(body, 'New draft');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final save = find.descendant(
      of: confirmation,
      matching: find.widgetWithText(FilledButton, 'Сохранить'),
    );
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.tap(find.text('Продолжить редактирование'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(body).controller!.text, 'New draft');
    await tester.enterText(title, 'Created safely');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // Escape dismisses only the question and returns to the intact draft.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(confirmation, findsNothing);
    expect(tester.widget<TextField>(body).controller!.text, 'New draft');
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(files.files['/Pulse/Notes/Created safely.md'], 'New draft');

    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(title, 'Discarded');
    await tester.enterText(body, 'Discard me');
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Не сохранять'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(files.files.keys, ['/Pulse/Notes/Created safely.md']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await vm.close();
  });

  testWidgets(
    'split Markdown preview keeps the draft on locale changes and resize',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final note = _note('/Pulse/Notes/Original.md', 'Original');
      final files = _Library()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        )
        ..files[note.absolutePath] = '# Original text';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      final locale = ValueNotifier(const Locale('ru'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: locale,
          child: Scaffold(body: ResourcesScreen(viewModel: vm)),
          builder: (_, selectedLocale, child) => MaterialApp(
            locale: selectedLocale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Действия заметки'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.content_copy_outlined), findsOneWidget);
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      await tester.tap(find.text('Редактировать'));
      await tester.pumpAndSettle();

      final field = find.byKey(const ValueKey('resource-note-body'));
      final preview = find.byWidgetPredicate((widget) => widget is Markdown);
      await tester.tap(find.text('Две панели'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(field).right,
        lessThan(tester.getRect(preview).left),
      );
      expect(
        tester.widget<TextField>(field).style!.fontFamily,
        'JetBrainsMono',
      );
      const draft = '# Edited live\n\n- [ ] A new item';
      await tester.enterText(field, draft);
      await tester.pumpAndSettle();
      expect(tester.widget<Markdown>(preview).data, draft);
      expect(find.text('Изменения не сохранены'), findsOneWidget);
      expect(files.files[note.absolutePath], '# Original text');

      locale.value = const Locale('en');
      await tester.pumpAndSettle();
      expect(find.text('Split view'), findsOneWidget);
      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, draft);
      expect(tester.widget<Markdown>(preview).data, draft);
      expect(files.files[note.absolutePath], '# Original text');
      locale.value = const Locale('ru');
      await tester.pumpAndSettle();

      await tester.binding.setSurfaceSize(const Size(360, 680));
      await tester.pumpAndSettle();
      expect(find.text('Две панели'), findsNothing);
      expect(preview, findsNothing);
      expect(tester.widget<TextField>(field).controller!.text, draft);
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(tester.getSize(field).height, greaterThan(64));
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(tester.widget<Markdown>(preview).data, draft);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(files.files[note.absolutePath], draft);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  testWidgets('renaming from the gallery can be cancelled or retried', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final note = _note('/Pulse/Notes/Ideas/Original.md', 'Original');
    final files = _RenameLibrary()
      ..graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [note],
      )
      ..files[note.absolutePath] = 'Original text'
      ..files['/Pulse/Notes/Ideas/Occupied.md'] = 'Keep this';
    final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ResourcesScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('markdown-rename-title'));
    await tester.tap(find.byKey(const ValueKey('library-filter-notes')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Переименовать');
    Future<void> openRename() async {
      await tester.tap(find.byTooltip('Действия заметки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Переименовать'));
      await tester.pumpAndSettle();
    }

    await openRename();
    expect(tester.widget<TextField>(title).controller!.text, 'Original');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(title, 'Cancelled');
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(files.files[note.absolutePath], 'Original text');

    await openRename();
    await tester.enterText(title, '  ');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(title, 'Occupied');
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.textContaining('уже есть заметка'), findsOneWidget);
    expect(tester.widget<TextField>(title).controller!.text, 'Occupied');
    expect(files.files['/Pulse/Notes/Ideas/Occupied.md'], 'Keep this');

    await tester.enterText(title, '  Новое имя  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(find.text('Новое имя'), findsOneWidget);
    expect(find.text('Original'), findsNothing);
    expect(files.files.containsKey(note.absolutePath), isFalse);
    expect(files.files['/Pulse/Notes/Ideas/Новое имя.md'], 'Original text');
    await tester.pumpWidget(const SizedBox());
    await vm.close();
  });

  testWidgets('renaming an open Obsidian note keeps its unsaved draft', (
    tester,
  ) async {
    final note = _note('/Vault/Vault note.md', 'Vault note');
    final files = _RenameLibrary()
      ..obsidianState = VaultState(vaultPath: '/Vault', notes: [note])
      ..files[note.absolutePath] = 'Saved text';
    final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ResourcesScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('library-filter-obsidian')),
    );
    await tester.tap(find.byKey(const ValueKey('library-filter-obsidian')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Vault note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vault note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактирование'));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('resource-note-body'));
    await tester.enterText(body, 'Unsaved changes');
    await tester.tap(find.byKey(const ValueKey('resource-note-title')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('resource-note-title-input')),
      'Renamed',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(MarkdownNoteEditor),
        matching: find.text('Renamed'),
      ),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(body).controller!.text, 'Unsaved changes');
    expect(files.files['/Vault/Renamed.md'], 'Saved text');

    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(files.files[note.absolutePath], isNull);
    expect(files.files['/Vault/Renamed.md'], 'Unsaved changes');
    expect(find.byType(MarkdownNoteEditor), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Renamed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await vm.close();
  });

  testWidgets(
    'deleting from the gallery requires confirmation and updates it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final note = _note('/Pulse/Notes/To delete.md', 'To delete');
      final files = _Library()
        ..graphMarkdownState = VaultState(
          vaultPath: '/Pulse/Notes',
          notes: [note],
        );
      files.files[note.absolutePath] = 'body';
      final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> requestDelete() async {
        await tester.tap(find.byTooltip('Действия заметки'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Удалить заметку'));
        await tester.pumpAndSettle();
      }

      await requestDelete();
      expect(find.text('Удалить заметку?'), findsOneWidget);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(files.files[note.absolutePath], 'body');
      expect(find.text('To delete'), findsOneWidget);
      await requestDelete();
      await tester.tap(find.byKey(const ValueKey('markdown-delete-confirm')));
      await tester.pumpAndSettle();
      expect(files.files.containsKey(note.absolutePath), isFalse);
      expect(find.text('To delete'), findsNothing);
      expect(
        find.text('По выбранным фильтрам ничего не найдено'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  testWidgets(
    'the gallery keeps the draft on name conflicts and saves a retry',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final files = _Library()
        ..graphMarkdownState = VaultState(vaultPath: '/Pulse/Notes')
        ..files['/Pulse/Notes/Existing.md'] = 'original content';
      final notes = MemoryCanvasNotes();
      final vm = ResourcesViewModel(notes: notes, vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('markdown-create')));
      await tester.pumpAndSettle();
      final title = find.byKey(const ValueKey('markdown-note-title'));
      final body = find.byKey(const ValueKey('resource-note-body'));
      final create = find.byKey(const ValueKey('resource-note-save'));
      final conflict = find.textContaining(
        const MarkdownNoteNameConflict().toString(),
      );

      await tester.enterText(body, '# Body');
      await tester.enterText(title, 'Existing');
      await tester.pumpAndSettle();
      expect(conflict, findsOneWidget);
      expect(tester.widget<FilledButton>(create).onPressed, isNull);

      await tester.enterText(title, 'Created from gallery');
      await tester.pumpAndSettle();
      expect(conflict, findsNothing);
      files.files['/Pulse/Notes/Created from gallery.md'] = 'created elsewhere';
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(conflict, findsOneWidget);
      expect(
        tester.widget<TextField>(title).controller!.text,
        'Created from gallery',
      );
      expect(tester.widget<TextField>(body).controller!.text, '# Body');

      await tester.enterText(title, 'Another name');
      await tester.pumpAndSettle();
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(files.files['/Pulse/Notes/Existing.md'], 'original content');
      expect(
        files.files['/Pulse/Notes/Created from gallery.md'],
        'created elsewhere',
      );
      expect(files.files['/Pulse/Notes/Another name.md'], '# Body');
      expect(find.text('Another name'), findsWidgets);
      expect(find.byType(MarkdownNoteEditor), findsOneWidget);
      await tester.enterText(body, '# Updated body');
      await tester.pumpAndSettle();
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(files.files['/Pulse/Notes/Another name.md'], '# Updated body');
      expect(vm.getAllNotes(), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  testWidgets(
    'cached Notes folder Markdown stays readable when its file becomes unavailable',
    (tester) async {
      final notes = MemoryCanvasNotes();
      final files = _Library()..stopped = true;
      files.graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [_note('/Pulse/Notes/Offline.md', 'Offline')],
      );
      final vm = ResourcesViewModel(notes: notes, vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Offline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate((widget) => widget is Markdown),
        findsOneWidget,
      );
      expect(find.text('Body of Offline', findRichText: true), findsWidgets);
      expect(find.text('Редактирование'), findsNothing);
      expect(find.text('Сохранить'), findsNothing);
      expect(
        find.text('Исходный файл недоступен. Показана сохранённая версия.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );
  testWidgets(
    'local notes remain available when the vault plugin is disabled',
    (tester) async {
      final notes = MemoryCanvasNotes();
      notes.source.emit([
        const NoteDocument(id: 'local', text: 'Local sticker'),
      ]);
      final vm = ResourcesViewModel(notes: notes);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pump();
      expect(find.text('Ресурсы и заметки'), findsOneWidget);
      expect(find.byKey(const ValueKey('markdown-gallery')), findsOneWidget);
      expect(find.text('Local sticker'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(6));
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  for (final width in [1100.0, 360.0]) {
    testWidgets(
      'vault resources follow saved settings and preserve shared search at $width',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        SettingsService.showLibraryObsidianVault.value = true;
        addTearDown(
          () => SettingsService.showLibraryObsidianVault.value = true,
        );
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final vaultNote = _note('/Vault/Original.md', 'Vault original');
        final graphNote = _note('/Pulse/Notes/Local note.md', 'Local note');
        final files = _Library()
          ..obsidianState = VaultState(vaultPath: '/Vault', notes: [vaultNote])
          ..graphMarkdownState = VaultState(
            vaultPath: '/Pulse/Notes',
            notes: [graphNote],
          )
          ..files[vaultNote.absolutePath] = 'Original content';
        final vm = ResourcesViewModel(notes: MemoryCanvasNotes(), vault: files);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          var closed = false;
          final closing = vm.close().whenComplete(() => closed = true);
          for (var step = 0; step < 100 && !closed; step++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(closed, isTrue);
          await closing;
        });
        Future<void> mount() => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ResourcesScreen(viewModel: vm)),
          ),
        );
        await mount();
        await tester.pumpAndSettle();
        final gallery = find.byKey(const ValueKey('markdown-gallery'));
        final search = find.descendant(
          of: gallery,
          matching: find.byType(TextField),
        );
        final before = tester.getRect(gallery);
        await tester.ensureVisible(search);
        await tester.enterText(search, 'Local');
        expect(find.byTooltip('Панели библиотеки'), findsNothing);
        expect(find.byTooltip('Скрыть панель Obsidian Vault'), findsNothing);
        await SettingsService.setShowLibraryObsidianVault(false);
        await tester.pumpAndSettle();
        expect(find.text('Vault original'), findsNothing);
        expect(find.text('Local note'), findsOneWidget);
        expect(tester.widget<TextField>(search).controller!.text, 'Local');
        final after = tester.getRect(gallery);
        expect(after.width, before.width);
        expect(after.top, before.top);
        expect(
          vm.obsidianState!.notes.single.absolutePath,
          vaultNote.absolutePath,
        );
        expect(files.files[vaultNote.absolutePath], 'Original content');

        await tester.pumpWidget(const SizedBox());
        SettingsService.showLibraryObsidianVault.value = true;
        await SettingsService.init();
        await mount();
        await tester.pumpAndSettle();
        expect(find.text('Vault original'), findsNothing);
        await SettingsService.setShowLibraryObsidianVault(true);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('library-list')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('library-list')));
        await tester.pumpAndSettle();
        expect(find.text('Vault original'), findsNothing);
        expect(find.text('Local note'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('library-filter-obsidian')),
        );
        await tester.tap(find.byKey(const ValueKey('library-filter-obsidian')));
        await tester.pumpAndSettle();
        expect(find.text('Vault original'), findsOneWidget);
        expect(find.text('Local note'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('shared gallery opens originals and fits width $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notes = MemoryCanvasNotes();
      final files = _Library();
      final vaultNote = _note(
        '/Vault/Obsidian original.md',
        'Obsidian original',
      );
      final graphNote = _note('/Pulse/Notes/Graph file.md', 'Graph file');
      const graphBody =
          '# План\n\n1. Первый пункт\n2. Второй пункт\n'
          '\n- [x] Готово\n- [ ] Ожидает\n'
          '\n| День | Дело |\n| --- | --- |\n| Пн | Работа |\n';
      files.obsidianState = VaultState(vaultPath: '/Vault', notes: [vaultNote]);
      files.graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [graphNote],
      );
      files.source.emit(
        VaultState(vaultPath: '/Pulse', notes: [graphNote, vaultNote]),
      );
      files.files.addAll({
        vaultNote.absolutePath: 'Vault body',
        graphNote.absolutePath: graphBody,
      });
      notes.source.emit([
        const NoteDocument(id: 'sticker', text: 'Unlinked sticker'),
        NoteDocument(
          id: 'vault-link',
          text: 'Vault cached body',
          source: NoteReference(
            sourceId: 'obsidian',
            path: vaultNote.absolutePath,
          ),
        ),
        const NoteDocument(
          id: 'outside-link',
          text: 'Outside cached body',
          source: NoteReference(
            sourceId: 'obsidian',
            path: '/Other/Elsewhere.md',
          ),
        ),
        NoteDocument(
          id: 'linked',
          text: 'Cached markdown body',
          source: NoteReference(
            sourceId: 'obsidian',
            path: graphNote.absolutePath,
          ),
        ),
        NoteDocument(
          id: 'repeated',
          text: 'Older body',
          source: NoteReference(
            sourceId: 'obsidian',
            path: graphNote.absolutePath,
          ),
        ),
      ]);
      final vm = ResourcesViewModel(notes: notes, vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      final gallery = find.byKey(const ValueKey('markdown-gallery'));
      expect(gallery, findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      for (final title in ['Graph file', 'Unlinked sticker']) {
        expect(
          find.descendant(of: gallery, matching: find.text(title)),
          findsOneWidget,
        );
      }
      expect(find.text('Obsidian original'), findsNothing);
      expect(find.text('Elsewhere'), findsNothing);
      expect(find.text('Graph file'), findsOneWidget);
      expect(find.text('Cached markdown body'), findsNothing);
      await tester.ensureVisible(find.text('Graph file'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graph file'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-live-pane')), findsOneWidget);
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      final preview = find.byWidgetPredicate((widget) => widget is Markdown);
      final field = find.byKey(const ValueKey('resource-note-body'));
      expect(field, findsNothing);
      expect(find.text('План', findRichText: true), findsWidgets);
      expect(find.text('# План', findRichText: true), findsNothing);
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
      expect(find.byIcon(Icons.check_box), findsOneWidget);
      expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
      await tester.drag(preview, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: preview, matching: find.byType(Table)),
        findsOneWidget,
      );
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, graphBody);
      const edited = '# Новый план\n\n- **Новый пункт**\n';
      await tester.enterText(field, edited);
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      expect(find.text('Новый план', findRichText: true), findsWidgets);
      expect(find.text('Новый пункт', findRichText: true), findsWidgets);
      expect(find.text('•'), findsOneWidget);
      expect(files.files[graphNote.absolutePath], graphBody);
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, edited);
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      expect(find.text('Изменения не сохранены'), findsNothing);
      expect(files.files[graphNote.absolutePath], edited);
      expect(files.files[vaultNote.absolutePath], 'Vault body');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-obsidian')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-obsidian')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Obsidian original'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Obsidian original'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-live-pane')), findsOneWidget);
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      expect(find.text('Vault body', findRichText: true), findsWidgets);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    });
  }

  testWidgets(
    'Obsidian errors do not hide local markdown and source updates rebuild the panel',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final files = _Library();
      files.obsidianState = VaultState(
        vaultPath: '/Vault',
        error: 'Vault unavailable',
      );
      final notes = MemoryCanvasNotes();
      final vm = ResourcesViewModel(notes: notes, vault: files);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Vault unavailable'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-obsidian')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-obsidian')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Vault unavailable'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-all')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-all')));
      await tester.pumpAndSettle();
      final added = _note('/Pulse/Notes/New markdown.md', 'New markdown');
      files.graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [added],
      );
      files.source.emit(VaultState(vaultPath: '/Pulse', notes: [added]));
      await tester.pumpAndSettle();
      expect(find.text('New markdown'), findsOneWidget);
      expect(find.textContaining('Vault unavailable'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );
}
