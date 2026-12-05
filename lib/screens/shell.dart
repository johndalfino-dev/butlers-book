import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'binder_screen.dart';
import 'home_screen.dart';
import 'inventory_screen.dart';
import 'search_screen.dart';
import 'tasks_screen.dart';

/// The bottom bar: This Month, Tasks, Binder, Inventory, Search.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});
  final AppState state;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Scaffold(
      body: IndexedStack(index: _index, children: [
        HomeScreen(state: s),
        TasksScreen(state: s),
        BinderScreen(state: s),
        InventoryScreen(state: s),
        SearchScreen(state: s),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'This Month'),
          NavigationDestination(
              icon: Icon(Icons.check_box_outlined),
              selectedIcon: Icon(Icons.check_box),
              label: 'Tasks'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Binder'),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Inventory'),
          NavigationDestination(
              icon: Icon(Icons.search), selectedIcon: Icon(Icons.search), label: 'Search'),
        ],
      ),
    );
  }
}
