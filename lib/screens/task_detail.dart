import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models.dart';
import '../recurrence.dart';
import '../reminders.dart';
import 'task_edit.dart';

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.state, required this.taskId});
  final AppState state;
  final int taskId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: TaskDetailBody(
          state: state,
          taskId: taskId,
          onDeleted: () => Navigator.of(context).pop(),
        ),
      );
}

class TaskDetailBody extends StatelessWidget {
  const TaskDetailBody(
      {super.key, required this.state, required this.taskId, this.onDeleted});
  final AppState state;
  final int taskId;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final task = state.taskById(taskId);
        if (task == null) return const SizedBox.shrink();
        return _Body(
            key: ValueKey(Object.hash(task.id, task.nextDue, state.tasks.length)),
            state: state,
            task: task,
            onDeleted: onDeleted);
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(
      {super.key, required this.state, required this.task, this.onDeleted});
  final AppState state;
  final Task task;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = state.personById(task.assigneeId);
    final due = task.nextDue;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(task.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip(
            avatar: const Icon(Icons.event, size: 18),
            label: Text(due == null
                ? 'Finished'
                : 'Due ${DateFormat.yMMMEd().format(due)}'),
          ),
          Chip(
            avatar: const Icon(Icons.repeat, size: 18),
            label: Text(task.rule.describe(task.startDate)),
          ),
          if (task.category.isNotEmpty)
            Chip(
                avatar: const Icon(Icons.label_outline, size: 18),
                label: Text(task.category)),
          Chip(
            avatar: const Icon(Icons.person_outline, size: 18),
            label: Text(person?.name ?? 'Me'),
          ),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (due != null)
            FilledButton.icon(
              onPressed: () => _done(context),
              icon: const Icon(Icons.check),
              label: const Text('Mark done'),
            ),
          if (due != null && task.rule.type != RepeatType.once)
            OutlinedButton.icon(
              onPressed: () => state.complete(task, skip: true),
              icon: const Icon(Icons.skip_next),
              label: const Text('Skip'),
            ),
          if (person != null && (person.phone.isNotEmpty || person.email.isNotEmpty))
            OutlinedButton.icon(
              onPressed: () => sendReminderTo(person, task),
              icon: Icon(person.phone.isNotEmpty ? Icons.sms_outlined : Icons.email_outlined),
              label: Text('Remind ${person.name}'),
            ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<int>(
                builder: (_) => TaskEditScreen(state: state, task: task),
                fullscreenDialog: true)),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit'),
          ),
        ]),
        if (task.instructions.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Instructions', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SelectableText(task.instructions, style: theme.textTheme.bodyLarge),
        ],
        const SizedBox(height: 24),
        Text('History', style: theme.textTheme.titleMedium),
        FutureBuilder<List<Completion>>(
          future: state.db.completions(task.id!),
          builder: (context, snap) {
            final items = snap.data ?? const <Completion>[];
            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Not done yet.'),
              );
            }
            return Column(
              children: [
                for (final c in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(c.skipped ? Icons.skip_next : Icons.check_circle_outline),
                    title: Text(
                        '${c.skipped ? 'Skipped' : 'Done'} ${DateFormat.yMMMd().format(c.doneOn)}'
                        '${state.personById(c.personId) == null ? '' : ' by ${state.personById(c.personId)!.name}'}'),
                    subtitle: c.note.isEmpty ? null : Text(c.note),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete task'),
          ),
        ),
      ],
    );
  }

  Future<void> _done(BuildContext context) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Done: ${task.title}'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Mark done')),
        ],
      ),
    );
    if (note != null) await state.complete(task, note: note);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this task?'),
        content: const Text('Its history will be deleted too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await state.deleteTask(task.id!);
      onDeleted?.call();
    }
  }
}
