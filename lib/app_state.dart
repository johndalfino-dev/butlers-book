import 'package:flutter/foundation.dart';

import 'db.dart';
import 'models.dart';
import 'reminders.dart';

/// Holds loaded data and keeps reminders in sync with it.
class AppState extends ChangeNotifier {
  AppState(this.db);
  final AppDb db;

  List<Task> tasks = [];
  List<Person> people = [];
  List<Room> rooms = [];
  List<StorageLocation> locations = [];
  List<Item> items = [];
  List<BinderEntry> binder = [];
  Map<int, String> itemCovers = {};
  Map<int, String> binderCovers = {};
  int reminderHour = 8;
  int reminderMinute = 0;

  Person? personById(int? id) {
    if (id == null) return null;
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  Task? taskById(int id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> load() async {
    tasks = await db.tasks();
    people = await db.people();
    rooms = await db.rooms();
    locations = await db.locations();
    items = await db.items();
    binder = await db.binder();
    itemCovers = await db.coverPhotos('item');
    binderCovers = await db.coverPhotos('binder');
    final time = await db.setting('reminder_time');
    if (time != null) {
      final p = time.split(':');
      reminderHour = int.parse(p[0]);
      reminderMinute = int.parse(p[1]);
    }
    notifyListeners();
    await Reminders.instance.rescheduleAll(tasks, people,
        hour: reminderHour, minute: reminderMinute);
  }

  Room? roomById(int? id) => _find(rooms, id, (r) => r.id);
  StorageLocation? locationById(int? id) => _find(locations, id, (l) => l.id);
  Item? itemById(int? id) => _find(items, id, (i) => i.id);
  BinderEntry? binderById(int? id) => _find(binder, id, (b) => b.id);

  static T? _find<T>(List<T> list, int? id, int? Function(T) idOf) {
    if (id == null) return null;
    for (final x in list) {
      if (idOf(x) == id) return x;
    }
    return null;
  }

  Future<int> saveItem(Item item) async {
    final id = await db.saveItem(item);
    await load();
    return id;
  }

  Future<void> deleteItem(int id) async {
    await db.deleteItem(id);
    await load();
  }

  Future<int> saveBinder(BinderEntry e) async {
    final id = await db.saveBinder(e);
    await load();
    return id;
  }

  Future<void> deleteBinder(int id) async {
    await db.deleteBinder(id);
    await load();
  }

  Future<int> saveRoom(Room r) async {
    final id = await db.saveRoom(r);
    await load();
    return id;
  }

  Future<int> addLocation(Room room, String name) async {
    final id = await db.addLocation(room, name);
    await load();
    return id;
  }

  Future<int> saveTask(Task t) async {
    final id = await db.saveTask(t);
    await load();
    return id;
  }

  Future<void> deleteTask(int id) async {
    await db.deleteTask(id);
    await load();
  }

  Future<void> complete(Task t, {bool skip = false, String note = ''}) async {
    await db.complete(t, skip: skip, note: note);
    await load();
  }

  Future<void> savePerson(Person p) async {
    await db.savePerson(p);
    await load();
  }

  Future<void> deletePerson(int id) async {
    await db.deletePerson(id);
    await load();
  }

  Future<void> setReminderTime(int hour, int minute) async {
    await db.setSetting('reminder_time',
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}');
    await load();
  }
}
