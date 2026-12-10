import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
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

VaultNote _note(String path, String title) => VaultNote(
  absolutePath: path,
  relativePath: '$title.md',
  title: title,
  modifiedAt: DateTime(2026, 11, 12),
  content: 'Body of $title',
);

void main() {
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
    final body = find.byKey(const ValueKey('markdown-note-text'));
    final confirmation = find.byKey(const ValueKey('unsaved-changes-dialog'));
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    await tester.tap(find.text('Отмена'));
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
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(files.files['/Pulse/Notes/Created safely.md'], 'New draft');

    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.enterText(title, 'Discarded');
    await tester.enterText(body, 'Discard me');
    await tester.tap(find.text('Отмена'));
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
    await tester.tap(find.text('Vault note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактирование'));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('resource-note-body'));
    await tester.enterText(body, 'Unsaved changes');
    await tester.tap(find.byTooltip('Переименовать заметку'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('markdown-rename-title')),
      'Renamed',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Переименовать'));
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
      expect(find.text('Пока нет Markdown-заметок'), findsOneWidget);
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
      final body = find.byKey(const ValueKey('markdown-note-text'));
      final create = find.widgetWithText(FilledButton, 'Создать .md');
      final conflict = find.text(const MarkdownNoteNameConflict().toString());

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
      expect(find.text('Another name'), findsOneWidget);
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
      final vm = ResourcesViewModel(notes: notes);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ResourcesScreen(viewModel: vm)),
        ),
      );
      await tester.pump();
      expect(find.text('Ресурсы и заметки'), findsOneWidget);
      expect(find.text('Интеграция с хранилищем отключена.'), findsOneWidget);
      expect(find.text('Markdown-заметки графа'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Нет локальных стикеров на графах.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );

  for (final width in [1100.0, 360.0]) {
    testWidgets(
      'vault panel follows saved settings and preserves Markdown search at $width',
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
        if (width >= 840) {
          expect(after.width, greaterThan(before.width));
        } else {
          expect(after.top, lessThan(before.top));
        }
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
        expect(find.text('Vault original'), findsOneWidget);
        expect(find.text('Local note'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('separate file panels open originals and fit width $width', (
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
      final obsidianPosition = tester.getTopLeft(
        find
            .ancestor(
              of: find.text('Obsidian Vault'),
              matching: find.byType(Card),
            )
            .first,
      );
      final graphPosition = tester.getTopLeft(
        find.byKey(const ValueKey('markdown-gallery')),
      );
      if (width > 840) {
        expect(graphPosition.dy, obsidianPosition.dy);
        expect(graphPosition.dx, greaterThan(obsidianPosition.dx));
      } else {
        expect(graphPosition.dy, greaterThan(obsidianPosition.dy));
      }
      expect(find.text('Obsidian original'), findsOneWidget);
      expect(find.text('Elsewhere'), findsNothing);
      expect(find.text('Graph file'), findsOneWidget);
      expect(find.text('Cached markdown body'), findsNothing);
      await tester.ensureVisible(find.text('Graph file'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graph file'));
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
      expect(preview, findsNothing);
      expect(files.files[graphNote.absolutePath], edited);
      expect(files.files[vaultNote.absolutePath], 'Vault body');
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Obsidian original'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Obsidian original'));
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
      expect(find.textContaining('Vault unavailable'), findsOneWidget);
      final added = _note('/Pulse/Notes/New markdown.md', 'New markdown');
      files.graphMarkdownState = VaultState(
        vaultPath: '/Pulse/Notes',
        notes: [added],
      );
      files.source.emit(VaultState(vaultPath: '/Pulse', notes: [added]));
      await tester.pumpAndSettle();
      expect(find.text('New markdown'), findsOneWidget);
      expect(find.textContaining('Vault unavailable'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await vm.close();
    },
  );
}
