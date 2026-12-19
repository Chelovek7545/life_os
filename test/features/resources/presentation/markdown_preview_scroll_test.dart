import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/ui/scroll/app_scroll_behavior.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/l10n/app_localizations.dart';

Widget editor({bool split = false, String? content}) => MaterialApp(
  theme: ThemeData.dark(),
  scrollBehavior: const AppScrollBehavior(showScrollbar: false),
  locale: const Locale('ru'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: MarkdownNoteEditor(
      title: 'Preview',
      path: '/Notes/Preview.md',
      startEditing: split,
      onSave: (_, _) async {},
      initialContent:
          content ??
          '---\ntags: [Pulse]\n---\n${List.generate(120, (i) => 'Paragraph $i — content of a long note.').join('\n\n')}',
    ),
  ),
);

Finder get preview => find.byWidgetPredicate((widget) => widget is Markdown);
ScrollableState previewScroll(WidgetTester tester) =>
    tester.state<ScrollableState>(
      find.descendant(of: preview, matching: find.byType(Scrollable)).first,
    );

void main() {
  testWidgets(
    'a read-only dialog note expands and returns without closing its route',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const MarkdownNoteEditor(
                    title: 'Read only',
                    path: '/Notes/Read only.md',
                    initialContent: '# Read-only content',
                    startEditing: false,
                  ),
                ),
                child: const Text('Open note'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open note'));
      await tester.pumpAndSettle();
      final maximize = find.byKey(const ValueKey('resource-note-fullscreen'));
      final window = find.byKey(
        const ValueKey('resource-note-fullscreen-window'),
      );
      await tester.tap(maximize);
      await tester.pumpAndSettle();
      expect(window, findsOneWidget);
      expect(
        find.text('Read-only content', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Сохранить'), findsNothing);
      expect(find.text('Редактирование'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(window, findsNothing);
      expect(find.byType(MarkdownNoteEditor), findsOneWidget);
      await tester.tap(maximize);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(window, findsNothing);
      expect(find.byType(MarkdownNoteEditor), findsNothing);
      expect(find.text('Open note'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final split in [false, true]) {
    testWidgets(
      'properties stay fixed while wheel scrolls ${split ? 'Split' : 'Preview'}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(editor(split: split));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(
            TextButton,
            split ? 'Две панели' : 'Предпросмотр',
          ),
        );
        await tester.pumpAndSettle();
        final scroll = previewScroll(tester);
        final properties = find.byKey(const ValueKey('note-properties'));
        final propertiesBefore = tester.getRect(properties);
        final toggle = find.byKey(const ValueKey('note-properties-toggle'));
        final toggleBefore = tester.getRect(toggle);
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: tester.getBottomRight(properties) - const Offset(16, 16),
            scrollDelta: const Offset(0, 120),
          ),
        );
        await tester.pump();
        expect(scroll.position.pixels, greaterThan(0));
        expect(tester.getRect(properties), propertiesBefore);
        expect(tester.getRect(toggle), toggleBefore);
        if (split) {
          final source = tester.widget<TextField>(
            find.byKey(const ValueKey('resource-note-body')),
          );
          expect(source.scrollController!.position.pixels, 0);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('preview scroll viewport starts at the top of its pane', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(editor());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    final pane = find.byKey(const ValueKey('note-preview-pane'));
    final properties = find.byKey(const ValueKey('note-properties'));
    final gradient = find.byKey(
      const ValueKey('note-preview-overlay-gradient'),
    );
    expect(tester.getTopLeft(gradient), tester.getTopLeft(pane));
    expect(
      tester.getBottomLeft(gradient).dy,
      greaterThan(tester.getBottomLeft(properties).dy),
    );
    final scroll = find
        .descendant(of: preview, matching: find.byType(Scrollable))
        .first;
    expect(
      tester.getTopLeft(scroll).dy,
      closeTo(tester.getTopLeft(pane).dy, 1),
    );
    expect(
      tester.getSize(scroll).height,
      closeTo(tester.getSize(pane).height, 1),
    );
    final propertiesBefore = tester.getRect(properties);
    previewScroll(tester).position.jumpTo(120);
    await tester.pumpAndSettle();
    final first = find.text(
      'Paragraph 0 — content of a long note.',
      findRichText: true,
    );
    expect(tester.getTopLeft(first).dy, lessThan(propertiesBefore.bottom));
    expect(tester.getRect(properties), propertiesBefore);
  });

  testWidgets('text scrolls under stationary properties and header', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(editor());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    final state = previewScroll(tester);
    final properties = find.byKey(const ValueKey('note-properties'));
    final propertiesBefore = tester.getRect(properties);
    await tester.dragFrom(
      tester.getBottomLeft(properties) + const Offset(20, 60),
      const Offset(0, -70),
    );
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(0));
    expect(tester.getRect(properties), propertiesBefore);
    final before = state.position.pixels;
    final pane = find.byKey(const ValueKey('note-preview-pane'));
    await tester.dragFrom(
      tester.getTopLeft(pane) + const Offset(20, 20),
      const Offset(0, -70),
    );
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'short Preview restores after overscroll and expanding properties',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(editor(content: 'Short note'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      final position = previewScroll(tester).position;
      expect(position.maxScrollExtent, 0);
      final text = find.text('Short note', findRichText: true);
      final initial = tester.getRect(text);
      await tester.drag(preview, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getRect(text), initial);
      expect(position.pixels, 0);

      final toggle = find.byKey(const ValueKey('note-properties-toggle'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(text).dy, lessThan(initial.top));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getRect(text), initial);
      expect(position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('long list keeps scrolling when properties are collapsed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      editor(content: List.generate(120, (i) => '- Task $i').join('\n')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    final style = tester.widget<Markdown>(preview).styleSheet;
    final toggle = find.byKey(const ValueKey('note-properties-toggle'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Markdown>(preview).styleSheet, same(style));
    final position = previewScroll(tester).position;
    final pane = find.byKey(const ValueKey('note-preview-pane'));
    final start = tester.getTopLeft(pane) + const Offset(80, 90);
    await tester.dragFrom(start, const Offset(0, -70));
    await tester.pumpAndSettle();
    final before = position.pixels;
    expect(before, greaterThan(0));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: start, scrollDelta: const Offset(0, 120)),
    );
    await tester.pump();
    expect(position.pixels, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview text remains selectable and copyable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    await tester.pumpWidget(
      editor(content: '# First\n\nSecond **paragraph**.'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    final selection = tester.state<SelectableRegionState>(
      find.descendant(of: preview, matching: find.byType(SelectableRegion)),
    );
    selection.selectAll(SelectionChangedCause.keyboard);
    await tester.pump();
    selection.contextMenuButtonItems
        .firstWhere((item) => item.type == ContextMenuButtonType.copy)
        .onPressed!();
    await tester.pump();
    expect(copied, contains('First'));
    expect(copied, contains('Second paragraph.'));
    expect(copied, isNot(contains('Создано')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('resizing to a low window preserves the preview position', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(editor());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
    await tester.pumpAndSettle();
    previewScroll(tester).position.jumpTo(300);
    await tester.pumpAndSettle();
    for (final height in [420.0, 700.0]) {
      await tester.binding.setSurfaceSize(Size(600, height));
      await tester.pumpAndSettle();
      expect(previewScroll(tester).position.pixels, 300);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'consecutive wheel and trackpad gestures keep advancing the preview',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(editor());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Предпросмотр'));
      await tester.pumpAndSettle();
      final state = previewScroll(tester);
      final center = tester.getCenter(preview);
      for (var i = 0; i < 5; i++) {
        final before = state.position.pixels;
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: center,
            scrollDelta: const Offset(0, 90),
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(state.position.pixels, greaterThan(before));
      }
      final before = state.position.pixels;
      final pointer = TestPointer(3, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pointer.panZoomStart(center));
      await tester.sendEventToBinding(
        pointer.panZoomUpdate(center, pan: const Offset(0, -160)),
      );
      await tester.sendEventToBinding(pointer.panZoomEnd());
      await tester.pump(const Duration(milliseconds: 16));
      expect(state.position.pixels, greaterThan(before));
      expect(tester.takeException(), isNull);
    },
  );
}
