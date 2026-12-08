import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_formatting.dart';
import 'package:life_os/features/resources/presentation/widgets/markdown_source_field.dart';
import 'package:markdown/markdown.dart' as md;

TextEditingValue selected(String text, int start, int end) => TextEditingValue(
  text: text,
  selection: TextSelection(baseOffset: start, extentOffset: end),
);

void main() {
  test(
    'inline formatting toggles markers and keeps the selected Unicode text',
    () {
      final value = selected('Заметка 📝 Pulse', 11, 16);
      final bold = wrapMarkdown(value, '**', '**');
      expect(bold.text, 'Заметка 📝 **Pulse**');
      expect(bold.selection.textInside(bold.text), 'Pulse');
      expect(wrapMarkdown(bold, '**', '**').text, value.text);
      final nested = wrapMarkdown(bold, '*', '*');
      expect(nested.text, 'Заметка 📝 ***Pulse***');
      expect(wrapMarkdown(nested, '*', '*').text, bold.text);
      final underline = wrapMarkdown(value, '<u>', '</u>');
      expect(wrapMarkdown(underline, '<u>', '</u>').text, value.text);
      expect(
        wrapMarkdown(selected('**Pulse**', 0, 9), '**', '**').text,
        'Pulse',
      );
    },
  );

  test(
    'list conversions preserve indentation and exclude the next unselected line',
    () {
      final text = '  Alpha\n  Beta\nOther';
      final value = selected(text, 2, 15);
      final numbered = prefixMarkdownLines(value, MarkdownFormat.numberedList);
      expect(numbered.text, '  1. Alpha\n  2. Beta\nOther');
      final tasks = prefixMarkdownLines(numbered, MarkdownFormat.taskList);
      expect(tasks.text, '  - [ ] Alpha\n  - [ ] Beta\nOther');
      expect(prefixMarkdownLines(tasks, MarkdownFormat.taskList).text, text);
    },
  );

  test(
    'paragraph headings and empty first lines keep the caret in the edited line',
    () {
      final heading = prefixMarkdownLines(
        selected('Title', 5, 5),
        null,
        heading: 2,
      );
      expect(heading.text, '## Title');
      expect(heading.selection.extentOffset, 8);
      expect(prefixMarkdownLines(heading, null, heading: 0).text, 'Title');
      final empty = prefixMarkdownLines(
        selected('\nNext', 0, 0),
        MarkdownFormat.bulletList,
      );
      expect(empty.text, '- \nNext');
      expect(empty.selection.extentOffset, 2);
      expect(
        prefixMarkdownLines(selected('', 0, 0), MarkdownFormat.quote).text,
        '> ',
      );
    },
  );

  test('CRLF and block insertion keep surrounding Markdown intact', () {
    final list = prefixMarkdownLines(
      selected('Alpha\r\nBeta\r\nNext', 0, 13),
      MarkdownFormat.bulletList,
    );
    expect(list.text, '- Alpha\r\n- Beta\r\nNext');
    final table = insertMarkdownBlock(
      selected('Before After', 7, 7),
      '| A | B |\n| --- | --- |',
      caret: 2,
      selectionLength: 1,
    );
    expect(table.text, 'Before \n\n| A | B |\n| --- | --- |\n\nAfter');
    expect(table.selection.textInside(table.text), 'A');
  });

  test('underline parses with nested formatting', () {
    final nodes = md.Document(
      inlineSyntaxes: [MarkdownUnderlineSyntax()],
    ).parseInline('<u>**Pulse**</u>');
    final underline = nodes.single as md.Element;
    expect(underline.tag, 'u');
    expect((underline.children!.single as md.Element).tag, 'strong');
    expect(underline.textContent, 'Pulse');
  });

  test(
    'undo and redo cover typing, formatting, metadata and branching edits',
    () {
      final controller = MarkdownSourceController(text: 'Original');
      addTearDown(controller.dispose);
      controller.selection = const TextSelection.collapsed(offset: 8);
      expect(controller.canUndo, isFalse);
      controller.value = selected('First edit', 0, 5);
      controller.value = wrapMarkdown(controller.value, '**', '**');
      controller.undo();
      expect(controller.text, 'First edit');
      expect(
        controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 5),
      );
      controller.undo();
      expect(controller.text, 'Original');
      controller.redo();
      expect(controller.text, 'First edit');
      controller.text = '---\ntags: [Pulse]\n---\nFirst edit';
      expect(controller.canRedo, isFalse);
      controller.undo();
      expect(controller.text, 'First edit');
      controller.redo();
      expect(controller.text, contains('tags: [Pulse]'));
    },
  );
}
