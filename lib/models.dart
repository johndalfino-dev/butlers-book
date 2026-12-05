import 'dart:convert';

import 'recurrence.dart';

String fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

class Person {
  final int? id;
  final String uid;
  final String name;
  final String phone;
  final String email;

  const Person({
    this.id,
    required this.uid,
    required this.name,
    this.phone = '',
    this.email = '',
  });

  Map<String, Object?> toRow() => {
        'id': id,
        'uid': uid,
        'name': name,
        'phone': phone,
        'email': email,
      };

  factory Person.fromRow(Map<String, Object?> r) => Person(
        id: r['id'] as int,
        uid: r['uid'] as String,
        name: r['name'] as String,
        phone: (r['phone'] as String?) ?? '',
        email: (r['email'] as String?) ?? '',
      );
}

class Task {
  final int? id;
  final String uid;
  final String title;
  final String instructions;
  final String category;
  final RecurrenceRule rule;

  /// Anchor date the schedule is counted from.
  final DateTime startDate;

  /// Next date the task is due, or null when a one-time task is finished.
  final DateTime? nextDue;

  /// Days before the due date to remind (0 = on the day).
  final int remindDaysBefore;

  /// Household member responsible; null = the phone's owner.
  final int? assigneeId;
  final bool archived;

  const Task({
    this.id,
    required this.uid,
    required this.title,
    this.instructions = '',
    this.category = '',
    required this.rule,
    required this.startDate,
    this.nextDue,
    this.remindDaysBefore = 0,
    this.assigneeId,
    this.archived = false,
  });

  Task copyWith({
    String? title,
    String? instructions,
    String? category,
    RecurrenceRule? rule,
    DateTime? startDate,
    DateTime? Function()? nextDue,
    int? remindDaysBefore,
    int? Function()? assigneeId,
    bool? archived,
  }) =>
      Task(
        id: id,
        uid: uid,
        title: title ?? this.title,
        instructions: instructions ?? this.instructions,
        category: category ?? this.category,
        rule: rule ?? this.rule,
        startDate: startDate ?? this.startDate,
        nextDue: nextDue != null ? nextDue() : this.nextDue,
        remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
        assigneeId: assigneeId != null ? assigneeId() : this.assigneeId,
        archived: archived ?? this.archived,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'uid': uid,
        'title': title,
        'instructions': instructions,
        'category': category,
        'rule': jsonEncode(rule.toJson()),
        'start_date': fmtDate(startDate),
        'next_due': nextDue == null ? null : fmtDate(nextDue!),
        'remind_days_before': remindDaysBefore,
        'assignee_id': assigneeId,
        'archived': archived ? 1 : 0,
      };

  factory Task.fromRow(Map<String, Object?> r) => Task(
        id: r['id'] as int,
        uid: r['uid'] as String,
        title: r['title'] as String,
        instructions: (r['instructions'] as String?) ?? '',
        category: (r['category'] as String?) ?? '',
        rule: RecurrenceRule.fromJson(
            jsonDecode(r['rule'] as String) as Map<String, Object?>),
        startDate: parseDate(r['start_date'] as String),
        nextDue: r['next_due'] == null ? null : parseDate(r['next_due'] as String),
        remindDaysBefore: (r['remind_days_before'] as int?) ?? 0,
        assigneeId: r['assignee_id'] as int?,
        archived: (r['archived'] as int? ?? 0) == 1,
      );
}

class Completion {
  final int? id;
  final String uid;
  final int taskId;
  final DateTime doneOn;

  /// The due date this completion satisfied.
  final DateTime? dueOn;
  final bool skipped;
  final String note;
  final int? personId;

  const Completion({
    this.id,
    required this.uid,
    required this.taskId,
    required this.doneOn,
    this.dueOn,
    this.skipped = false,
    this.note = '',
    this.personId,
  });

  Map<String, Object?> toRow() => {
        'id': id,
        'uid': uid,
        'task_id': taskId,
        'done_on': fmtDate(doneOn),
        'due_on': dueOn == null ? null : fmtDate(dueOn!),
        'skipped': skipped ? 1 : 0,
        'note': note,
        'person_id': personId,
      };

  factory Completion.fromRow(Map<String, Object?> r) => Completion(
        id: r['id'] as int,
        uid: r['uid'] as String,
        taskId: r['task_id'] as int,
        doneOn: parseDate(r['done_on'] as String),
        dueOn: r['due_on'] == null ? null : parseDate(r['due_on'] as String),
        skipped: (r['skipped'] as int? ?? 0) == 1,
        note: (r['note'] as String?) ?? '',
        personId: r['person_id'] as int?,
      );
}

