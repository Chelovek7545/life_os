import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/resources/presentation/resources_screen.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_notes_panel.dart';
import 'package:life_os/features/resources/presentation/widgets/note_properties_panel.dart';
import 'package:life_os/features/projects/presentation/widgets/project_details_panel.dart';
import 'package:life_os/features/projects/presentation/widgets/project_notes_panel.dart';
import 'package:life_os/l10n/app_localizations.dart';
import 'package:notes_api/notes_api.dart';
import 'package:projects_api/projects_api.dart';
import 'package:projects_plugin/projects_logic.dart';
import 'package:resources_plugin/resources_plugin.dart';

class _Projects implements ProjectsQueries {
  _Projects(this.data);
  final List<Project> data;
  @override
  Stream<List<Project>> watchAllProjects() => Stream.value(data);
  @override
  Future<List<Project>> getAllProjects() async => data;
  @override
  Future<Project?> getProjectById(String id) async =>
      data.where((p) => p.id == id).firstOrNull;
}

class _DelayedProjects extends _Projects {
  _DelayedProjects(super.data);
  final changes = StreamController<List<Project>>.broadcast();
  Completer<void>? readGate;
  int reads = 0;
  @override
  Stream<List<Project>> watchAllProjects() => changes.stream;
  @override
  Future<Project?> getProjectById(String id) async {
    reads++;
    await readGate?.future;
    return super.getProjectById(id);
  }
}

class _Files extends Fake implements VaultNotesApi, NotesLibrarySourcesApi {
  _Files(List<VaultNote> notes)
    : _state = VaultState(vaultPath: '/Notes', notes: notes);
  VaultState _state;
  final data = StreamController<VaultState>.broadcast(sync: true);
  @override
  VaultState get state => _state;
  @override
  VaultState get graphMarkdownState => state;
  @override
  VaultState? get obsidianState => null;
  @override
  Stream<VaultState> watch() => data.stream;
  @override
  Future<String> readContent(String path) async =>
      state.notes.singleWhere((n) => n.absolutePath == path).content;
  @override
  Future<void> writeContent(String path, String content) async {
    data.add(
      _state = VaultState(
        vaultPath: '/Notes',
        notes: [
          for (final n in state.notes)
            VaultNote(
              absolutePath: n.absolutePath,
              relativePath: n.relativePath,
              title: n.title,
              modifiedAt: n.modifiedAt,
              content: n.absolutePath == path ? content : n.content,
            ),
        ],
      ),
    );
  }
}

class _Notes implements NotesCatalog {
  @override
  List<NoteDocument> get notes => [];
  @override
  Stream<List<NoteDocument>> watchNotes() => const Stream.empty();
}

