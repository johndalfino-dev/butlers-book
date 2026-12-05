import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';

/// Household members who can be assigned tasks and get texted reminders.
class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Household')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(context, null),
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Person'),
        ),
        body: state.people.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Add the people in your household. When a task assigned to '
                  'someone is due, your reminder lets you text or email them '
                  'with one tap.',
                  textAlign: TextAlign.center,
                ),
              )
            : ListView(children: [
                for (final p in state.people)
                  ListTile(
                    leading: CircleAvatar(child: Text(p.name.characters.first.toUpperCase())),
                    title: Text(p.name),
                    subtitle: Text([p.phone, p.email].where((s) => s.isNotEmpty).join(' · ')),
                    onTap: () => _edit(context, p),
                  ),
              ]),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Person? p) async {
    final name = TextEditingController(text: p?.name ?? '');
    final phone = TextEditingController(text: p?.phone ?? '');
    final email = TextEditingController(text: p?.email ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p == null ? 'Add person' : 'Edit person'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: p == null,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile number (for texts)'),
            ),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email (if no mobile)'),
            ),
          ]),
        ),
        actions: [
          if (p != null)
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'delete'),
                child: const Text('Remove')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Save')),
        ],
      ),
    );
    if (result == 'delete' && p != null) {
      await state.deletePerson(p.id!);
    } else if (result == 'save' && name.text.trim().isNotEmpty) {
      await state.savePerson(Person(
        id: p?.id,
        uid: p?.uid ?? newUid(),
        name: name.text.trim(),
        phone: phone.text.trim(),
        email: email.text.trim(),
      ));
    }
  }
}