class Room {
  final int? id;
  final String uid;
  final String name;

  /// Three-letter code used in item IDs, e.g. KIT.
  final String code;
  final int sort;

  const Room({this.id, required this.uid, required this.name, required this.code, this.sort = 0});

  Map<String, Object?> toRow() =>
      {'id': id, 'uid': uid, 'name': name, 'code': code, 'sort': sort};

  factory Room.fromRow(Map<String, Object?> r) => Room(
        id: r['id'] as int,
        uid: r['uid'] as String,
        name: r['name'] as String,
        code: r['code'] as String,
        sort: (r['sort'] as int?) ?? 0,
      );
}

class StorageLocation {
  final int? id;
  final String uid;
  final int roomId;
  final String name;

  /// Readable ID, e.g. KIT-L03.
  final String code;

  const StorageLocation(
      {this.id, required this.uid, required this.roomId, required this.name, required this.code});

  Map<String, Object?> toRow() =>
      {'id': id, 'uid': uid, 'room_id': roomId, 'name': name, 'code': code};

  factory StorageLocation.fromRow(Map<String, Object?> r) => StorageLocation(
        id: r['id'] as int,
        uid: r['uid'] as String,
        roomId: r['room_id'] as int,
        name: r['name'] as String,
        code: r['code'] as String,
      );
}

class Item {
  final int? id;
  final String uid;

  /// Readable ID, e.g. KIT-014. Assigned once and never changes.
  final String code;
  final String name;
  final int roomId;
  final int? locationId;
  final int quantity;
  final String notes;
  final String purchaseDate;
  final String price;
  final String warrantyEnd;

  const Item({
    this.id,
    required this.uid,
    required this.code,
    required this.name,
    required this.roomId,
    this.locationId,
    this.quantity = 1,
    this.notes = '',
    this.purchaseDate = '',
    this.price = '',
    this.warrantyEnd = '',
  });

  Map<String, Object?> toRow() => {
        'id': id,
        'uid': uid,
        'code': code,
        'name': name,
        'room_id': roomId,
        'location_id': locationId,
        'quantity': quantity,
        'notes': notes,
        'purchase_date': purchaseDate,
        'price': price,
        'warranty_end': warrantyEnd,
      };

  factory Item.fromRow(Map<String, Object?> r) => Item(
        id: r['id'] as int,
        uid: r['uid'] as String,
        code: r['code'] as String,
        name: r['name'] as String,
        roomId: r['room_id'] as int,
        locationId: r['location_id'] as int?,
        quantity: (r['quantity'] as int?) ?? 1,
        notes: (r['notes'] as String?) ?? '',
        purchaseDate: (r['purchase_date'] as String?) ?? '',
        price: (r['price'] as String?) ?? '',
        warrantyEnd: (r['warranty_end'] as String?) ?? '',
      );
}

const binderCategories = ['Recipes', 'Manuals', 'Warranties', 'How-to', 'Other'];

class BinderEntry {
  final int? id;
  final String uid;
  final String title;
  final String category;
  final String body;

  const BinderEntry(
      {this.id, required this.uid, required this.title, this.category = 'Recipes', this.body = ''});

  Map<String, Object?> toRow() =>
      {'id': id, 'uid': uid, 'title': title, 'category': category, 'body': body};

  factory BinderEntry.fromRow(Map<String, Object?> r) => BinderEntry(
        id: r['id'] as int,
        uid: r['uid'] as String,
        title: r['title'] as String,
        category: (r['category'] as String?) ?? 'Other',
        body: (r['body'] as String?) ?? '',
      );
}

/// A photo attached to an item, binder entry or task.
class Photo {
  final int? id;
  final String uid;
  final String ownerType; // 'item' | 'binder' | 'task'
  final int ownerId;

  /// File name inside the app's photos folder.
  final String file;

  const Photo(
      {this.id, required this.uid, required this.ownerType, required this.ownerId, required this.file});

  Map<String, Object?> toRow() =>
      {'id': id, 'uid': uid, 'owner_type': ownerType, 'owner_id': ownerId, 'file': file};

  factory Photo.fromRow(Map<String, Object?> r) => Photo(
        id: r['id'] as int,
        uid: r['uid'] as String,
        ownerType: r['owner_type'] as String,
        ownerId: r['owner_id'] as int,
        file: r['file'] as String,
      );
}
