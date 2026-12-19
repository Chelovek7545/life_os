import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/theme/app_colors.dart';
import 'package:life_os/core/ui/scroll/header_glass.dart';
import 'package:life_os/features/settings/settings_service.dart';
import 'package:life_os/features/resources/presentation/widgets/library_item.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/features/resources/presentation/widgets/resource_card.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:path/path.dart' as p;

LibraryItem _item(
  String title,
  LibraryFilter kind,
  String directory, {
  Future<void> Function(String)? onMove,
}) => LibraryItem(
  id: title,
  title: title,
  searchText: title,
  kind: kind,
  modifiedAt: DateTime(2026, 12, 12),
  directory: directory,
  onMove: onMove,
  builder: (_) => ResourceCard(
    title: title,
    label: kind.name,
    icon: Icons.link,
    modifiedAt: DateTime(2026, 12, 12),
  ),
  listBuilder: (_) => ResourceCard(
    title: title,
    label: kind.name,
    icon: Icons.link,
    modifiedAt: DateTime(2026, 12, 12),
    list: true,
  ),
);

class _MeasuredItem extends LibraryItem {
  _MeasuredItem(int index, this.onRead)
    : super(
        id: '$index',
        title: '$index',
        searchText: '$index',
        kind: LibraryFilter.other,
        modifiedAt: DateTime(2026),
        directory: p.join('/Attachments', 'Folder${index % 100}'),
        builder: (_) => const SizedBox(),
      );
  final VoidCallback onRead;
  @override
  String? get directory {
    onRead();
    return super.directory;
  }
}

