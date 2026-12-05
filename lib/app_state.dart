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