Widget app(Widget child) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'project filter resolves IDs before the catalog stream emits and follows renames',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = Project.create(name: 'Доступный проект');
      final projects = _DelayedProjects([project])
        ..readGate = Completer<void>();
      final state = VaultState(
        vaultPath: '/Notes',
        notes: [
          VaultNote(
            absolutePath: '/Notes/Linked.md',
            relativePath: 'Linked.md',
            title: 'Linked',
            modifiedAt: DateTime(2026),
            content: '---\nprojects: [${project.id}, deleted]\n---\nBody',
          ),
          VaultNote(
            absolutePath: '/Notes/Other.md',
            relativePath: 'Other.md',
            title: 'Other',
            modifiedAt: DateTime(2026),
          ),
        ],
      );
      await tester.pumpWidget(
        app(
          SingleChildScrollView(
            child: MarkdownNotesPanel(
              state: state,
              projects: projects,
              onOpen: (_, {required editing}) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final filter = find.byKey(const ValueKey('notes.project-filter'));
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(find.text('Недоступный проект (${project.id})'), findsNothing);
      expect(find.textContaining('Недоступный проект'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      projects.readGate!.complete();
      projects.readGate = null;
      await tester.pumpAndSettle();
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(find.text(project.name), findsOneWidget);
      expect(find.textContaining('deleted'), findsOneWidget);
      await tester.tap(find.text(project.name));
      await tester.pumpAndSettle();
      expect(find.text('Linked'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
      final reads = projects.reads;
      projects.data[0] = project.copyWith(name: 'Новое название');
      projects.changes.add(projects.data.toList());
      await tester.pumpAndSettle();
      expect(find.text('Новое название'), findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(360, 900));
      await tester.pumpAndSettle();
      expect(find.text('Новое название'), findsOneWidget);
      expect(projects.reads, lessThanOrEqualTo(reads + 1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      expect(projects.changes.hasListener, isFalse);
      await projects.changes.close();
    },
  );

  for (final width in [360.0, 1100.0]) {
    testWidgets(
      'project notes inherit global fade and keep the header fixed at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final project = Project.create(name: 'Pulse');
        final projects = _Projects([project]);
        List<VaultNote> notes(int count) => List.generate(
          count,
          (i) => VaultNote(
            absolutePath: '/Notes/Note $i.md',
            relativePath: 'Note $i.md',
            title: 'Note $i',
            modifiedAt: DateTime(2026, 12, 9).subtract(Duration(minutes: i)),
            content: '---\nprojects: [${project.id}]\n---\nBody',
          ),
        );
        final files = _Files(notes(20));
        final model = ResourcesViewModel(notes: _Notes(), vault: files);
        addTearDown(() {
          model.dispose();
          unawaited(files.data.close());
        });
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            scrollBehavior: const AppScrollBehavior(showScrollbar: false),
            theme: ThemeData.dark().copyWith(
              cardTheme: const CardThemeData(
                color: Color(0xFFFF0000),
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(),
              ),
            ),
            locale: const Locale('ru'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: boundary,
                  child: SizedBox(
                    width: 420,
                    height: 600,
                    child: ProjectDetailsPanel(
                      tree: ProjectTree([project], []),
                      projectId: project.id,
                      onClose: () {},
                      onEdit: (_) {},
                      onOpenTask: (_) {},
                      onTaskStatus: (_, _) async {},
                      notesBuilder: (_, id) => ProjectNotesPanel(
                        viewModel: model,
                        projects: projects,
                        projectId: id,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.3')));
        await tester.pumpAndSettle();
        final list = find.byKey(ValueKey('project.notes.${project.id}'));
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        );
        final listTop =
            (tester.getTopLeft(list).dy -
                    tester.getTopLeft(find.byKey(boundary)).dy)
                .round();
        final listHeight = tester.getSize(list).height.floor();
        Future<({List<int> header, List<int> top, List<int> bottom})>
        pixels() async => (await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          int red(int y) => data[(y * image.width + 14) * 4];
          final result = (
            header: data.take(image.width * listTop * 4).toList(),
            top: List.generate(8, (i) => red(listTop + i + 1)),
            bottom: List.generate(8, (i) => red(listTop + listHeight - i - 2)),
          );
          image.dispose();
          return result;
        }))!;
        final initial = await pixels();
        expect(initial.bottom.every((red) => red < 120), isTrue);
        scroll.position.jumpTo(100);
        await tester.pumpAndSettle();
        final middle = await pixels();
        expect(middle.header, initial.header);
        expect(middle.top.every((red) => red < 120), isTrue);
        final gesture = await tester.startGesture(tester.getCenter(list));
        scroll.position.jumpTo(0);
        await tester.pumpAndSettle();
        await gesture.moveBy(const Offset(0, 140));
        await tester.pump(const Duration(milliseconds: 100));
        expect((await pixels()).header, initial.header);
        await gesture.up();
        await tester.pumpAndSettle();
        files.data.add(
          files._state = VaultState(vaultPath: '/Notes', notes: notes(1)),
        );
        await tester.pumpAndSettle();
        expect(scroll.position.maxScrollExtent, 0);
        expect(find.text('Note 0'), findsOneWidget);
        final card = find.ancestor(
          of: find.text('Note 0'),
          matching: find.byType(Card),
        );
        final cardBefore = tester.getRect(card);
        final shortPull = await tester.startGesture(tester.getCenter(list));
        await shortPull.moveBy(const Offset(0, 140));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.getRect(card).height, greaterThan(cardBefore.height));
        expect((await pixels()).header, initial.header);
        await shortPull.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(card).height, closeTo(cardBefore.height, .01));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Preview inherits Material stretch and keeps its header fixed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        locale: const Locale('ru'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: MarkdownNoteEditor(
            title: 'Preview',
            path: '/Notes/Preview.md',
            startEditing: false,
            initialContent: List.generate(
              10,
              (i) => 'Paragraph $i',
            ).join('\n\n'),
            onSave: (_, _) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    final preview = find.byWidgetPredicate((widget) => widget is Markdown);
    final state = tester.state<ScrollableState>(
      find.descendant(of: preview, matching: find.byType(Scrollable)).first,
    );
    final position = state.position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(position.maxScrollExtent, lessThan(position.viewportDimension));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final first = find.text('Paragraph 9', findRichText: true);
    final before = tester.getRect(first);
    final toggle = find.byKey(const ValueKey('note-properties-toggle'));
    final toggleBefore = tester.getRect(toggle);
    final gesture = await tester.startGesture(tester.getCenter(preview));
    await gesture.moveBy(const Offset(0, -24));
    await gesture.moveBy(const Offset(0, -136));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(first).height, greaterThan(before.height));
    expect(tester.getRect(toggle), toggleBefore);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(first), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [360.0, 1100.0]) {
    testWidgets(
      'tag autocomplete uses the library catalog and preserves typed tags at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        VaultNote note(String path, String content) => VaultNote(
          absolutePath: '/Notes/$path',
          relativePath: path,
          title: path,
          modifiedAt: DateTime(2026),
          content: content,
        );
        final current = note(
          'Current.md',
          '---\nrating: 4.5\ntags: [existing]\n---\nBody',
        );
        final files = _Files([
          current,
          note(
            'Folder/Previous.md',
            '---\ntags: [Pulse, existing, planning, заметки]\n---\nOther',
          ),
        ]);
        final model = ResourcesViewModel(notes: _Notes(), vault: files);
        addTearDown(() {
          model.dispose();
          unawaited(files.data.close());
        });
        await tester.pumpWidget(
          app(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => openFileNoteEditor(
                  context,
                  model,
                  current.title,
                  current.absolutePath,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final add = find.byKey(const ValueKey('note-tag-add'));
        final input = find.byKey(const ValueKey('note-tag-input'));
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(input, 'new, #pu');
        await tester.pumpAndSettle();
        final suggestion = find.byKey(
          const ValueKey('note-tag-suggestion-Pulse'),
        );
        expect(suggestion, findsOneWidget);
        expect(
          find.byKey(const ValueKey('note-tag-suggestion-existing')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('note-tag-suggestion-planning')),
          findsNothing,
        );
        expect(
          tester.getTopLeft(suggestion).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(input).dy),
        );
        await tester.tap(suggestion);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('note-tag-new')), findsOneWidget);
        expect(find.byKey(const ValueKey('note-tag-Pulse')), findsOneWidget);
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(input, 'зам');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('note-tag-заметки')), findsOneWidget);
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(input, 'brand-new');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('note-tag-suggestions')),
          findsNothing,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        final saved = NoteProperties.parse(files.state.notes.first.content);
        expect(saved.tags, [
          'existing',
          'new',
          'Pulse',
          'заметки',
          'brand-new',
        ]);
        expect(saved.source, contains('rating: 4.5'));
        expect(saved.body, 'Body');
        expect(model.noteTags, containsAll(['new', 'brand-new', 'planning']));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final width in [360.0, 1100.0]) {
    testWidgets(
      'project autocomplete selects existing projects inline at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final linked = Project.create(name: 'Pulse linked');
        final first = Project.create(name: 'Pulse design');
        final second = Project.create(name: 'Проект второй');
        final projects = _Projects([linked, first, second]);
        final content =
            '---\nrating: 4.5 # keep\ntags: [design]\n'
            'projects: [${linked.id}]\n---\nBody';
        await tester.pumpWidget(
          app(
            MarkdownNoteEditor(
              embedded: true,
              title: 'Note',
              path: '/Notes/Note.md',
              initialContent: content,
              startEditing: true,
              projects: projects,
              onSave: (_, _) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final add = find.byKey(const ValueKey('note-project-add'));
        final input = find.byKey(const ValueKey('note-project-input'));
        final body = find.byKey(const ValueKey('resource-note-body'));
        final controller = tester.widget<TextField>(body).controller!;
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(input, findsOneWidget);
        await tester.enterText(input, 'PULSE');
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('note-project-suggestion-${linked.id}')),
          findsNothing,
        );
        expect(
          find.byKey(ValueKey('note-project-suggestion-${second.id}')),
          findsNothing,
        );
        final suggestion = find.byKey(
          ValueKey('note-project-suggestion-${first.id}'),
        );
        expect(
          tester.getRect(suggestion).top,
          greaterThanOrEqualTo(tester.getRect(input).bottom),
        );
        await tester.tap(suggestion);
        await tester.pumpAndSettle();
        expect(input, findsNothing);
        expect(NoteProperties.parse(controller.text).projects, [
          linked.id,
          first.id,
        ]);

        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(input, 'про');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(NoteProperties.parse(controller.text).projects, [
          linked.id,
          first.id,
          second.id,
        ]);
        expect(input, findsNothing);

        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.enterText(input, 'Unknown project');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('note-project-suggestions')),
          findsNothing,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(input, findsOneWidget);
        expect(NoteProperties.parse(controller.text).projects, [
          linked.id,
          first.id,
          second.id,
        ]);
        expect(controller.text, contains('rating: 4.5 # keep'));
        expect(NoteProperties.parse(controller.text).tags, ['design']);
        expect(NoteProperties.parse(controller.text).body, 'Body');
        await tester.enterText(input, '');
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(input, findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final (width, scale) in [(360.0, 1.0), (1100.0, 1.0), (360.0, 1.7)]) {
    testWidgets(
      'compact metadata resolves names, dates and removal at $width / $scale',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final project = Project.create(
          name: 'Развитие Pulse и синхронизация заметок между устройствами',
        );
        final projects = _Projects([project]);
        final content = ValueNotifier(
          '---\ncreated: 2026-12-08T21:16:00\ntags: [Pulse]\nprojects: [${project.id}]\n---\nBody',
        );
        addTearDown(content.dispose);
        await tester.pumpWidget(
          app(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ValueListenableBuilder<String>(
                    valueListenable: content,
                    builder: (_, text, _) => NotePropertiesPanel(
                      content: text,
                      projects: projects,
                      modifiedAt: DateTime(2026, 12, 8, 21, 20),
                      onChanged: (text) => content.value = text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(project.name), findsOneWidget);
        expect(find.text(project.id), findsNothing);
        expect(find.text('Pulse'), findsOneWidget);
        expect(find.text('Создано'), findsOneWidget);
        expect(find.textContaining('21:16'), findsOneWidget);
        expect(find.textContaining('21:20'), findsOneWidget);
        expect(find.byKey(const ValueKey('note-tag-input')), findsNothing);
        final remove = find.descendant(
          of: find.byKey(ValueKey('note-project-${project.id}')),
          matching: find.byIcon(Icons.close),
        );
        await tester.tap(remove);
        await tester.pumpAndSettle();
        expect(NoteProperties.parse(content.value).projects, isEmpty);
        expect(NoteProperties.parse(content.value).tags, ['Pulse']);
        expect(
          NoteProperties.parse(content.value).createdAt,
          DateTime(2026, 12, 8, 21, 16),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final width in [360.0, 1100.0]) {
    testWidgets('properties stay available in Edit and Preview at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const source = '---\ntags: [Pulse]\n---\n# Body';
      await tester.pumpWidget(
        app(
          MarkdownNoteEditor(
            title: 'Preview',
            path: '/Notes/Preview.md',
            initialContent: source,
            startEditing: true,
            onSave: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsOneWidget);
      expect(
        find.byKey(const ValueKey('note-properties-toggle')),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      final pane = find.byKey(const ValueKey('note-preview-pane'));
      final toggle = find.byKey(const ValueKey('note-properties-toggle'));
      expect(
        find.descendant(of: pane, matching: find.byType(NotePropertiesPanel)),
        findsOneWidget,
      );
      final paneRect = tester.getRect(pane);
      final toggleRect = tester.getRect(toggle);
      expect(paneRect.right - toggleRect.right, inInclusiveRange(0, 10));
      expect(toggleRect.top - paneRect.top, inInclusiveRange(0, 10));
      if (width > 1000) {
        expect(
          tester.getSize(find.byKey(const ValueKey('note-properties'))).height,
          lessThanOrEqualTo(100),
        );
      }
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsNothing);
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редактирование'));
      await tester.pumpAndSettle();
      expect(toggle, findsOneWidget);
      expect(find.byType(NotePropertiesPanel), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('resource-note-body')))
            .controller!
            .text,
        source,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      expect(find.byType(NotePropertiesPanel), findsNothing);
      expect(toggle, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets(
      'tag and project edits persist YAML and appear in the project notes tab at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final project = Project.create(name: 'Pulse');
        final projects = _Projects([project]);
        final note = VaultNote(
          absolutePath: '/Notes/Linked.md',
          relativePath: 'Linked.md',
          title: 'Linked',
          modifiedAt: DateTime(2026),
          content: '---\nrating: 4.5 # keep\n---\n# Body',
        );
        final files = _Files([note]);
        addTearDown(() {
          unawaited(files.data.close());
        });
        final model = ResourcesViewModel(notes: _Notes(), vault: files);
        addTearDown(() {
          model.dispose();
        });
        await tester.pumpWidget(
          app(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => MarkdownNoteEditor(
                    title: note.title,
                    path: note.absolutePath,
                    initialContent: note.content,
                    startEditing: true,
                    projects: projects,
                    onSave: model.updateNoteContent,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('note-tag-add')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('note-tag-input')),
          'obsidian, заметки',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('obsidian'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('note-project-add')),
        );
        await tester.tap(find.byKey(const ValueKey('note-project-add')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('note-project-input')),
          'pu',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('note-project-suggestion-${project.id}')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pulse'), findsOneWidget);
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        final saved = NoteProperties.parse(files.state.notes.single.content);
        expect(saved.tags, ['obsidian', 'заметки']);
        expect(saved.projects, [project.id]);
        expect(saved.source, contains('rating: 4.5 # keep'));
        expect(saved.body, '# Body');
        // A standalone dialog closes on save.
        expect(find.byType(MarkdownNoteEditor), findsNothing);
        await tester.pumpWidget(
          app(
            ProjectDetailsPanel(
              tree: ProjectTree([project], []),
              projectId: project.id,
              onClose: () {},
              onEdit: (_) {},
              onOpenTask: (_) {},
              onTaskStatus: (_, _) async {},
              notesBuilder: (_, id) => ProjectNotesPanel(
                viewModel: model,
                projects: projects,
                projectId: id,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('projects.details.tab.3')));
        await tester.pumpAndSettle();
        expect(find.text('Linked'), findsOneWidget);
        await tester.tap(find.text('Linked'));
        await tester.pumpAndSettle();
        expect(find.byType(MarkdownNoteEditor), findsOneWidget);
        // Changing only the raw YAML updates the reverse project index on save.
        await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('resource-note-body')),
          saved.withProjects([]),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(model.notesForProject(project.id), isEmpty);
        expect(find.byType(MarkdownNoteEditor), findsNothing);
        expect(find.text('Linked'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        model.dispose();
        await tester.pump();
        expect(files.data.hasListener, isFalse);
      },
    );
  }

  for (final (width, scale) in [(360.0, 1.0), (1100.0, 1.0), (360.0, 1.7)]) {
    testWidgets('note filters combine and reset at $width / $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = Project.create(
        name: 'Развитие Pulse и синхронизация заметок между устройствами',
      );
      final note = VaultNote(
        absolutePath: '/Notes/Folder/Tagged.md',
        relativePath: 'Folder/Tagged.md',
        title: 'Tagged',
        modifiedAt: DateTime(2026),
        content: '---\ntags: [obsidian]\nprojects: [${project.id}]\n---\nBody',
      );
      final other = VaultNote(
        absolutePath: '/Notes/Folder/Other.md',
        relativePath: 'Folder/Other.md',
        title: 'Other',
        modifiedAt: DateTime(2026),
        content: '---\ntags: [obsidian]\n---\nBody',
      );
      await tester.pumpWidget(
        app(
          MediaQuery(
            data: MediaQueryData(
              size: Size(width, 1200),
              textScaler: TextScaler.linear(scale),
            ),
            child: SingleChildScrollView(
              child: MarkdownNotesPanel(
                state: VaultState(vaultPath: '/Notes', notes: [note, other]),
                projects: _Projects([project]),
                onOpen: (_, {required editing}) async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tagged'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('notes.tag-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('#obsidian').last);
      await tester.pumpAndSettle();
      expect(find.text('Tagged'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('notes.project-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(project.name).last);
      await tester.pumpAndSettle();
      expect(find.text('Tagged'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('notes.project-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Все проекты').last);
      await tester.pumpAndSettle();
      expect(find.text('Tagged'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('notes.filters-reset')));
      await tester.pumpAndSettle();
      expect(find.text('Tagged'), findsNothing);
      expect(find.text('Other'), findsNothing);
      expect(find.text('Folder'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('invalid properties keep raw text editable', (tester) async {
    const invalid = '---\ntags: [bad\n---\n# Keep me';
    await tester.pumpWidget(
      app(
        MarkdownNoteEditor(
          title: 'Invalid',
          path: '/Notes/Invalid.md',
          initialContent: invalid,
          startEditing: true,
          onSave: (_, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('resource-note-body')))
          .controller!
          .text,
      invalid,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ошибка в свойствах YAML'), findsOneWidget);
    expect(find.byKey(const ValueKey('note-tag-input')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