void main() {
  for (final kind in [
    LibraryFilter.notes,
    LibraryFilter.links,
    LibraryFilter.photo,
  ]) {
    testWidgets('system Back follows folder history in ${kind.name}', (
      tester,
    ) async {
      final root = p.normalize('/${kind.name}');
      final parent = p.join(root, 'Parent');
      final nested = p.join(parent, 'Nested');
      final browser = MarkdownNotesPanel(
        state: VaultState(vaultPath: root, directories: [parent, nested]),
        libraryItems: const [],
        libraryFolders: {
          kind: LibraryFolderSource(root: root, directories: [parent, nested]),
        },
        onOpen: (_, {required editing}) async {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(body: browser),
                  ),
                ),
                child: const Text('Open resources'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open resources'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('library-filter-${kind.name}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(parent)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(nested)));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(nested)), findsOneWidget);
      expect(find.text('Open resources'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('library-forward')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(nested)), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(parent)), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('library-back')))
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open resources'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('inactive resource browser does not consume system Back', (
    tester,
  ) async {
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: ValueListenableBuilder(
                      valueListenable: active,
                      builder: (_, enabled, _) => TickerMode(
                        enabled: enabled,
                        child: MarkdownNotesPanel(
                          state: VaultState(vaultPath: '/Notes'),
                          libraryItems: const [],
                          onOpen: (_, {required editing}) async {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('Root'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Root'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-notes')));
    await tester.pumpAndSettle();
    active.value = false;
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Root'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling folder tiles does not rescan all material paths', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var reads = 0;
    final items = [
      for (var index = 0; index < 1000; index++)
        _MeasuredItem(index, () => reads++),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MarkdownNotesPanel(
            state: VaultState(vaultPath: '/Notes'),
            libraryItems: items,
            onOpen: (_, {required editing}) async {},
            libraryFolders: {
              LibraryFilter.other: LibraryFolderSource(
                root: '/Attachments',
                directories: [
                  for (var index = 0; index < 100; index++)
                    p.join('/Attachments', 'Folder$index'),
                ],
              ),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-other')));
    await tester.pumpAndSettle();
    final before = reads;
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('markdown-gallery')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    for (final offset in [200.0, 600.0, 1000.0, 1400.0]) {
      scroll.position.jumpTo(offset);
      await tester.pumpAndSettle();
    }
    expect(reads, before);
    expect(tester.takeException(), isNull);
  });
  for (final kind in [
    LibraryFilter.notes,
    LibraryFilter.links,
    LibraryFilter.photo,
  ]) {
    testWidgets(
      'folder context menu renames and confirms deletion in ${kind.name}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1400, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = p.normalize(
          kind == LibraryFilter.notes
              ? '/Notes'
              : kind == LibraryFilter.links
              ? '/Links'
              : '/Attachments',
        );
        final original = p.join(root, 'Initial');
        final directories = ValueNotifier([original]);
        addTearDown(directories.dispose);
        final deleted = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ValueListenableBuilder(
                  valueListenable: directories,
                  builder: (_, paths, _) => MarkdownNotesPanel(
                    state: VaultState(
                      vaultPath: kind == LibraryFilter.notes ? root : '/Notes',
                      directories: kind == LibraryFilter.notes ? paths : [],
                    ),
                    libraryItems: const [],
                    onOpen: (_, {required editing}) async {},
                    libraryFolders: {
                      kind: LibraryFolderSource(
                        root: root,
                        directories: paths,
                        renameFolder: (path, name) async {
                          if (name == 'Occupied') {
                            throw const MarkdownNoteNameConflict();
                          }
                          final next = p.join(p.dirname(path), name);
                          directories.value = [next];
                          return next;
                        },
                        deleteFolder: (path) async {
                          deleted.add(path);
                          directories.value = [];
                          return true;
                        },
                      ),
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('library-filter-${kind.name}')));
        await tester.pumpAndSettle();
        final tools = find.byKey(const ValueKey('library-tools'));
        expect(
          tester.getRect(find.byKey(ValueKey(original))).top -
              tester.getRect(tools).bottom,
          closeTo(10, .1),
        );
        Future<void> menu(String path) async {
          final gesture = await tester.startGesture(
            tester.getCenter(find.byKey(ValueKey(path))),
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await gesture.up();
          await tester.pumpAndSettle();
        }

        await menu(original);
        await tester.tap(find.text('Переименовать папку'));
        await tester.pumpAndSettle();
        final name = find.byKey(const ValueKey('markdown-folder-name'));
        expect(tester.widget<TextField>(name).controller!.text, 'Initial');
        await tester.enterText(name, 'Occupied');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Переименовать'));
        await tester.pumpAndSettle();
        expect(
          find.text('В этой папке уже есть файл или папка с таким названием.'),
          findsOneWidget,
        );
        await tester.enterText(name, 'Renamed');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Переименовать'));
        await tester.pumpAndSettle();
        final renamed = p.join(root, 'Renamed');
        expect(find.byKey(ValueKey(original)), findsNothing);
        expect(find.byKey(ValueKey(renamed)), findsOneWidget);
        await menu(renamed);
        await tester.tap(find.text('Удалить папку'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Backups/ResourceFolders'), findsOneWidget);
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        expect(deleted, isEmpty);
        await menu(renamed);
        await tester.tap(find.text('Удалить папку'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('resource-folder-delete-confirm')),
        );
        await tester.pumpAndSettle();
        expect(deleted, [renamed]);
        expect(find.byKey(ValueKey(renamed)), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (kind, list, pointer, scale) in [
    (LibraryFilter.links, false, PointerDeviceKind.mouse, 1.0),
    (LibraryFilter.links, true, PointerDeviceKind.mouse, 1.0),
    (LibraryFilter.photo, false, PointerDeviceKind.mouse, 1.0),
    (LibraryFilter.photo, true, PointerDeviceKind.touch, 1.7),
    (LibraryFilter.tables, false, PointerDeviceKind.mouse, 1.0),
    (LibraryFilter.other, false, PointerDeviceKind.touch, 2.8),
  ]) {
    testWidgets(
      'drag ${kind.name} into folders and back to root, list $list, $pointer, scale $scale',
      (tester) async {
        final width = pointer == PointerDeviceKind.touch ? 360.0 : 1400.0;
        await tester.binding.setSurfaceSize(Size(width, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final current = ValueNotifier('/Library');
        addTearDown(current.dispose);
        final moves = <String>[];
        final root = kind == LibraryFilter.links ? '/Links' : '/Attachments';
        current.value = root;
        final folder = p.join(root, 'Research folder with a long title');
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
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ValueListenableBuilder(
                  valueListenable: current,
                  builder: (_, directory, _) => MarkdownNotesPanel(
                    state: VaultState(vaultPath: '/Notes'),
                    onOpen: (_, {required editing}) async {},
                    libraryItems: [
                      _item(
                        'Drag me',
                        kind,
                        directory,
                        onMove: (path) async {
                          moves.add(path);
                          current.value = path;
                        },
                      ),
                    ],
                    libraryFolders: {
                      kind: LibraryFolderSource(
                        root: root,
                        directories: [folder],
                      ),
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chip = find.byKey(ValueKey('library-filter-${kind.name}'));
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        if (list) {
          await tester.ensureVisible(
            find.byKey(const ValueKey('library-list')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('library-list')));
          await tester.pumpAndSettle();
        }
        final item = find.byKey(const ValueKey('Drag me'));
        final target = find.byKey(ValueKey(folder));
        Future<void> dragTo(Finder destination) async {
          final gesture = await tester.startGesture(
            tester.getCenter(item),
            kind: pointer,
          );
          if (pointer == PointerDeviceKind.touch) {
            await tester.pump(
              kLongPressTimeout + const Duration(milliseconds: 100),
            );
          }
          await gesture.moveBy(const Offset(3, -3));
          await tester.pump();
          await gesture.moveTo(tester.getCenter(destination));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
        }

        await dragTo(target);
        expect(moves, hasLength(1));
        expect(p.equals(moves.single, folder), isTrue);
        expect(item, findsNothing);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(item, findsOneWidget);
        await dragTo(find.byKey(const ValueKey('library-root')));
        expect(moves, hasLength(2));
        expect(p.equals(moves.last, root), isTrue);
        expect(item, findsNothing);
        await tester.tap(find.byKey(const ValueKey('library-root')));
        await tester.pumpAndSettle();
        expect(item, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (width, scale) in [(1400.0, 1.0), (360.0, 1.0), (360.0, 1.7)]) {
    testWidgets(
      'header and framed filters stay fixed above scrolling cards at $width, scale $scale',
      (tester) async {
        final previousBlur = SettingsService.hasBlur.value;
        SettingsService.hasBlur.value = true;
        addTearDown(() => SettingsService.hasBlur.value = previousBlur);
        await tester.binding.setSurfaceSize(Size(width, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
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
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: MarkdownNotesPanel(
                  state: VaultState(
                    vaultPath: '/Notes',
                    notes: [
                      for (var index = 0; index < 30; index++)
                        VaultNote(
                          absolutePath: '/Notes/Note$index.md',
                          relativePath: 'Note$index.md',
                          title: 'Note$index',
                          content:
                              '---\ntags: [design]\nprojects: [project]\n---\nPreview $index',
                          modifiedAt: DateTime(
                            2026,
                            12,
                            12,
                          ).subtract(Duration(minutes: index)),
                        ),
                    ],
                  ),
                  libraryItems: const [],
                  onOpen: (_, {required editing}) async {},
                  libraryActions: [
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: () {},
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final gallery = find.byKey(const ValueKey('markdown-gallery'));
        final header = find.byKey(const ValueKey('library-header-gradient'));
        final search = find.byKey(const ValueKey('markdown-search'));
        final tools = find.byKey(const ValueKey('library-tools'));
        final headerContents = find.byKey(const ValueKey('library-header'));
        final blurFilters = find.descendant(
          of: headerContents,
          matching: find.byType(BackdropFilter),
        );
        expect(find.byType(BackdropGroup), findsOneWidget);
        expect(blurFilters.evaluate().length, greaterThanOrEqualTo(12));
        expect(
          tester
              .widgetList<BackdropFilter>(blurFilters)
              .every((filter) => filter.enabled),
          isTrue,
        );
        expect(
          find.ancestor(of: search, matching: find.byType(HeaderGlass)),
          findsOneWidget,
        );
        for (final key in ['notes.tag-filter', 'notes.project-filter']) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(BackdropFilter),
            ),
            findsOneWidget,
          );
        }
        await tester.tap(find.byKey(const ValueKey('library-filter-notes')));
        await tester.pumpAndSettle();
        await tester.enterText(search, 'Note');
        await tester.pumpAndSettle();
        final controller = tester.widget<TextField>(search).controller;
        final focus = tester
            .widget<EditableText>(
              find.descendant(of: search, matching: find.byType(EditableText)),
            )
            .focusNode;
        expect(focus.hasFocus, isTrue);
        SettingsService.hasBlur.value = false;
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<BackdropFilter>(blurFilters)
              .every((filter) => !filter.enabled),
          isTrue,
        );
        expect(tester.widget<TextField>(search).controller, same(controller));
        expect(controller!.text, 'Note');
        expect(focus.hasFocus, isTrue);
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('library-filter-notes')),
              )
              .selected,
          isTrue,
        );
        SettingsService.hasBlur.value = true;
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<BackdropFilter>(blurFilters)
              .every((filter) => filter.enabled),
          isTrue,
        );
        for (final key in [
          'notes.tag-filter',
          'notes.project-filter',
          'library-grid',
          'library-list',
        ]) {
          expect(
            find.descendant(of: tools, matching: find.byKey(ValueKey(key))),
            findsOneWidget,
          );
        }
        expect(
          find.ancestor(
            of: find.byTooltip('Refresh'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material &&
                  widget.shape is StadiumBorder &&
                  (widget.shape! as StadiumBorder).side.color ==
                      AppColors.inputBorderGlass,
            ),
          ),
          findsOneWidget,
        );
        final beforeHeader = tester.getRect(header);
        final surface = tester.getRect(
          find.byKey(const ValueKey('library-header-surface')),
        );
        expect(beforeHeader.top, surface.top);
        expect(beforeHeader.height, closeTo(surface.height + 24, .01));
        final initialGradient =
            (tester.widget<DecoratedBox>(header).decoration as BoxDecoration)
                    .gradient!
                as LinearGradient;
        expect(initialGradient.stops, [0, .35, .76, 1]);
        expect(initialGradient.colors, [
          AppColors.surfaceDim,
          AppColors.surfaceDim.withValues(alpha: .85),
          AppColors.surfaceDim.withValues(alpha: .48),
          AppColors.surfaceDim.withValues(alpha: 0),
        ]);
        final beforeSearch = tester.getRect(search);
        final first = find.byKey(const ValueKey('/Notes/Note0.md'));
        final beforeCard = tester.getRect(first);
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: gallery, matching: find.byType(Scrollable)).first,
        );
        scroll.position.jumpTo(120);
        await tester.pumpAndSettle();
        expect(tester.getRect(header), beforeHeader);
        expect(tester.getRect(search), beforeSearch);
        expect(tester.getRect(first).top, closeTo(beforeCard.top - 120, .01));
        expect(
          tester.getRect(first).top,
          lessThan(tester.getRect(header).bottom),
        );
        final decoration =
            tester.widget<DecoratedBox>(header).decoration as BoxDecoration;
        final gradient = decoration.gradient! as LinearGradient;
        expect(gradient, initialGradient);
        expect(gradient.colors.last.a, 0);
        scroll.position.jumpTo(500);
        await tester.pumpAndSettle();
        expect(tester.getRect(header), beforeHeader);
        await tester.ensureVisible(
          find.byKey(const ValueKey('notes.tag-filter')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('notes.tag-filter')));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(PopupMenuItem<int>, '#design'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('flat All and real category folders at $width, scale $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final directories = ValueNotifier(['/Links/Research', '/Links/Empty']);
      addTearDown(directories.dispose);
      final created = <String>[];
      final opened = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: AppColors.surfaceDim,
          ),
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
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ValueListenableBuilder(
                valueListenable: directories,
                builder: (_, paths, _) => MarkdownNotesPanel(
                  state: VaultState(
                    vaultPath: '/Notes',
                    directories: const ['/Notes/Medicine'],
                    notes: [
                      VaultNote(
                        absolutePath: '/Notes/Medicine/Lecture.md',
                        relativePath: 'Medicine/Lecture.md',
                        title: 'Lecture',
                        content: 'Breathing notes',
                        modifiedAt: DateTime(2026),
                      ),
                    ],
                  ),
                  onOpen: (note, {required editing}) async =>
                      opened.add(note.absolutePath),
                  libraryItems: [
                    _item('Reference', LibraryFilter.links, '/Links/Research'),
                    _item(
                      'Budget.csv',
                      LibraryFilter.tables,
                      '/Attachments/Lab',
                    ),
                    _item('Photo.png', LibraryFilter.photo, '/Attachments/Lab'),
                  ],
                  libraryFolders: {
                    LibraryFilter.links: LibraryFolderSource(
                      root: '/Links',
                      directories: paths,
                      createFolder: (parent, name) async {
                        final path = p.join(parent, name);
                        directories.value = [...directories.value, path];
                        created.add(path);
                        return path;
                      },
                    ),
                    for (final kind in [
                      LibraryFilter.tables,
                      LibraryFilter.photo,
                      LibraryFilter.other,
                    ])
                      kind: LibraryFolderSource(
                        root: '/Attachments',
                        directories: const ['/Attachments/Lab'],
                        createFolder: (parent, name) async {
                          created.add('$parent/$name');
                          return '$parent/$name';
                        },
                      ),
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('/Links/Research')), findsNothing);
      expect(find.byKey(const ValueKey('/Notes/Medicine')), findsNothing);
      final search = find.byKey(const ValueKey('markdown-search'));
      await tester.enterText(search, 'Lecture');
      await tester.pumpAndSettle();
      final lecture = find.byKey(const ValueKey('/Notes/Medicine/Lecture.md'));
      expect(lecture, findsOneWidget);
      await tester.ensureVisible(lecture);
      await tester.pumpAndSettle();
      await tester.tap(lecture);
      await tester.pumpAndSettle();
      expect(opened, ['/Notes/Medicine/Lecture.md']);
      await tester.ensureVisible(search);
      await tester.pumpAndSettle();
      await tester.enterText(search, '');
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-links')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-filter-links')));
      await tester.pumpAndSettle();
      final research = find.byKey(const ValueKey('/Links/Research'));
      await tester.ensureVisible(research);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('Reference')), findsNothing);
      await tester.tap(research);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('Reference')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('library-up')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-up')));
      await tester.pumpAndSettle();
      expect(research, findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('library-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('Reference')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-create-folder')),
      );
      await tester.tap(find.byKey(const ValueKey('library-create-folder')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('markdown-folder-name')),
        'Articles',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Создать'));
      await tester.pumpAndSettle();
      expect(created, hasLength(1));
      expect(p.equals(created.single, '/Links/Research/Articles'), isTrue);
      expect(find.byKey(ValueKey(created.single)), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-list')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ResourceCard>(find.byType(ResourceCard)).list,
        isTrue,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-photo')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-photo')));
      await tester.pumpAndSettle();
      final lab = find.byKey(const ValueKey('/Attachments/Lab'));
      await tester.ensureVisible(lab);
      await tester.pumpAndSettle();
      await tester.tap(lab);
      await tester.pumpAndSettle();
      expect(find.text('Photo.png'), findsOneWidget);
      expect(find.text('Budget.csv'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-tables')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-tables')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(lab);
      await tester.pumpAndSettle();
      await tester.tap(lab);
      await tester.pumpAndSettle();
      expect(find.text('Budget.csv'), findsOneWidget);
      expect(find.text('Photo.png'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
