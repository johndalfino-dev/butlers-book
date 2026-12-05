import 'models.dart';
import 'recurrence.dart';

class MonthEntry {
  final Task task;
  final DateTime date;

  /// True when this is the task's actual next due date (can be ticked off).
  final bool isCurrent;
  final bool overdue;

  const MonthEntry(this.task, this.date,
      {required this.isCurrent, this.overdue = false});
}

class MonthView {
  final List<MonthEntry> overdue;
  final List<MonthEntry> entries;
  const MonthView(this.overdue, this.entries);
}

/// Builds the list of task occurrences for the month containing [month].
MonthView buildMonth(List<Task> tasks, DateTime month, {DateTime? today}) {
  final now = dateOnly(today ?? DateTime.now());
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final isThisMonth = now.year == month.year && now.month == month.month;
  final overdue = <MonthEntry>[];
  final entries = <MonthEntry>[];

  for (final t in tasks) {
    if (t.archived || t.nextDue == null) continue;
    final due = dateOnly(t.nextDue!);
    final isOverdue = due.isBefore(now);
    if (isOverdue && isThisMonth) {
      overdue.add(MonthEntry(t, due, isCurrent: true, overdue: true));
    }
    final dates = <DateTime>{};
    if (!isOverdue && !due.isBefore(first) && !due.isAfter(last)) {
      dates.add(due);
    }
    final List<DateTime> more;
    switch (t.rule.type) {
      case RepeatType.once:
        more = const [];
      case RepeatType.afterDone:
        more = t.rule.between(due, first, last);
      default:
        more = t.rule.between(t.startDate, first, last, notBefore: due);
    }
    for (final d in more) {
      if (d == due && isOverdue) continue;
      if (d.isBefore(now) && d != due) continue;
      dates.add(d);
    }
    for (final d in dates) {
      entries.add(MonthEntry(t, d, isCurrent: d == due));
    }
  }
  overdue.sort((a, b) => a.date.compareTo(b.date));
  entries.sort((a, b) {
    final c = a.date.compareTo(b.date);
    return c != 0 ? c : a.task.title.toLowerCase().compareTo(b.task.title.toLowerCase());
  });
  return MonthView(overdue, entries);
}
