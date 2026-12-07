import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:life_os/core/theme/app_text_styles.dart';
import 'package:path/path.dart' as p;

VaultNote file(
  String name,
  String content, {
  String folder = '',
  int day = 9,
}) => VaultNote(
  absolutePath: '/Notes/${folder.isEmpty ? '' : '$folder/'}$name.md',
  relativePath: '$name.md',
  title: name,
  content: content,
  modifiedAt: DateTime(2026, 11, day, 21, 37),
);

Widget folderGallery({
  required VaultState state,
  Future<String> Function(String, String)? onMove,
  Future<void> Function(VaultNote, {required bool editing})? onOpen,
}) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: SingleChildScrollView(
      child: MarkdownNotesPanel(
        state: state,
        onOpen: onOpen ?? (_, {required editing}) async {},
        onMove: onMove,
      ),
    ),
  ),
);

void main() {
  final notes = [
    file(
      'Some thoughts',
      '# Some thoughts\nИдеи и заметки по графу, возможные связи и структура.\n– Узлы: задачи, проекты, заметки…',
    ),
    file(
      'Pulse: идеи',
      '- [x] Карточки заметок\n- [ ] Ворклоги в задачах\n- [ ] Плагин-система',
      folder: 'Идеи',
      day: 8,
    ),
    file(
      'Биокомпьютинг',
      'План развития и изучения:\n1. Базовая нейробиология\n2. Органоиды и MEA',
      folder: 'Проекты',
      day: 7,
    ),
    file(
      'Микробиология',
      '## Пигменты бактерий\n• Каротиноиды — защита от УФ\n• Феназины — антимикробное действие',
      folder: 'Учёба',
      day: 6,
    ),
    file(
      'Draft Template',
      'Шаблон для заметок по лекциям:\n– Структура\n– Основные понятия\n– Схемы и связи',
      day: 5,
    ),
    file(
      'Нейрофизиология',
      'Заметки по потенциалу действия и синаптической передаче.',
      day: 4,
    ),
  ];
  Widget panel({
    required Future<void> Function(VaultNote, {required bool editing}) onOpen,
    double scale = 1,
    Locale locale = const Locale('ru'),
  }) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: MarkdownNotesPanel(
            state: VaultState(vaultPath: '/Notes', notes: notes),
            onOpen: onOpen,
          ),
        ),
      ),
    ),
  );

  for (final width in [360.0, 1200.0]) {
    testWidgets(
      'a single note is square at width $width with standard typography',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final note = file('Only note', 'This excerpt comes from the file.');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarkdownNotesPanel(
                  state: VaultState(vaultPath: '/Notes', notes: [note]),
                  onOpen: (_, {required editing}) async {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final size = tester.getSize(find.byKey(ValueKey(note.absolutePath)));
        expect(size.width, closeTo(size.height, .01));
        expect(size.width, lessThanOrEqualTo(220));
        expect(
          tester
              .widget<Text>(find.text('Markdown-заметки графа'))
              .style!
              .fontSize,
          18,
        );
        expect(
          tester.widget<Text>(find.text('Only note')).style!.fontSize,
          AppTypography.bodyMd.fontSize,
        );
        final preview = tester
            .widgetList<Text>(find.byType(Text))
            .singleWhere(
              (text) =>
                  text.textSpan?.toPlainText().contains(
                    'This excerpt comes from the file.',
                  ) ??
                  false,
            );
        expect(preview.style!.fontSize, AppTypography.bodySm.fontSize);
        expect(
          tester.getSize(find.byWidget(preview)).height,
          greaterThanOrEqualTo(19),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'gallery searches names and Markdown text without mixing source files',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? opened;
      bool? openedForEditing;
      Widget gallery(Locale locale) => panel(
        locale: locale,
        onOpen: (note, {required editing}) async {
          opened = note.absolutePath;
          openedForEditing = editing;
        },
      );
      await tester.pumpWidget(gallery(const Locale('en')));
      await tester.pumpAndSettle();
      expect(find.text('Nov 9, 2026, 9:37 PM'), findsOneWidget);
      await tester.pumpWidget(gallery(const Locale('ru')));
      await tester.pumpAndSettle();
      expect(find.textContaining('9 нояб. 2026'), findsOneWidget);
      expect(find.textContaining('21:37'), findsNWidgets(3));
      expect(find.text('Идеи'), findsOneWidget);
      expect(find.text('Pulse: идеи'), findsNothing);
      final first = tester.getRect(find.text('Идеи'));
      final second = tester.getRect(find.text('Проекты'));
      expect(first.top, lessThan(second.bottom));
      expect(first.left, lessThan(second.left));
      final firstCard = tester.getSize(
        find.byKey(ValueKey(p.normalize('/Notes/Идеи'))),
      );
      expect(firstCard.width, greaterThanOrEqualTo(firstCard.height));
      expect(firstCard.width, lessThan(400));
      expect(firstCard.height, lessThanOrEqualTo(220));
      final secondCard = tester.getSize(
        find.byKey(ValueKey(p.normalize('/Notes/Проекты'))),
      );
      expect(firstCard.width / secondCard.width, closeTo(1.5, .01));
      expect(secondCard.width, greaterThanOrEqualTo(secondCard.height));
      final nextRowFirst = tester.getSize(
        find.byKey(ValueKey(notes[4].absolutePath)),
      );
      final nextRowSecond = tester.getSize(
        find.byKey(ValueKey(notes[5].absolutePath)),
      );
      expect(nextRowSecond.width / nextRowFirst.width, closeTo(1.5, .01));
      await tester.tap(find.text('Идеи'));
      await tester.pumpAndSettle();
      expect(find.text('Pulse: идеи'), findsOneWidget);
      expect(find.text('Some thoughts'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('markdown-folder-root')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('markdown-search')),
        'КАРОТИНОИДЫ',
      );
      await tester.pumpAndSettle();
      expect(find.text('Микробиология'), findsOneWidget);
      expect(find.text('Some thoughts'), findsNothing);
      await tester.tap(find.text('Микробиология'));
      await tester.pumpAndSettle();
      expect(opened, notes[3].absolutePath);
      expect(openedForEditing, isFalse);
      await tester.enterText(
        find.byKey(const ValueKey('markdown-search')),
        'нет такого текста',
      );
      await tester.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      expect(find.text('Some thoughts'), findsOneWidget);
      await tester.tap(find.byTooltip('Действия заметки').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактировать'));
      await tester.pumpAndSettle();
      expect(opened, notes[0].absolutePath);
      expect(openedForEditing, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final width in [360.0, 1100.0]) {
    testWidgets(
      'empty folders use square tiles and nested navigation at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 950));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = p.normalize('/Notes');
        final folder = p.join(root, 'Empty');
        final data = ValueNotifier(
          VaultState(vaultPath: root, directories: [folder]),
        );
        addTearDown(data.dispose);
        String? createdIn;
        String? movedTo;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ValueListenableBuilder<VaultState>(
                  valueListenable: data,
                  builder: (context, state, _) => MarkdownNotesPanel(
                    state: state,
                    onOpen: (_, {required editing}) async {},
                    onCreateFolder: (directory, name) async {
                      final path = p.join(directory, name);
                      data.value = VaultState(
                        vaultPath: root,
                        notes: data.value.notes,
                        directories: [...data.value.directories, path],
                      );
                      return path;
                    },
                    onCreate: (directory) async {
                      createdIn = directory;
                      final note = VaultNote(
                        absolutePath: p.join(directory, 'Created.md'),
                        relativePath: 'Created.md',
                        title: 'Created',
                        modifiedAt: DateTime(2026, 12, 6),
                      );
                      data.value = VaultState(
                        vaultPath: root,
                        notes: [...data.value.notes, note],
                        directories: data.value.directories,
                      );
                      return note;
                    },
                    onMove: (path, directory) async {
                      movedTo = directory;
                      final next = p.join(directory, p.basename(path));
                      data.value = VaultState(
                        vaultPath: root,
                        directories: data.value.directories,
                        notes: [
                          for (final note in data.value.notes)
                            VaultNote(
                              absolutePath: next,
                              relativePath: 'Created.md',
                              title: note.title,
                              modifiedAt: note.modifiedAt,
                            ),
                        ],
                      );
                      return next;
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final size = tester.getSize(find.byKey(ValueKey(folder)));
        expect(size.width, closeTo(size.height, .01));
        expect(find.text('Пустая папка'), findsOneWidget);
        await tester.tap(find.text('Empty'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('Новая папка'));
        await tester.tap(find.byTooltip('Новая папка'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('markdown-folder-name')),
          'Nested',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Создать'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tap(find.text('Nested'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('markdown-create')));
        await tester.pumpAndSettle();
        expect(createdIn, p.join(folder, 'Nested'));
        expect(find.text('Created'), findsOneWidget);
        await tester.tap(find.byTooltip('Действия заметки'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Переместить в папку…'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Заметки'),
          ),
        );
        await tester.pumpAndSettle();
        expect(movedTo, root);
        expect(find.text('Created'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('markdown-folder-root')));
        await tester.pumpAndSettle();
        expect(find.text('Created'), findsOneWidget);
        expect(find.text('Empty'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('notes drag into folders and back to the path with $kind', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = p.normalize('/Notes');
      final folder = p.join(root, 'Folder');
      final original = file('Dragged', 'Keep this text');
      final state = ValueNotifier(
        VaultState(vaultPath: root, directories: [folder], notes: [original]),
      );
      addTearDown(state.dispose);
      final moves = <(String, String)>[];
      var opens = 0;
      await tester.pumpWidget(
        ValueListenableBuilder<VaultState>(
          valueListenable: state,
          builder: (_, value, _) => folderGallery(
            state: value,
            onOpen: (_, {required editing}) async => opens++,
            onMove: (path, directory) async {
              moves.add((path, directory));
              final next = p.join(directory, p.basename(path));
              state.value = VaultState(
                vaultPath: root,
                directories: [folder],
                notes: [
                  VaultNote(
                    absolutePath: next,
                    relativePath: p.relative(next, from: root),
                    title: original.title,
                    content: original.content,
                    modifiedAt: original.modifiedAt,
                  ),
                ],
              );
              return next;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<TestGesture> startNoteDrag(String path) async {
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(ValueKey(path))),
          kind: kind,
        );
        if (kind == PointerDeviceKind.touch) {
          await tester.pump(
            kLongPressTimeout + const Duration(milliseconds: 50),
          );
        }
        await gesture.moveBy(const Offset(24, 0));
        await tester.pump();
        return gesture;
      }

      final drag = await startNoteDrag(original.absolutePath);
      expect(
        find.byKey(const ValueKey('markdown-note-drag-feedback')),
        findsOneWidget,
      );
      await drag.moveTo(tester.getCenter(find.byKey(ValueKey(folder))));
      await tester.pumpAndSettle();
      final folderDecoration =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: find.byKey(ValueKey(folder)),
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      expect(
        (folderDecoration.border! as Border).top.color,
        AppColors.primaryContainer,
      );
      expect(moves, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(moves, [(original.absolutePath, folder)]);
      expect(opens, 0);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(ValueKey(original.absolutePath)), findsNothing);
      expect(
        find.byKey(const ValueKey('markdown-note-drag-feedback')),
        findsNothing,
      );
      await tester.tap(find.byKey(ValueKey(folder)));
      await tester.pumpAndSettle();
      final movedPath = p.join(folder, 'Dragged.md');
      expect(find.byKey(ValueKey(movedPath)), findsOneWidget);
      final back = await startNoteDrag(movedPath);
      await back.moveTo(
        tester.getCenter(find.byKey(const ValueKey('markdown-folder-root'))),
      );
      await tester.pumpAndSettle();
      await back.up();
      await tester.pumpAndSettle();
      expect(moves, [(original.absolutePath, folder), (movedPath, root)]);
      expect(opens, 0);
      expect(find.text('Dragged'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('markdown-folder-root')));
      await tester.pumpAndSettle();
      expect(find.text('Dragged'), findsOneWidget);
      expect(state.value.notes.single.content, original.content);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('cancelled and conflicting drops keep the note in place', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final folder = p.normalize('/Notes/Folder');
    final note = file('Original', 'Keep this text');
    var moves = 0;
    await tester.pumpWidget(
      folderGallery(
        state: VaultState(
          vaultPath: '/Notes',
          directories: [folder],
          notes: [note],
        ),
        onMove: (_, _) async {
          moves++;
          throw const MarkdownNoteNameConflict();
        },
      ),
    );
    await tester.pumpAndSettle();
    final source = find.byKey(ValueKey(note.absolutePath));
    final cancelled = await tester.startGesture(
      tester.getCenter(source),
      kind: PointerDeviceKind.mouse,
    );
    await cancelled.moveBy(const Offset(24, 0));
    await tester.pump();
    await cancelled.moveTo(const Offset(30, 850));
    await cancelled.up();
    await tester.pumpAndSettle();
    expect(moves, 0);
    expect(source, findsOneWidget);
    expect(
      find.byKey(const ValueKey('markdown-note-drag-feedback')),
      findsNothing,
    );
    final conflicting = await tester.startGesture(
      tester.getCenter(source),
      kind: PointerDeviceKind.mouse,
    );
    await conflicting.moveBy(const Offset(24, 0));
    await tester.pump();
    await conflicting.moveTo(tester.getCenter(find.byKey(ValueKey(folder))));
    await tester.pump();
    await conflicting.up();
    await tester.pumpAndSettle();
    expect(moves, 1);
    expect(source, findsOneWidget);
    expect(
      find.text('В этой папке уже есть заметка с таким названием.'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'drops into the current folder and read-only galleries do nothing',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final folder = p.normalize('/Notes/Folder');
      final note = file('Folder note', 'Already here', folder: 'Folder');
      var moves = 0;
      final state = VaultState(
        vaultPath: '/Notes',
        directories: [folder],
        notes: [note],
      );
      await tester.pumpWidget(
        folderGallery(
          state: state,
          onMove: (path, _) async {
            moves++;
            return path;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('markdown-search')),
        'Folder',
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey(note.absolutePath))),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.byKey(ValueKey(folder))));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(moves, 0);
      expect(find.byKey(ValueKey(note.absolutePath)), findsOneWidget);
      await tester.pumpWidget(folderGallery(state: state));
      await tester.pumpAndSettle();
      final readOnly = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey(note.absolutePath))),
        kind: PointerDeviceKind.mouse,
      );
      await readOnly.moveBy(const Offset(24, 0));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('markdown-note-drag-feedback')),
        findsNothing,
      );
      await readOnly.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a touch swipe scrolls notes without starting a drag or opening one',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final notes = List.generate(
        40,
        (index) => file('Note $index', 'Content', day: index + 1),
      );
      var moves = 0;
      var opens = 0;
      await tester.pumpWidget(
        folderGallery(
          state: VaultState(vaultPath: '/Notes', notes: notes),
          onOpen: (_, {required editing}) async => opens++,
          onMove: (path, _) async {
            moves++;
            return path;
          },
        ),
      );
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(MarkdownNotesPanel),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(scroll.position.pixels, 0);
      await tester.drag(
        find.byKey(ValueKey(notes.last.absolutePath)),
        const Offset(0, -130),
      );
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(moves, 0);
      expect(opens, 0);
      expect(
        find.byKey(const ValueKey('markdown-note-drag-feedback')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('failed deletion keeps the note and reports the error', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MarkdownNotesPanel(
              state: VaultState(vaultPath: '/Notes', notes: [notes.first]),
              onOpen: (_, {required editing}) async {},
              onDelete: (_) async => throw StateError('Access denied'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Действия заметки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить заметку'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('markdown-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Some thoughts'), findsOneWidget);
    expect(find.textContaining('Не удалось удалить заметку:'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'the gallery remains usable with a narrow viewport and enlarged text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        panel(onOpen: (_, {required editing}) async {}, scale: 1.7),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('markdown-search')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.byKey(const ValueKey('markdown-search')),
        'потенциалу',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Нейрофизиология'));
      expect(find.text('Нейрофизиология'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
