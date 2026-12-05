import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../month_entries.dart';
import '../recurrence.dart';
import '../reminders.dart';
import 'people_screen.dart';
import 'settings_screen.dart';
import 'task_detail.dart';
import 'task_edit.dart';

/// Width at which the open Fold (or a tablet) gets list + detail side by side.
const kTwoPaneWidth = 700.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late DateTime _month;
  int? _selectedId;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    Reminders.instance.onOpenTask = _openFromReminder;
    final launchId = Reminders.instance.launchTaskId;
    if (launchId != null) {
      Reminders.instance.launchTaskId = null;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _openFromReminder(launchId));
    }
  }

  void _openFromReminder(int id) {
    final task = state.taskById(id);
    if (task == null || !mounted) return;
    final person = state.personById(task.assigneeId);
    if (person != null) {
      sendReminderTo(person, task);
    }
    _open(id, MediaQuery.sizeOf(context).width >= kTwoPaneWidth);
  }

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  void _open(int id, bool twoPane) {
    if (twoPane) {
      setState(() => _selectedId = id);
    } else {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => TaskDetailScreen(state: state, taskId: id)));
    }
  }

  Future<void> _add(bool twoPane) async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(
        builder: (_) => TaskEditScreen(state: state), fullscreenDialog: true));
    if (id != null && twoPane) setState(() => _selectedId = id);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final twoPane = box.maxWidth >= kTwoPaneWidth;
      return ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final list = _buildList(context, twoPane);
          final selected =
              _selectedId == null ? null : state.taskById(_selectedId!);
          return Scaffold(
            appBar: AppBar(
              title: const Text('This Month'),
              actions: [
                IconButton(
                  tooltip: 'Household',
                  icon: const Icon(Icons.people_outline),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => PeopleScreen(state: state))),
                ),
                IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => SettingsScreen(state: state))),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              heroTag: 'month-fab',
              onPressed: () => _add(twoPane),
              icon: const Icon(Icons.add),
              label: const Text('Task'),
            ),
            body: twoPane
                ? Row(children: [
                    SizedBox(width: box.maxWidth * 0.42, child: list),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: selected == null
                          ? const Center(child: Text('Select a task'))
                          : TaskDetailBody(
                              key: ValueKey(selected.id),
                              state: state,
                              taskId: selected.id!,
                              onDeleted: () =>
                                  setState(() => _selectedId = null),
                            ),
                    ),
                  ])
                : list,
          );
        },
      );
    });
  }

  Widget _buildList(BuildContext context, bool twoPane) {
    final view = buildMonth(state.tasks, _month);
    final theme = Theme.of(context);
    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Row(children: [
          IconButton(
              tooltip: 'Previous month',
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: GestureDetector(
              onTap: () {
                final now = DateTime.now();
                setState(() => _month = DateTime(now.year, now.month));
              },
              child: Text(DateFormat.yMMMM().format(_month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge),
            ),
          ),
          IconButton(
              tooltip: 'Next month',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right)),
        ]),
      ),
    ];

    if (view.overdue.isNotEmpty) {
      children.add(_header(context, 'Overdue', color: theme.colorScheme.error));
      children.addAll(view.overdue.map((e) => _tile(context, e, twoPane)));
    }

    DateTime? week;
    for (final e in view.entries) {
      final monday = DateTime(e.date.year, e.date.month, e.date.day - (e.date.weekday - 1));
      if (week != monday) {
        week = monday;
        children.add(_header(context, 'Week of ${DateFormat.MMMd().format(monday)}'));
      }
      children.add(_tile(context, e, twoPane));
    }

    if (view.overdue.isEmpty && view.entries.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          state.tasks.isEmpty
              ? 'No tasks yet. Tap "Task" to add your first one.'
              : 'Nothing due this month.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
      ));
    }
    children.add(const SizedBox(height: 88));
    return ListView(children: children);
  }

  Widget _header(BuildContext context, String text, {Color? color}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: color ?? Theme.of(context).colorScheme.primary)),
      );

  Widget _tile(BuildContext context, MonthEntry e, bool twoPane) {
    final theme = Theme.of(context);
    final person = state.personById(e.task.assigneeId);
    final dateText = DateFormat.MMMEd().format(e.date);
    final subtitle = [
      dateText,
      if (person != null) person.name,
      if (e.task.category.isNotEmpty) e.task.category,
    ].join(' · ');
    final isToday = e.date == dateOnly(DateTime.now());
    return ListTile(
      selected: twoPane && _selectedId == e.task.id,
      leading: e.isCurrent
          ? IconButton(
              tooltip: 'Mark done',
              icon: Icon(Icons.radio_button_unchecked,
                  color: e.overdue ? theme.colorScheme.error : null),
              onPressed: () => _markDone(e),
            )
          : const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.event_repeat, size: 22),
            ),
      title: Text(e.task.title,
          style: e.isCurrent
              ? null
              : TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      subtitle: Text(isToday ? 'Today · $subtitle' : subtitle),
      onTap: () => _open(e.task.id!, twoPane),
    );
  }

  Future<void> _markDone(MonthEntry e) async {
    await state.complete(e.task);
    if (!mounted) return;
    final updated = state.taskById(e.task.id!);
    final next = updated?.nextDue;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(next == null
          ? '"${e.task.title}" done'
          : '"${e.task.title}" done. Next due ${DateFormat.MMMd().format(next)}.'),
    ));
  }
}
