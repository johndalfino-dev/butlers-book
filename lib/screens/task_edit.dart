import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../recurrence.dart';

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// Create or edit a task. Pops with the task id when saved.
class TaskEditScreen extends StatefulWidget {
  const TaskEditScreen({super.key, required this.state, this.task});
  final AppState state;
  final Task? task;

  @override
  State<TaskEditScreen> createState() => _TaskEditScreenState();
}

class _TaskEditScreenState extends State<TaskEditScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _instructions;
  late DateTime _date;
  late RepeatType _type;
  late int _interval;
  late Set<int> _weekdays;
  late MonthlyMode _monthlyMode;
  late bool _lastWeekday;
  late AfterUnit _afterUnit;
  late Set<int> _monthFilter;
  late int _remindDays;
  int? _assignee;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _title = TextEditingController(text: t?.title ?? '');
    _category = TextEditingController(text: t?.category ?? '');
    _instructions = TextEditingController(text: t?.instructions ?? '');
    _date = t?.nextDue ?? t?.startDate ?? dateOnly(DateTime.now());
    final r = t?.rule ?? const RecurrenceRule(type: RepeatType.monthly);
    _type = r.type;
    _interval = r.interval;
    _weekdays = {...r.weekdays};
    _monthlyMode = r.monthlyMode;
    _lastWeekday = r.nth == -1;
    _afterUnit = r.afterUnit;
    _monthFilter = {...r.months};
    _remindDays = t?.remindDaysBefore ?? 0;
    _assignee = t?.assigneeId;
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _instructions.dispose();
    super.dispose();
  }

  int get _nthOfDate => ((_date.day - 1) ~/ 7) + 1;
  bool get _canBeLast =>
      _date.day + 7 > DateTime(_date.year, _date.month + 1, 0).day;

  RecurrenceRule _rule() => RecurrenceRule(
        type: _type,
        interval: _interval,
        weekdays: _type == RepeatType.weekly ? _weekdays : const {},
        monthlyMode: _monthlyMode,
        nth: _monthlyMode == MonthlyMode.nthWeekday
            ? (_lastWeekday && _canBeLast ? -1 : _nthOfDate)
            : 1,
        afterUnit: _afterUnit,
        months: (_type == RepeatType.once || _type == RepeatType.afterDone)
            ? const {}
            : _monthFilter,
      );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final rule = _rule();
    // The first occurrence on or after the chosen date becomes the next due.
    final found = rule.between(
        _date, _date, DateTime(_date.year + 20, _date.month, _date.day));
    final next = found.isEmpty ? null : found.first;
    final base = widget.task;
    final task = Task(
      id: base?.id,
      uid: base?.uid ?? newUid(),
      title: _title.text.trim(),
      category: _category.text.trim(),
      instructions: _instructions.text.trim(),
      rule: rule,
      startDate: _date,
      nextDue: next ?? _date,
      remindDaysBefore: _remindDays,
      assigneeId: _assignee,
      archived: base?.archived ?? false,
    );
    final id = await widget.state.saveTask(task);
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final people = widget.state.people;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'New task' : 'Edit task'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              autofocus: widget.task == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Task'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Give the task a name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _category,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Category (optional)',
                  hintText: 'e.g. Kitchen, Yard, Car'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: people.any((p) => p.id == _assignee) ? _assignee : null,
              decoration: const InputDecoration(labelText: 'Who does it'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Me')),
                for (final p in people)
                  DropdownMenuItem<int?>(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _assignee = v),
            ),
            if (people.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    'Add household members from the people icon on the home screen.',
                    style: theme.textTheme.bodySmall),
              ),
            const SizedBox(height: 20),
            Text('Schedule', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(widget.task == null ? 'First due' : 'Next due'),
              subtitle: Text(DateFormat.yMMMMEEEEd().format(_date)),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _date = dateOnly(picked));
              },
            ),
            DropdownButtonFormField<RepeatType>(
              isExpanded: true,
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Repeats'),
              items: const [
                DropdownMenuItem(value: RepeatType.once, child: Text('Does not repeat')),
                DropdownMenuItem(value: RepeatType.daily, child: Text('Daily')),
                DropdownMenuItem(value: RepeatType.weekly, child: Text('Weekly')),
                DropdownMenuItem(value: RepeatType.monthly, child: Text('Monthly')),
                DropdownMenuItem(value: RepeatType.yearly, child: Text('Yearly')),
                DropdownMenuItem(
                    value: RepeatType.afterDone, child: Text('A set time after last done')),
              ],
              onChanged: (v) => setState(() => _type = v!),
            ),
            if (_type != RepeatType.once) ...[
              const SizedBox(height: 12),
              Row(children: [
                Text(_type == RepeatType.afterDone ? 'Due' : 'Every'),
                const SizedBox(width: 12),
                SizedBox(
                  width: 72,
                  child: TextFormField(
                    initialValue: '$_interval',
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    onChanged: (v) =>
                        setState(() => _interval = (int.tryParse(v) ?? 1).clamp(1, 999)),
                  ),
                ),
                const SizedBox(width: 12),
                if (_type == RepeatType.afterDone)
                  DropdownButton<AfterUnit>(
                    value: _afterUnit,
                    items: const [
                      DropdownMenuItem(value: AfterUnit.days, child: Text('days')),
                      DropdownMenuItem(value: AfterUnit.weeks, child: Text('weeks')),
                      DropdownMenuItem(value: AfterUnit.months, child: Text('months')),
                      DropdownMenuItem(value: AfterUnit.years, child: Text('years')),
                    ],
                    onChanged: (v) => setState(() => _afterUnit = v!),
                  )
                else
                  Text({
                    RepeatType.daily: 'day(s)',
                    RepeatType.weekly: 'week(s)',
                    RepeatType.monthly: 'month(s)',
                    RepeatType.yearly: 'year(s)',
                  }[_type]!),
                if (_type == RepeatType.afterDone) const Text('  after done'),
              ]),
            ],
            if (_type == RepeatType.weekly) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, children: [
                for (var i = 1; i <= 7; i++)
                  FilterChip(
                    label: Text(_wd[i - 1]),
                    selected: _weekdays.isEmpty ? i == _date.weekday : _weekdays.contains(i),
                    onSelected: (on) => setState(() {
                      if (_weekdays.isEmpty) _weekdays.add(_date.weekday);
                      on ? _weekdays.add(i) : _weekdays.remove(i);
                    }),
                  ),
              ]),
            ],
            if (_type == RepeatType.monthly) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _monthlyMode == MonthlyMode.dayOfMonth
                    ? 'day'
                    : (_lastWeekday && _canBeLast ? 'last' : 'nth'),
                decoration: const InputDecoration(labelText: 'On'),
                items: [
                  DropdownMenuItem(value: 'day', child: Text('Day ${_date.day} of the month')),
                  DropdownMenuItem(
                      value: 'nth',
                      child: Text('The ${_ord(_nthOfDate)} ${_wd[_date.weekday - 1]}')),
                  if (_canBeLast)
                    DropdownMenuItem(
                        value: 'last', child: Text('The last ${_wd[_date.weekday - 1]}')),
                ],
                onChanged: (v) => setState(() {
                  _monthlyMode = v == 'day' ? MonthlyMode.dayOfMonth : MonthlyMode.nthWeekday;
                  _lastWeekday = v == 'last';
                }),
              ),
            ],
            if (_type == RepeatType.daily ||
                _type == RepeatType.weekly ||
                _type == RepeatType.monthly) ...[
              const SizedBox(height: 16),
              Text('Only in these months (leave all off for every month)',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Wrap(spacing: 6, children: [
                for (var m = 1; m <= 12; m++)
                  FilterChip(
                    label: Text(_months[m - 1]),
                    selected: _monthFilter.contains(m),
                    onSelected: (on) =>
                        setState(() => on ? _monthFilter.add(m) : _monthFilter.remove(m)),
                  ),
              ]),
            ],
            const SizedBox(height: 12),
            Text(_rule().describe(_date),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _remindDays,
              decoration: const InputDecoration(labelText: 'Reminder'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('On the due date')),
                DropdownMenuItem(value: 1, child: Text('1 day before')),
                DropdownMenuItem(value: 2, child: Text('2 days before')),
                DropdownMenuItem(value: 3, child: Text('3 days before')),
                DropdownMenuItem(value: 7, child: Text('1 week before')),
              ],
              onChanged: (v) => setState(() => _remindDays = v!),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _instructions,
              minLines: 4,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Instructions',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  static String _ord(int n) =>
      '$n${n == 1 ? 'st' : n == 2 ? 'nd' : n == 3 ? 'rd' : 'th'}';
}
