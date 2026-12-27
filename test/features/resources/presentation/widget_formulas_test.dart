import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/note_widget.dart';
import 'package:life_os/features/resources/presentation/widgets/note_widgets/widget_formulas.dart';

void main() {
  test('precedence, nested functions, booleans and forward references', () {
    final scope = WidgetFormulas(
      {'n': 7, 'ready': true},
      {
        'label': r"${complete ? 'Готово' : 'В процессе'}",
        'complete': 'ready && (n >= goal || left == 0)',
        'left': 'max(0, goal - n)',
        'goal': '2 + 3 * 2',
      },
    );
    expect(
      scope.interpolate(
        r'${label} · ${n}/${goal} · ${n / goal * 100}%',
        'value',
      ),
      'В процессе · 7/8 · 87.5%',
    );
    for (final entry in {
      '1 + 3 * (4 - 2) % 4': 3,
      '9 - 3 - 1': 5,
      '6 / 3 / 2': 1,
      'clamp(-n, 0, 20)': 0,
      'max(abs(-2), min(7, 4))': 4,
      'floor(3.9) + ceil(0.5) + round(-1.5)': 2,
      'n % 3 == 1 && !false || false': true,
      'true || false && false': true,
      '!(n < goal) != ready': true,
      'if(n == 7, n + 2, 0)': 9,
      'n < 5 ? 1 : n <= 7 ? 2 : 3': 2,
      "label == 'В процессе'": true,
    }.entries) {
      expect(scope.evaluate(entry.key, 'test'), entry.value, reason: entry.key);
    }
    expect(
      scope.interpolate(r'${0.1 + 0.2} · ${10.0} · ${1/3}', 'text'),
      '0.3 · 10 · 0.3333333333',
    );
  });

  test(
    'only selected branches perform arithmetic, skipped branches still validate names',
    () {
      final scope = WidgetFormulas({'n': 0}, {});
      expect(scope.evaluate('n != 0 && 100 / n > 1', 'test'), false);
      expect(scope.evaluate('n == 0 || 100 / n > 1', 'test'), true);
      expect(scope.evaluate('if(n == 0, 0, 100 / n)', 'test'), 0);
      expect(scope.evaluate('n != 0 ? 100 / n : 1', 'test'), 1);
      expect(
        () => scope.evaluate('true ? n : badName', 'test'),
        throwsFormatException,
      );
    },
  );

  test(
    'rejects cycles, shadowing, invalid grammar, calls and out-of-range values',
    () {
      for (final definitions in [
        {'n': '0'},
        {'a': 'a'},
        {'a': 'b + 2', 'b': 'c', 'c': 'a'},
        {'x': 'missing'},
      ]) {
        expect(
          () => WidgetFormulas({'n': 0}, definitions),
          throwsFormatException,
        );
      }
      final scope = WidgetFormulas({'n': 0}, {});
      for (final expr in [
        '1/0',
        '1%0',
        'true*3',
        '1&&true',
        '!1',
        '3 ? 1 : 0',
        'true ? 1',
        'n = 8',
        '(1+2',
        '3 5',
        '1 +',
        '',
        'min(1)',
        'clamp(0, 3, 1)',
        'run(n)',
        'n.toString()',
        'n[0]',
        '1;2',
        '1e100',
        '1000000000 * 1000000000',
        "${'!' * 35}true",
        '1' * 241,
      ]) {
        expect(
          () => scope.evaluate(expr, 'check'),
          throwsFormatException,
          reason: expr,
        );
      }
    },
  );

  test(
    'read-only computed values can feed progress and labels but cannot be mutated',
    () {
      NoteWidget parse(String child) => NoteWidget.parse('''
type: card
title: "Test \${twice}"
state: {n: 2, done: false}
computed: {twice: "n * 2", valid: "twice > 0"}
children:
  - $child
''');
      final progress = parse('{type: progress, bind: twice, target: "n * 5"}');
      expect(progress.title, 'Test 4');
      expect((progress.children.single as NoteProgress).value, 4);
      final button =
          parse(
                r'{type: button, label: "${twice}", action: {set: n, value: "${twice + 1}"}}',
              ).children.single
              as NoteButton;
      expect(button.label, '4');
      expect(button.edit?.after, '5');
      final toggle = parse(
        '{type: button, label: OK, action: {set: done, value: "!done"}}',
      );
      expect((toggle.children.single as NoteButton).edit?.after, 'true');
      for (final child in [
        '{type: button, label: OK, action: {increment: twice, by: 1}}',
        '{type: checkbox, label: OK, bind: valid}',
        '{type: text, visibleWhen: "n", value: Hi}',
        '{type: text, enabledWhen: true, value: Hi}',
        '{type: progress, bind: valid, target: 10}',
        '{type: progress, bind: twice, value: 1, target: 10}',
        '{type: button, label: OK, action: {set: n, value: "n / 3"}}',
        '{type: button, label: OK, action: {set: done, value: "n"}}',
      ]) {
        expect(() => parse(child), throwsFormatException, reason: child);
      }
    },
  );

  test('hidden rows and disabled buttons skip unsafe calculations', () {
    final card = NoteWidget.parse(r'''
type: card
title: Test
state: {n: 0}
children:
  - type: row
    visibleWhen: "n != 0"
    children:
      - {type: text, value: "${10 / n}"}
  - type: row
    children:
      - {type: text, value: Empty, visibleWhen: false}
  - type: button
    label: Test
    enabledWhen: "${n > 0}"
    action: {set: n, value: "10 / n"}
  - type: progress
    value: "n / 2 + 0.25"
    target: 1
''');
    expect(card.children, hasLength(2));
    expect((card.children.first as NoteButton).edit, isNull);
    expect((card.children.last as NoteProgress).value, 0.25);
  });
}
