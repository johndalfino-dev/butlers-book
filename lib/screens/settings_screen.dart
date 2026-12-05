import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final time = TimeOfDay(hour: state.reminderHour, minute: state.reminderMinute);
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(children: [
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Reminder time'),
              subtitle: Text(time.format(context)),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: time);
                if (picked != null) {
                  await state.setReminderTime(picked.hour, picked.minute);
                }
              },
            ),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text("Butler's Book"),
              subtitle: Text('Milestone 1: tasks and reminders'),
            ),
          ]),
        );
      },
    );
  }
}
