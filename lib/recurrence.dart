/// Recurrence rules for household tasks.
///
/// All dates are plain calendar dates (local midnight); times are ignored.
library;

enum RepeatType { once, daily, weekly, monthly, yearly, afterDone }

enum MonthlyMode { dayOfMonth, nthWeekday }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Unit used by [RepeatType.afterDone].
enum AfterUnit { days, weeks, months, years }

class RecurrenceRule {
  final RepeatType type;

  /// Every N days/weeks/months/years.
  final int interval;

  /// For weekly: weekdays 1 (Mon) .. 7 (Sun). Empty = the start date's weekday.
  final Set<int> weekdays;

  /// For monthly.
  final MonthlyMode monthlyMode;

  /// For monthly nthWeekday: 1..4, or -1 for "last".
  final int nth;

  /// For afterDone.
  final AfterUnit afterUnit;

  /// Only allow occurrences in these months (1..12). Empty = all months.
  final Set<int> months;

  const RecurrenceRule({
    required this.type,
    this.interval = 1,
    this.weekdays = const {},
    this.monthlyMode = MonthlyMode.dayOfMonth,
    this.nth = 1,
    this.afterUnit = AfterUnit.days,
    this.months = const {},
  });

  static const once = RecurrenceRule(type: RepeatType.once);

  bool get isFixed =>
      type != RepeatType.once && type != RepeatType.afterDone;

  Map<String, Object?> toJson() => {
        'type': type.name,
        'interval': interval,
        'weekdays': weekdays.toList()..sort(),
        'monthlyMode': monthlyMode.name,
        'nth': nth,
        'afterUnit': afterUnit.name,
        'months': months.toList()..sort(),
      };

  factory RecurrenceRule.fromJson(Map<String, Object?> j) => RecurrenceRule(
        type: RepeatType.values.byName(j['type'] as String),
        interval: (j['interval'] as int?) ?? 1,
        weekdays: ((j['weekdays'] as List?) ?? const []).cast<int>().toSet(),
        monthlyMode: MonthlyMode.values
            .byName((j['monthlyMode'] as String?) ?? 'dayOfMonth'),
        nth: (j['nth'] as int?) ?? 1,
        afterUnit:
            AfterUnit.values.byName((j['afterUnit'] as String?) ?? 'days'),
        months: ((j['months'] as List?) ?? const []).cast<int>().toSet(),
      );

  /// Every occurrence of a fixed-schedule rule on or after [start], in order.
  /// For [RepeatType.once] yields just [start]. For [RepeatType.afterDone]
  /// yields the projected chain start, start+N, start+2N...
  Iterable<DateTime> occurrences(DateTime start) sync* {
    start = dateOnly(start);
    final n = interval < 1 ? 1 : interval;
    bool ok(DateTime d) => months.isEmpty || months.contains(d.month);
    switch (type) {
      case RepeatType.once:
        yield start;
      case RepeatType.daily:
        for (var k = 0;; k += n) {
          final d = DateTime(start.year, start.month, start.day + k);
          if (ok(d)) yield d;
        }
      case RepeatType.weekly:
        final days = (weekdays.isEmpty ? {start.weekday} : weekdays).toList()
          ..sort();
        final weekStart =
            DateTime(start.year, start.month, start.day - (start.weekday - 1));
        for (var w = 0;; w += n) {
          for (final wd in days) {
            final d = DateTime(
                weekStart.year, weekStart.month, weekStart.day + w * 7 + wd - 1);
            if (!d.isBefore(start) && ok(d)) yield d;
          }
        }
      case RepeatType.monthly:
        for (var m = 0;; m += n) {
          final first = DateTime(start.year, start.month + m, 1);
          final d = _monthlyDate(first.year, first.month, start);
          if (d != null && !d.isBefore(start) && ok(d)) yield d;
        }
      case RepeatType.yearly:
        for (var y = 0;; y += n) {
          final yr = start.year + y;
          final day = start.day.clamp(1, _daysInMonth(yr, start.month));
          final d = DateTime(yr, start.month, day);
          if (ok(d)) yield d;
        }
      case RepeatType.afterDone:
        for (var k = 0;; k++) {
          yield addAfter(start, k * n);
        }
    }
  }

