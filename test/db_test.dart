import 'package:butlers_book/db.dart';
import 'package:butlers_book/models.dart';
import 'package:butlers_book/recurrence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('create task, complete it, history recorded', () async {
    final db = await AppDb.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final pid = await db.savePerson(
        Person(uid: newUid(), name: 'Sam', phone: '555-0100'));
    final id = await db.saveTask(Task(
      uid: newUid(),
      title: 'Change furnace filter',
      rule: const RecurrenceRule(type: RepeatType.monthly, interval: 3),
      startDate: DateTime(2026, 12, 1),
      nextDue: DateTime(2026, 12, 1),
      assigneeId: pid,
    ));
    final task = (await db.task(id))!;
    final after = await db.complete(task, doneOn: DateTime(2026, 12, 2));
    expect(after.nextDue, DateTime(2027, 3, 1));
    expect((await db.task(id))!.nextDue, DateTime(2027, 3, 1));
    final hist = await db.completions(id);
    expect(hist.single.doneOn, DateTime(2026, 12, 2));
    expect(hist.single.personId, pid);

    await db.deletePerson(pid);
    expect((await db.task(id))!.assigneeId, isNull);
    await db.close();
  });
}
