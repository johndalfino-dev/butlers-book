import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';
import 'recurrence.dart';

const _uuid = Uuid();
String newUid() => _uuid.v4();

/// Local SQLite store. Every record carries a uid and timestamps so it can be
/// synced to other devices later.
class AppDb {
  AppDb._(this.db);
  final Database db;

  static Future<AppDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'butlers_book.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          const ts =
              "created_at TEXT NOT NULL DEFAULT (datetime('now')), updated_at TEXT NOT NULL DEFAULT (datetime('now'))";
          await db.execute('''CREATE TABLE people(
            id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL, phone TEXT, email TEXT, $ts)''');
          await db.execute('''CREATE TABLE tasks(
            id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
            title TEXT NOT NULL, instructions TEXT, category TEXT,
            rule TEXT NOT NULL, start_date TEXT NOT NULL, next_due TEXT,
            remind_days_before INTEGER NOT NULL DEFAULT 0,
            assignee_id INTEGER REFERENCES people(id) ON DELETE SET NULL,
            archived INTEGER NOT NULL DEFAULT 0, $ts)''');
          await db.execute('''CREATE TABLE completions(
            id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
            task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
            done_on TEXT NOT NULL, due_on TEXT, skipped INTEGER NOT NULL DEFAULT 0,
            note TEXT, person_id INTEGER REFERENCES people(id) ON DELETE SET NULL,
            $ts)''');
          await db.execute('''CREATE TABLE settings(
            key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
        },
      ),
    );
    return AppDb._(db);
  }

  Future<void> close() => db.close();

  // People
  Future<List<Person>> people() async =>
      (await db.query('people', orderBy: 'name COLLATE NOCASE'))
          .map(Person.fromRow)
          .toList();

  Future<int> savePerson(Person person) async {
    final row = person.toRow()..remove('id');
    if (person.id == null) return db.insert('people', row);
    row['updated_at'] = DateTime.now().toIso8601String();
    await db.update('people', row, where: 'id = ?', whereArgs: [person.id]);
    return person.id!;
  }

  Future<void> deletePerson(int id) =>
      db.delete('people', where: 'id = ?', whereArgs: [id]);

  // Tasks
  Future<List<Task>> tasks({bool includeArchived = false}) async => (await db
          .query('tasks',
              where: includeArchived ? null : 'archived = 0',
              orderBy: 'title COLLATE NOCASE'))
      .map(Task.fromRow)
      .toList();

  Future<Task?> task(int id) async {
    final r = await db.query('tasks', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Task.fromRow(r.first);
  }

  Future<int> saveTask(Task task) async {
    final row = task.toRow()..remove('id');
    if (task.id == null) return db.insert('tasks', row);
    row['updated_at'] = DateTime.now().toIso8601String();
    await db.update('tasks', row, where: 'id = ?', whereArgs: [task.id]);
    return task.id!;
  }

  Future<void> deleteTask(int id) =>
      db.delete('tasks', where: 'id = ?', whereArgs: [id]);

  Future<List<Completion>> completions(int taskId) async => (await db.query(
          'completions',
          where: 'task_id = ?',
          whereArgs: [taskId],
          orderBy: 'done_on DESC, id DESC'))
      .map(Completion.fromRow)
      .toList();

  /// Marks the task's current occurrence done (or skipped) and advances it.
  Future<Task> complete(Task task,
      {DateTime? doneOn, bool skip = false, String note = '', int? personId}) async {
    final today = dateOnly(doneOn ?? DateTime.now());
    final due = task.nextDue ?? today;
    final next = skip
        ? task.rule.nextDueAfterSkip(task.startDate, due)
        : task.rule.nextDueAfterDone(task.startDate, due, today);
    final updated = task.copyWith(nextDue: () => next);
    await db.transaction((txn) async {
      await txn.insert(
          'completions',
          (Completion(
            uid: newUid(),
            taskId: task.id!,
            doneOn: today,
            dueOn: due,
            skipped: skip,
            note: note,
            personId: personId ?? task.assigneeId,
          ).toRow()
            ..remove('id')));
      await txn.update(
          'tasks',
          {
            'next_due': next == null ? null : fmtDate(next),
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [task.id]);
    });
    return updated;
  }

  // Settings
  Future<String?> setting(String key) async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) => db.insert(
      'settings', {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace);
}