  DateTime? _monthlyDate(int year, int month, DateTime start) {
    if (monthlyMode == MonthlyMode.dayOfMonth) {
      return DateTime(year, month, start.day.clamp(1, _daysInMonth(year, month)));
    }
    final wd = start.weekday;
    if (nth == -1) {
      final last = DateTime(year, month, _daysInMonth(year, month));
      final back = (last.weekday - wd + 7) % 7;
      return DateTime(year, month, last.day - back);
    }
    final first = DateTime(year, month, 1);
    final fwd = (wd - first.weekday + 7) % 7;
    final day = 1 + fwd + (nth - 1) * 7;
    if (day > _daysInMonth(year, month)) return null;
    return DateTime(year, month, day);
  }

  /// Adds [count] after-units to [from] (used by afterDone).
  DateTime addAfter(DateTime from, int count) {
    from = dateOnly(from);
    switch (afterUnit) {
      case AfterUnit.days:
        return DateTime(from.year, from.month, from.day + count);
      case AfterUnit.weeks:
        return DateTime(from.year, from.month, from.day + 7 * count);
      case AfterUnit.months:
        final m = DateTime(from.year, from.month + count, 1);
        return DateTime(
            m.year, m.month, from.day.clamp(1, _daysInMonth(m.year, m.month)));
      case AfterUnit.years:
        final y = from.year + count;
        return DateTime(
            y, from.month, from.day.clamp(1, _daysInMonth(y, from.month)));
    }
  }

  /// First occurrence strictly after [date], or null if none (once, or a
  /// months filter that can never match).
  DateTime? nextAfter(DateTime start, DateTime date) {
    date = dateOnly(date);
    if (type == RepeatType.once) return null;
    var guard = 0;
    for (final d in occurrences(start)) {
      if (d.isAfter(date)) return d;
      if (++guard > 200000) return null;
    }
    return null;
  }

  /// Occurrences within [from]..[to] inclusive, never before [notBefore].
  List<DateTime> between(DateTime start, DateTime from, DateTime to,
      {DateTime? notBefore}) {
    from = dateOnly(from);
    to = dateOnly(to);
    final floor = notBefore == null ? from : dateOnly(notBefore);
    final out = <DateTime>[];
    var guard = 0;
    for (final d in occurrences(start)) {
      if (d.isAfter(to)) break;
      if (!d.isBefore(from) && !d.isBefore(floor)) out.add(d);
      if (++guard > 200000) break;
    }
    return out;
  }

  /// Next due date after the task is completed on [doneOn] while due [due].
  DateTime? nextDueAfterDone(DateTime start, DateTime due, DateTime doneOn) {
    due = dateOnly(due);
    doneOn = dateOnly(doneOn);
    switch (type) {
      case RepeatType.once:
        return null;
      case RepeatType.afterDone:
        return addAfter(doneOn, interval < 1 ? 1 : interval);
      default:
        return nextAfter(start, due.isAfter(doneOn) ? due : doneOn);
    }
  }

  /// Next due date when the current occurrence is skipped.
  DateTime? nextDueAfterSkip(DateTime start, DateTime due) {
    switch (type) {
      case RepeatType.once:
        return null;
      case RepeatType.afterDone:
        return addAfter(due, interval < 1 ? 1 : interval);
      default:
        return nextAfter(start, due);
    }
  }

  /// A short human description, e.g. "Every 2 weeks on Mon, Thu".
  String describe(DateTime start) {
    const wdNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    String every(String unit) =>
        interval <= 1 ? 'Every $unit' : 'Every $interval ${unit}s';
    String ord(int n) => n == -1
        ? 'last'
        : '$n${n == 1 ? 'st' : n == 2 ? 'nd' : n == 3 ? 'rd' : 'th'}';
    String base;
    switch (type) {
      case RepeatType.once:
        return 'One time';
      case RepeatType.daily:
        base = every('day');
      case RepeatType.weekly:
        final days = (weekdays.isEmpty ? {start.weekday} : weekdays).toList()
          ..sort();
        base = '${every('week')} on ${days.map((d) => wdNames[d - 1]).join(', ')}';
      case RepeatType.monthly:
        base = monthlyMode == MonthlyMode.dayOfMonth
            ? '${every('month')} on day ${start.day}'
            : '${every('month')} on the ${ord(nth)} ${wdNames[start.weekday - 1]}';
      case RepeatType.yearly:
        base = '${every('year')} on ${monthNames[start.month - 1]} ${start.day}';
      case RepeatType.afterDone:
        final u = afterUnit.name.substring(0, afterUnit.name.length - 1);
        return '$interval $u${interval == 1 ? '' : 's'} after last done';
    }
    if (months.isNotEmpty) {
      final ms = months.toList()..sort();
      base += ' (${ms.map((m) => monthNames[m - 1]).join(', ')} only)';
    }
    return base;
  }
}
