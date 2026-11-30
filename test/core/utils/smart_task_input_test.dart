import 'package:life_os/core/utils/smart_task_input.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime(2026, 11, 19, 18);

  test('recognizes the two tasks and exact source ranges from the note', () {
    const input =
        'Завтра в 7 утра сделать дз а с 8 до 9 в понедельник уборку в доме';
    final [homework, cleaning] = parseQuickTasks(input, now);
    expect(homework.title, 'сделать дз');
    expect(homework.startsAt, DateTime(2026, 11, 20, 7));
    expect(homework.endsAt, isNull);
    expect(homework.deadline, isNull);
    expect(cleaning.title, 'уборку в доме');
    expect(cleaning.startsAt, DateTime(2026, 11, 23, 8));
    expect(cleaning.endsAt, DateTime(2026, 11, 23, 9));
    expect(cleaning.issues, isEmpty);
    expect(
      [
        for (final span in cleaning.spans)
          input.substring(span.start, span.end),
      ],
      ['с 8 до 9', 'в понедельник', 'уборку в доме'],
    );
  });

  test(
    'uses local midnight for dates and keeps explicit deadlines separate',
    () {
      final [planned, deadlineOnly, text] = parseQuickTasks(
        'На 03.01 читать; сдать отчёт дедлайн послезавтра, приоритет высокий\n'
        'Разобрать планы и купить продукты',
        now,
      );
      expect(planned.startsAt, DateTime(2027, 1, 3));
      expect(planned.endsAt, isNull);
      expect(deadlineOnly.startsAt, isNull);
      expect(deadlineOnly.deadline, DateTime(2026, 11, 21));
      expect(deadlineOnly.title, 'сдать отчёт');
      expect(deadlineOnly.priority, 2);
      expect(text.title, 'Разобрать планы и купить продукты');
      expect(text.startsAt, isNull);
    },
  );

  test('resolves times of day and validates past-midnight intervals', () {
    final [evening, invalid, repeated] = parseQuickTasks(
      'Встреча с 7 до 9 вечера; Переезд с 22 до 02; Завтра сегодня отчёт',
      now,
    );
    expect(evening.startsAt, DateTime(2026, 11, 19, 19));
    expect(evening.endsAt, DateTime(2026, 11, 19, 21));
    expect(invalid.issues, [QuickTaskIssue.timeOrder]);
    expect(repeated.issues, [QuickTaskIssue.duplicateParameter]);
    expect(parseQuickTasks('Встреча в 18:70', now).single.issues, isNotEmpty);
    expect(parseQuickTasks('Встреча на 31.02', now).single.issues, isNotEmpty);
  });

  test(
    'edits the original field and preserves literal titles and other tasks',
    () {
      const input = 'Купить завтра молоко; во вторник спорт';
      final first = parseQuickTasks(input, now).first;
      const title = r'Посмотреть "Завтра"; открыть C:\docs';
      final changed = first.replaceField(
        input,
        QuickTaskField.title,
        quoteQuickTaskTitle(title),
      );
      final [renamed, other] = parseQuickTasks(changed, now);
      expect(renamed.title, title);
      expect(renamed.startsAt, DateTime(2026, 11, 20));
      expect(other.title, 'спорт');
      expect(
        parseQuickTasks(
          renamed.replaceField(changed, QuickTaskField.date, 'на 25.11.2026'),
          now,
        ).first.startsAt,
        DateTime(2026, 11, 25),
      );
    },
  );

  test('removing a leading time keeps the separate task', () {
    const input = 'Сделать дз а в 8 уборка';
    final second = parseQuickTasks(input, now).last;
    final changed = second.replaceField(input, QuickTaskField.time, '');
    final [homework, cleaning] = parseQuickTasks(changed, now);
    expect(homework.title, 'Сделать дз');
    expect(cleaning.title, 'уборка');
    expect(cleaning.startsAt, isNull);
  });

  group('English syntax', () {
    test('reads scheduling, an independent deadline, priority and project', () {
      final [draft] = parseQuickTasks(
        'Audit release tomorrow at 7am, due Monday, priority high, '
        'project: "Study; notes" @study-id',
        now,
      );
      expect(draft.title, 'Audit release');
      expect(draft.startsAt, DateTime(2026, 11, 20, 7));
      expect(draft.endsAt, isNull);
      expect(draft.deadline, DateTime(2026, 11, 23));
      expect(draft.priority, 2);
      expect(draft.projectName, 'Study; notes');
      expect(draft.projectId, 'study-id');
      expect(draft.issues, isEmpty);
    });

    test('reads ISO and slash dates, PM ranges and chained tasks', () {
      final [review, inspect, send] = parseQuickTasks(
        'Review on 2026-12-01 from 7 to 9 p.m. '
        'and then on 12/2 at 8 inspect logs\n'
        'Send report by the day after tomorrow',
        now,
      );
      expect(review.title, 'Review');
      expect(review.startsAt, DateTime(2026, 12, 1, 19));
      expect(review.endsAt, DateTime(2026, 12, 1, 21));
      expect(inspect.title, 'inspect logs');
      expect(inspect.startsAt, DateTime(2026, 12, 2, 8));
      expect(send.title, 'Send report');
      expect(send.startsAt, isNull);
      expect(send.deadline, DateTime(2026, 11, 21));
      expect([review, inspect, send].expand((draft) => draft.issues), isEmpty);
    });

    test('reports invalid dates and times without guessing', () {
      final [badDate, badTime, badRange] = parseQuickTasks(
        'Review on 02/30; call at 23 AM; meet from 8 PM to 7 PM',
        now,
      );
      expect(badDate.issues, [QuickTaskIssue.invalidDate]);
      expect(badTime.issues, [QuickTaskIssue.invalidTime]);
      expect(badRange.issues, [QuickTaskIssue.timeOrder]);
    });

    test('keeps literal titles and fields written in both languages', () {
      const title = '"Read Tomorrow; project: examples"';
      final [read, review] = parseQuickTasks(
        '$title завтра at 8 pm\nPrepare project rollout в понедельник',
        now,
      );
      expect(read.title, 'Read Tomorrow; project: examples');
      expect(read.startsAt, DateTime(2026, 11, 20, 20));
      expect(review.title, 'Prepare project rollout');
      expect(review.startsAt, DateTime(2026, 11, 23));
      expect(review.projectName, isNull);
    });
  });

  test('reads explicit project names and quoted separators per task', () {
    const input =
        'Завтра сделать дз, проект: Учёба; '
        'Позвонить, проект «Курсы; завтра», приоритет высокий\n'
        'Подготовить проект дома';
    final [homework, call, ordinary] = parseQuickTasks(input, now);
    expect(homework.title, 'сделать дз');
    expect(homework.projectName, 'Учёба');
    expect(call.title, 'Позвонить');
    expect(call.projectName, 'Курсы; завтра');
    expect(call.priority, 2);
    expect(call.day, isNull);
    expect(ordinary.projectName, isNull);
    expect(ordinary.title, 'Подготовить проект дома');
    final updated = homework.replaceField(
      input,
      QuickTaskField.project,
      'проект: "Курсы; завтра" @some-project-id',
    );
    final assigned = parseQuickTasks(updated, now).first;
    expect(assigned.projectName, 'Курсы; завтра');
    expect(assigned.projectId, 'some-project-id');
    expect(
      parseQuickTasks('Сделать дз, проект:', now).single.issues,
      contains(QuickTaskIssue.missingProjectName),
    );
  });
}
