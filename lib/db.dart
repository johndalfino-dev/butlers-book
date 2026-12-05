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
        version: 2,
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
          await _createV2(db);
        },
        onUpgrade: (db, from, to) async {
          if (from < 2) await _createV2(db);
        },
      ),
    );
    return AppDb._(db);
  }

  Future<void> close() => db.close();

  static const starterRooms = [
    ('Kitchen', 'KIT'),
    ('Dining room', 'DIN'),
    ('Sun room', 'SUN'),
    ('Craft room', 'CRA'),
    ('Den', 'DEN'),
    ('Piano room', 'PIA'),
    ('Main bathroom', 'BTH'),
    ('Laundry room', 'LAU'),
    ('Master bedroom', 'MBR'),
    ('Master bathroom', 'MBT'),
  ];

  static Future<void> _createV2(Database db) async {
    const ts =
        "created_at TEXT NOT NULL DEFAULT (datetime('now')), updated_at TEXT NOT NULL DEFAULT (datetime('now'))";
    await db.execute('''CREATE TABLE rooms(
      id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL, code TEXT NOT NULL UNIQUE, sort INTEGER NOT NULL DEFAULT 0,
      floor TEXT, blueprint TEXT, $ts)''');
    await db.execute('''CREATE TABLE locations(
      id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
      room_id INTEGER NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
      name TEXT NOT NULL, code TEXT NOT NULL UNIQUE, $ts)''');
    await db.execute('''CREATE TABLE items(
      id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
      code TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
      room_id INTEGER NOT NULL REFERENCES rooms(id),
      location_id INTEGER REFERENCES locations(id) ON DELETE SET NULL,
      quantity INTEGER NOT NULL DEFAULT 1, notes TEXT, purchase_date TEXT,
      price TEXT, warranty_end TEXT, blueprint TEXT, $ts)''');
    await db.execute('''CREATE TABLE binder(
      id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
      title TEXT NOT NULL, category TEXT, body TEXT, source TEXT, $ts)''');
    await db.execute('''CREATE TABLE photos(
      id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL UNIQUE,
      owner_type TEXT NOT NULL, owner_id INTEGER NOT NULL, file TEXT NOT NULL,
      $ts)''');
    await db.execute(
        'CREATE INDEX photos_owner ON photos(owner_type, owner_id)');
    var i = 0;
    for (final (name, code) in starterRooms) {
      await db.insert('rooms',
          {'uid': _uuid.v4(), 'name': name, 'code': code, 'sort': i++});
    }
  }

  // Rooms and locations
  Future<List<Room>> rooms() async =>
      (await db.query('rooms', orderBy: 'sort, name COLLATE NOCASE'))
          .map(Room.fromRow)
          .toList();

  Future<int> saveRoom(Room room) async {
    final row = room.toRow()..remove('id');
    if (room.id == null) {
      final maxSort = Sqflite.firstIntValue(
              await db.rawQuery('SELECT MAX(sort) FROM rooms')) ??
          0;
      row['sort'] = maxSort + 1;
      return db.insert('rooms', row);
    }
    await db.update('rooms', row, where: 'id = ?', whereArgs: [room.id]);
    return room.id!;
  }

  Future<List<StorageLocation>> locations() async =>
      (await db.query('locations', orderBy: 'name COLLATE NOCASE'))
          .map(StorageLocation.fromRow)
          .toList();

  Future<int> addLocation(Room room, String name) async {
    final code = await _nextCode('locations', '${room.code}-L', 2);
    return db.insert('locations',
        StorageLocation(uid: newUid(), roomId: room.id!, name: name, code: code)
            .toRow()
          ..remove('id'));
  }

  /// Next code like PREFIX + zero-padded number, e.g. KIT-014.
  Future<String> _nextCode(String table, String prefix, int width) async {
    final rows = await db.query(table,
        columns: ['code'], where: 'code LIKE ?', whereArgs: ['$prefix%']);
    var max = 0;
    for (final r in rows) {
      final n = int.tryParse((r['code'] as String).substring(prefix.length));
      if (n != null && n > max) max = n;
    }
    return '$prefix${(max + 1).toString().padLeft(width, '0')}';
  }

  // Items
  Future<List<Item>> items() async =>
      (await db.query('items', orderBy: 'name COLLATE NOCASE'))
          .map(Item.fromRow)
          .toList();

  Future<String> nextItemCode(Room room) => _nextCode('items', '${room.code}-', 3);

  Future<int> saveItem(Item item) async {
    final row = item.toRow()..remove('id');
    if (item.id == null) return db.insert('items', row);
    row['updated_at'] = DateTime.now().toIso8601String();
    await db.update('items', row, where: 'id = ?', whereArgs: [item.id]);
    return item.id!;
  }

  Future<void> deleteItem(int id) async {
    await db.delete('photos', where: 'owner_type = ? AND owner_id = ?', whereArgs: ['item', id]);
    await db.delete('items', where: 'id = ?', whereArgs: [id]);
  }

  // Binder
  Future<List<BinderEntry>> binder() async =>
      (await db.query('binder', orderBy: 'title COLLATE NOCASE'))
          .map(BinderEntry.fromRow)
          .toList();

  Future<int> saveBinder(BinderEntry e) async {
    final row = e.toRow()..remove('id');
    if (e.id == null) return db.insert('binder', row);
    row['updated_at'] = DateTime.now().toIso8601String();
    await db.update('binder', row, where: 'id = ?', whereArgs: [e.id]);
    return e.id!;
  }

  Future<void> deleteBinder(int id) async {
    await db.delete('photos', where: 'owner_type = ? AND owner_id = ?', whereArgs: ['binder', id]);
    await db.delete('binder', where: 'id = ?', whereArgs: [id]);
  }

  // Photos
  Future<List<Photo>> photos(String ownerType, int ownerId) async => (await db.query(
          'photos',
          where: 'owner_type = ? AND owner_id = ?',
          whereArgs: [ownerType, ownerId],
          orderBy: 'id'))
      .map(Photo.fromRow)
      .toList();

  /// First photo of every owner of [ownerType], for list thumbnails.
  Future<Map<int, String>> coverPhotos(String ownerType) async {
    final rows = await db.rawQuery(
        'SELECT owner_id, file FROM photos WHERE id IN '
        '(SELECT MIN(id) FROM photos WHERE owner_type = ? GROUP BY owner_id)',
        [ownerType]);
    return {for (final r in rows) r['owner_id'] as int: r['file'] as String};
  }

  Future<int> addPhoto(String ownerType, int ownerId, String file) => db.insert(
      'photos',
      Photo(uid: newUid(), ownerType: ownerType, ownerId: ownerId, file: file).toRow()
        ..remove('id'));

  Future<void> deletePhoto(int id) =>
      db.delete('photos', where: 'id = ?', whereArgs: [id]);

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
