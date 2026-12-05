import 'app_state.dart';
import 'models.dart';

class SearchResults {
  final List<Task> tasks;
  final List<Item> items;
  final List<BinderEntry> binder;
  const SearchResults(this.tasks, this.items, this.binder);
  bool get isEmpty => tasks.isEmpty && items.isEmpty && binder.isEmpty;
}

/// Case-insensitive search; every word must appear somewhere in the record.
SearchResults search(AppState s, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const SearchResults([], [], []);
  bool hit(List<String> fields) {
    final text = fields.join('\n').toLowerCase();
    return words.every(text.contains);
  }

  return SearchResults(
    s.tasks.where((t) => hit([t.title, t.instructions, t.category])).toList(),
    s.items.where((i) {
      final room = s.roomById(i.roomId);
      final loc = s.locationById(i.locationId);
      return hit([i.name, i.code, i.notes, room?.name ?? '', loc?.name ?? '', loc?.code ?? '']);
    }).toList(),
    s.binder.where((b) => hit([b.title, b.body, b.category])).toList(),
  );
}
