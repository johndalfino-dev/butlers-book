import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../photos.dart';
import '../search.dart';
import 'binder_screen.dart';
import 'inventory_screen.dart';
import 'task_detail.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(t, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
        );
    void go(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final r = search(state, _q);
        return Scaffold(
          appBar: AppBar(
            title: TextField(
              autofocus: false,
              decoration: const InputDecoration(
                hintText: 'Search tasks, items, recipes...',
                border: InputBorder.none,
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          body: ListView(children: [
            if (_q.trim().isNotEmpty && r.isEmpty)
              const Padding(padding: EdgeInsets.all(32), child: Text('No matches.', textAlign: TextAlign.center)),
            if (r.tasks.isNotEmpty) header('Tasks'),
            for (final t in r.tasks)
              ListTile(
                leading: const Icon(Icons.check_box_outlined),
                title: Text(t.title),
                subtitle: t.category.isEmpty ? null : Text(t.category),
                onTap: () => go(TaskDetailScreen(state: state, taskId: t.id!)),
              ),
            if (r.items.isNotEmpty) header('Inventory'),
            for (final i in r.items)
              ListTile(
                leading: photoThumb(state.itemCovers[i.id], size: 44, fallback: Icons.inventory_2_outlined),
                title: Text(i.name),
                subtitle: Text('${i.code} · ${state.roomById(i.roomId)?.name ?? ''}'),
                onTap: () => go(ItemDetailScreen(state: state, itemId: i.id!)),
              ),
            if (r.binder.isNotEmpty) header('Binder'),
            for (final b in r.binder)
              ListTile(
                leading: photoThumb(state.binderCovers[b.id], size: 44, fallback: Icons.menu_book_outlined),
                title: Text(b.title),
                subtitle: Text(b.category),
                onTap: () => go(BinderDetailScreen(state: state, entryId: b.id!)),
              ),
          ]),
        );
      },
    );
  }
}
