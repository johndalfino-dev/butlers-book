import 'package:butlers_book/models.dart';
import 'package:butlers_book/month_entries.dart';
import 'package:butlers_book/recurrence.dart';
import 'package:flutter_test/flutter_test.dart';

Task t(String title, RecurrenceRule r, DateTime start, DateTime? due) =>
    Task(id: title.hashCode, uid: title, title: title, rule: r, startDate: start, nextDue: due);

void main() {
  final today = DateTime(2026, 12, 5);

  test('weekly task shows every remaining week; only the next one is tickable', () {
    // 2026-12-07 is a Monday.
    final task = t('Trash', const RecurrenceRule(type: RepeatType.weekly),
        DateTime(2026, 12, 7), DateTime(2026, 12, 7));
    final v = buildMonth([task], DateTime(2026, 12), today: today);
    expect(v.entries.map((e) => e.date.day), [7, 14, 21, 28]);
    expect(v.entries.where((e) => e.isCurrent).single.date.day, 7);
    expect(v.overdue, isEmpty);
  });

  test('overdue task appears in overdue list this month only', () {
    final task = t('Filter', const RecurrenceRule(type: RepeatType.monthly),
        DateTime(2026, 11, 1), DateTime(2026, 11, 1));
    final dec = buildMonth([task], DateTime(2026, 12), today: today);
    expect(dec.overdue.single.date, DateTime(2026, 11, 1));
    // The Dec 1 occurrence is in the past and not the current one: hidden.
    expect(dec.entries, isEmpty);
    final jan = buildMonth([task], DateTime(2027, 1), today: today);
    expect(jan.overdue, isEmpty);
    expect(jan.entries.single.date, DateTime(2027, 1, 1));
  });

  test('after-done task projects forward from its next due date', () {
    final task = t(
        'Water softener salt',
        const RecurrenceRule(type: RepeatType.afterDone, interval: 10),
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 10));
    final v = buildMonth([task], DateTime(2026, 12), today: today);
    expect(v.entries.map((e) => e.date.day), [10, 20, 30]);
  });

  test('finished one-time task is hidden', () {
    final task = t('Call plumber', RecurrenceRule.once, DateTime(2026, 12, 1), null);
    final v = buildMonth([task], DateTime(2026, 12), today: today);
    expect(v.entries, isEmpty);
    expect(v.overdue, isEmpty);
  });
}
