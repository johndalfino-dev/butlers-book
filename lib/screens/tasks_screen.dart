import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models.dart';
import 'task_detail.dart';
import 'task_edit.dart';

/// Tasks tab: every task, grouped by category, with its schedule.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final groups = <String, List<Task>>{};
        for (final t in state.tasks) {
          groups.putIfAbsent(t.category.isEmpty ? 'General' : t.category, () => []).add(t);
        }
        final names = groups.keys.toList()..sort();
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('All tasks')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'tasks-fab',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<int>(
                fullscreenDialog: true, builder: (_) => TaskEditScreen(state: state))),
            icon: const Icon(Icons.add),
            label: const Text('Task'),
          ),
          body: ListView(children: [
            if (state.tasks.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text('No tasks yet. Tap "Task" to add one.', textAlign: TextAlign.center),
              ),
            for (final g in names) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(g,
                    style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
              ),
              for (final t in groups[g]!)
                ListTile(
                  title: Text(t.title),
                  subtitle: Text([
                    t.rule.describe(t.startDate),
                    t.nextDue == null ? 'Finished' : 'Next ${DateFormat.MMMd().format(t.nextDue!)}',
                    if (state.personById(t.assigneeId) != null) state.personById(t.assigneeId)!.name,
                  ].join(' · ')),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => TaskDetailScreen(state: state, taskId: t.id!))),
                ),
            ],
            const SizedBox(height: 88),
          ]),
        );
      },
    );
  }
}
