import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_live_document.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_note_editor.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';
import 'package:life_os/l10n/app_localizations.dart';

void main() {
  for (final live in [false, true]) {
    testWidgets('last word selection hugs the text, live $live', (
      tester,
    ) async {
      const text =
          '- Последнее слово\n- Следующая строка заметно длиннее первой';
      final controller = MarkdownSourceController(text: text);
      final focus = FocusNode();
      final scroll = ScrollController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarkdownSourceField(
              controller: controller,
              scrollController: scroll,
              focus: focus,
              enabled: true,
              onChanged: (_) {},
              livePreview: live,
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final start = text.indexOf('слово');
      final position = render.localToGlobal(
        render.getLocalRectForCaret(TextPosition(offset: start + 2)).center,
      );
      await tester.tapAt(position, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(position, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(controller.selection.textInside(text), 'слово');
      final end = render.getLocalRectForCaret(TextPosition(offset: start + 5));
      final boxes = render.getBoxesForSelection(controller.selection);
      expect(boxes, isNotEmpty);
      for (final box in boxes) {
        expect(box.right, lessThanOrEqualTo(end.left + 1));
      }
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      focus.dispose();
      scroll.dispose();
    });
  }

  for (final platform in [TargetPlatform.windows, TargetPlatform.android]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('caret aligns with live text on $platform at $scale', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final controller = MarkdownSourceController(
          text: '---\ntags: [dev]\n---\nPlain text\n**Bold** text\n# Heading',
        );
        final focus = FocusNode();
        final scroll = ScrollController();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: MarkdownSourceField(
                  controller: controller,
                  scrollController: scroll,
                  focus: focus,
                  enabled: true,
                  onChanged: (_) {},
                  livePreview: true,
                ),
              ),
            ),
          ),
        );
        focus.requestFocus();
        await tester.pumpAndSettle();
        for (final word in ['Plain', 'Bold']) {
          final offset = controller.text.indexOf(word) + 1;
          controller.selection = TextSelection.collapsed(offset: offset);
          await tester.pump();
          final render = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          final caret = render.getLocalRectForCaret(
            TextPosition(offset: offset),
          );
          render.selectionHeightStyle = ui.BoxHeightStyle.tight;
          final glyph = render
              .getBoxesForSelection(
                TextSelection(baseOffset: offset, extentOffset: offset + 1),
              )
              .single
              .toRect();
          expect(caret.center.dy, closeTo(glyph.center.dy, 2), reason: word);
        }
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        focus.dispose();
        scroll.dispose();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
  testWidgets('empty body after YAML has a visible caret and accepts typing', (
    tester,
  ) async {
    final controller = MarkdownSourceController(
      text: '---\ntags: [dev]\n---\n',
    );
    final focus = FocusNode();
    final scroll = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownSourceField(
            controller: controller,
            focus: focus,
            scrollController: scroll,
            enabled: true,
            onChanged: (_) {},
            livePreview: true,
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).cursorHeight,
      isNull,
    );
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '${controller.text}Hello',
        selection: TextSelection.collapsed(offset: controller.text.length + 5),
      ),
    );
    await tester.pump();
    expect(controller.text, '---\ntags: [dev]\n---\nHello');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    focus.dispose();
    scroll.dispose();
  });
  testWidgets('checkbox tap edits source; IME and YAML selection remain safe', (
    tester,
  ) async {
    final controller = MarkdownSourceController(
      text: '---\ntags: [dev]\n---\n- [ ] Task\n**Text**',
    );
    final focus = FocusNode();
    final scroll = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownSourceField(
            controller: controller,
            focus: focus,
            scrollController: scroll,
            enabled: true,
            onChanged: (_) {},
            livePreview: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final box = controller.text.indexOf('[ ]');
    expect(
      editable.getLocalRectForCaret(TextPosition(offset: box)).top,
      lessThan(50),
      reason: 'Hidden YAML must not leave blank source lines',
    );
    final point =
        editable.localToGlobal(
          editable.getLocalRectForCaret(TextPosition(offset: box)).topLeft,
        ) +
        const Offset(2, 8);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(controller.text, contains('- [x] Task'));
    controller.undo();
    await tester.pump();
    expect(controller.text, contains('- [ ] Task'));
    controller.selection = const TextSelection.collapsed(offset: 0);
    expect(controller.selection.start, markdownBodyStart(controller.text));
    final start = controller.text.indexOf('Text');
    controller.value = controller.value.copyWith(
      composing: TextRange(start: start, end: start + 4),
      selection: TextSelection.collapsed(offset: start + 4),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    focus.dispose();
    scroll.dispose();
  });
  test('live spans keep all source offsets and reveal only selected lines', () {
    final document = MarkdownLiveDocument();
    const text = '# Title\n**bold** and `code`\n[Link](https://example.com)';
    final span = document.build(
      text,
      const TextSelection.collapsed(offset: 10),
      const TextStyle(fontSize: 16),
      focused: true,
    );
    expect(span.toPlainText(), text);
    final lines = span.children!.cast<TextSpan>().toList();
    expect(lines[0].children!.cast<TextSpan>().first.style!.fontSize, .001);
    final bold = lines[1].children![1] as TextSpan;
    expect((bold.children![0] as TextSpan).style!.fontSize, isNull);
    expect((bold.children![1] as TextSpan).style!.fontWeight, FontWeight.w700);
    final inactive = document.build(
      text,
      const TextSelection.collapsed(offset: 0),
      const TextStyle(fontSize: 16),
      focused: false,
    );
    expect(inactive.toPlainText(), text);
    expect(inactive.children![2], same(lines[2]));
  });

  test(
    'front matter is hidden only when closed; fences keep literal syntax',
    () {
      for (final newline in ['\n', '\r\n']) {
        final text = ['---', 'tags: [dev]', '...', '# Title'].join(newline);
        final document = MarkdownLiveDocument();
        expect(markdownBodyStart(text), text.indexOf('# Title'));
        final span = document.build(
          text,
          const TextSelection.collapsed(offset: 0),
          null,
          focused: false,
        );
        expect(span.toPlainText().length, text.length);
        expect(
          span.toPlainText().substring(markdownBodyStart(text)),
          '# Title',
        );
      }
      expect(markdownBodyStart('---\ntags: [dev]\nUnclosed'), 0);
      final span = MarkdownLiveDocument().build(
        '```\n**literal**\n```',
        const TextSelection.collapsed(offset: 0),
        null,
        focused: false,
      );
      expect(
        (span.children![1] as TextSpan).children!.first.toPlainText(),
        '**literal**',
      );
    },
  );

  test('list continuation, exit, paste, code and metadata protection', () {
    const formatter = MarkdownListInputFormatter();
    TextEditingValue enter(String source) => formatter.formatEditUpdate(
      TextEditingValue(
        text: source,
        selection: TextSelection.collapsed(offset: source.length),
      ),
      TextEditingValue(
        text: '$source\n',
        selection: TextSelection.collapsed(offset: source.length + 1),
      ),
    );
    expect(enter('- Task').text, '- Task\n- ');
    expect(enter('  - [x] Done').text, '  - [x] Done\n  - [ ] ');
    expect(enter('9. Task').text, '9. Task\n10. ');
    expect(enter('- ').text, '');
    expect(enter('```\n- Literal').text, '```\n- Literal\n');
    const text = '---\ntags: [dev]\n---\nBody';
    final old = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.indexOf('Body')),
    );
    expect(
      formatter.formatEditUpdate(
        old,
        old.copyWith(text: text.replaceFirst('---\nBody', '---Body')),
      ),
      old,
    );
  });

  testWidgets(
    'live editing, undo, source mode and fixed properties share one document',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const yaml = '---\ntags: [dev]\n---\n';
      final text =
          '$yaml# Title\n${List.generate(80, (i) => '**Paragraph $i**').join('\n\n')}';
      String? saved;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ru'),
          home: Scaffold(
            body: MarkdownNoteEditor(
              title: 'Live',
              path: '/Notes/Live.md',
              initialContent: text,
              startEditing: true,
              onSave: (_, content) async {
                saved = content;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('note-live-pane')), findsOneWidget);
      expect(find.byKey(const ValueKey('note-preview-pane')), findsNothing);
      final fieldFinder = find.byKey(const ValueKey('resource-note-body'));
      final controller =
          tester.widget<TextField>(fieldFinder).controller!
              as MarkdownSourceController;
      expect(controller.livePreview, isTrue);
      final properties = find.byKey(const ValueKey('note-properties'));
      final rect = tester.getRect(properties);
      ScrollController liveScroll() => tester
          .widget<SingleChildScrollView>(
            find.byKey(const ValueKey('note-live-scroll')),
          )
          .controller!;
      final pane = find.byKey(const ValueKey('note-live-pane'));
      final viewport = find.byKey(const ValueKey('note-live-scroll'));
      expect(
        tester.getTopLeft(viewport).dy,
        closeTo(tester.getTopLeft(pane).dy, 1),
      );
      final render = tester
          .state<EditableTextState>(find.byType(EditableText).last)
          .renderEditable;
      double firstLineY() => render
          .localToGlobal(
            render
                .getLocalRectForCaret(TextPosition(offset: yaml.length + 2))
                .topLeft,
          )
          .dy;
      final firstBefore = firstLineY();
      expect(firstBefore - rect.bottom, lessThan(32));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: rect.center,
          scrollDelta: const Offset(0, 140),
        ),
      );
      await tester.pumpAndSettle();
      expect(liveScroll().offset, greaterThan(0));
      expect(tester.getRect(properties), rect);
      expect(firstLineY(), lessThan(rect.bottom));
      expect(firstBefore - firstLineY(), closeTo(liveScroll().offset, 1));
      final beforeDrag = liveScroll().offset;
      await tester.dragFrom(
        Offset(rect.left + 60, rect.bottom + 70),
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();
      expect(liveScroll().offset, greaterThan(beforeDrag));
      expect(tester.getRect(properties), rect);
      tester.widget<TextField>(fieldFinder).focusNode!.requestFocus();
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
      await tester.pumpAndSettle();
      final tail = render.localToGlobal(
        render
            .getLocalRectForCaret(TextPosition(offset: controller.text.length))
            .bottomLeft,
      );
      expect(tail.dy, lessThanOrEqualTo(tester.getBottomLeft(pane).dy));
      controller.selection = TextSelection(
        baseOffset: yaml.length + 2,
        extentOffset: yaml.length + 7,
      );
      final button = find.byKey(const ValueKey('note-format-bold'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.text, contains('# **Title**'));
      expect(controller.text.startsWith(yaml), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, text);
      // Use a position that fits both the dialog and fullscreen viewport.
      liveScroll().jumpTo(140);
      await tester.pumpAndSettle();
      final liveOffset = liveScroll().offset;
      final maximize = find.byKey(const ValueKey('resource-note-fullscreen'));
      await tester.tap(maximize);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(fieldFinder).controller,
        same(controller),
      );
      expect(liveScroll().offset, liveOffset);
      await tester.tap(maximize);
      await tester.pumpAndSettle();
      expect(liveScroll().offset, liveOffset);
      await tester.tap(find.widgetWithText(TextButton, 'Редактирование'));
      await tester.pumpAndSettle();
      expect(controller.livePreview, isFalse);
      expect(controller.text, text);
      await tester.tap(find.widgetWithText(TextButton, 'Live Preview'));
      await tester.pumpAndSettle();
      expect(controller.livePreview, isTrue);
      controller.text = '$text\nTail';
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(saved, '$text\nTail');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
