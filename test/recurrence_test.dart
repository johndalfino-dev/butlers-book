import 'package:butlers_book/recurrence.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int y, int m, int day) => DateTime(y, m, day);

void main() {
  group('fixed schedules', () {
    test('every 3 days', () {
      const r = RecurrenceRule(type: RepeatType.daily, interval: 3);
      expect(r.between(d(2026, 1, 1), d(2026, 1, 1), d(2026, 1, 10)),
          [d(2026, 1, 1), d(2026, 1, 4), d(2026, 1, 7), d(2026, 1, 10)]);
    });

    test('weekly on Mon and Thu, every 2 weeks', () {
      // 2026-12-07 is a Monday.
      const r = RecurrenceRule(
          type: RepeatType.weekly, interval: 2, weekdays: {1, 4});
      expect(r.between(d(2026, 12, 7), d(2026, 12, 1), d(2026, 12, 31)),
          [d(2026, 12, 7), d(2026, 12, 10), d(2026, 12, 21), d(2026, 12, 24)]);
    });

    test('weekly starting mid-week skips earlier weekdays that week', () {
      // 2026-12-09 is a Wednesday.
      const r = RecurrenceRule(type: RepeatType.weekly, weekdays: {1, 5});
      expect(r.between(d(2026, 12, 9), d(2026, 12, 1), d(2026, 12, 15)),
          [d(2026, 12, 11), d(2026, 12, 14)]);
    });

    test('monthly on the 31st clamps to month end', () {
      const r = RecurrenceRule(type: RepeatType.monthly);
      expect(r.between(d(2027, 1, 31), d(2027, 1, 1), d(2027, 4, 30)),
          [d(2027, 1, 31), d(2027, 2, 28), d(2027, 3, 31), d(2027, 4, 30)]);
    });

    test('last Saturday of the month', () {
      // 2026-12-26 is the last Saturday of December 2026.
      const r = RecurrenceRule(
          type: RepeatType.monthly, monthlyMode: MonthlyMode.nthWeekday, nth: -1);
      expect(r.between(d(2026, 12, 26), d(2026, 12, 1), d(2027, 2, 28)),
          [d(2026, 12, 26), d(2027, 1, 30), d(2027, 2, 27)]);
    });

    test('2nd Tuesday of the month', () {
      // 2026-12-08 is the 2nd Tuesday.
      const r = RecurrenceRule(
          type: RepeatType.monthly, monthlyMode: MonthlyMode.nthWeekday, nth: 2);
      expect(r.between(d(2026, 12, 8), d(2026, 12, 1), d(2027, 1, 31)),
          [d(2026, 12, 8), d(2027, 1, 12)]);
    });

    test('monthly limited to April and October', () {
      const r = RecurrenceRule(type: RepeatType.monthly, months: {4, 10});
      expect(r.between(d(2027, 1, 15), d(2027, 1, 1), d(2027, 12, 31)),
          [d(2027, 4, 15), d(2027, 10, 15)]);
    });

    test('yearly on Feb 29 falls back to Feb 28', () {
      const r = RecurrenceRule(type: RepeatType.yearly);
      expect(r.between(d(2028, 2, 29), d(2028, 1, 1), d(2030, 12, 31)),
          [d(2028, 2, 29), d(2029, 2, 28), d(2030, 2, 28)]);
    });

    test('notBefore hides occurrences already handled', () {
      const r = RecurrenceRule(type: RepeatType.weekly);
      expect(
          r.between(d(2026, 12, 7), d(2026, 12, 1), d(2026, 12, 31),
              notBefore: d(2026, 12, 15)),
          [d(2026, 12, 21), d(2026, 12, 28)]);
    });
  });

  group('completing and skipping', () {
    const monthly = RecurrenceRule(type: RepeatType.monthly);

    test('done on time moves to next month', () {
      expect(monthly.nextDueAfterDone(d(2026, 1, 1), d(2026, 12, 1), d(2026, 12, 1)),
          d(2027, 1, 1));
    });

    test('done early still moves to the following occurrence', () {
      expect(monthly.nextDueAfterDone(d(2026, 1, 1), d(2026, 12, 1), d(2026, 11, 28)),
          d(2027, 1, 1));
    });

    test('done late after missing several months lands in the future', () {
      expect(monthly.nextDueAfterDone(d(2026, 1, 1), d(2026, 9, 1), d(2026, 12, 5)),
          d(2027, 1, 1));
    });

    test('skip advances one occurrence', () {
      expect(monthly.nextDueAfterSkip(d(2026, 1, 1), d(2026, 12, 1)),
          d(2027, 1, 1));
    });

    test('after-done counts from the completion date', () {
      const r = RecurrenceRule(
          type: RepeatType.afterDone, interval: 3, afterUnit: AfterUnit.months);
      expect(r.nextDueAfterDone(d(2026, 1, 1), d(2026, 12, 1), d(2026, 12, 10)),
          d(2027, 3, 10));
    });

    test('one-time task finishes', () {
      expect(RecurrenceRule.once.nextDueAfterDone(d(2026, 12, 5), d(2026, 12, 5), d(2026, 12, 5)),
          isNull);
    });
  });

  test('json round trip', () {
    const r = RecurrenceRule(
        type: RepeatType.weekly, interval: 2, weekdays: {1, 3}, months: {6});
    final back = RecurrenceRule.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
  });

  test('descriptions', () {
    expect(
        const RecurrenceRule(type: RepeatType.weekly, interval: 2, weekdays: {1, 4})
            .describe(d(2026, 12, 7)),
        'Every 2 weeks on Mon, Thu');
    expect(
        const RecurrenceRule(
                type: RepeatType.monthly, monthlyMode: MonthlyMode.nthWeekday, nth: -1)
            .describe(d(2026, 12, 26)),
        'Every month on the last Sat');
    expect(
        const RecurrenceRule(
                type: RepeatType.afterDone, interval: 3, afterUnit: AfterUnit.months)
            .describe(d(2026, 12, 26)),
        '3 months after last done');
  });
}
