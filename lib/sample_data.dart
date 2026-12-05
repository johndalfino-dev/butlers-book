import 'db.dart';
import 'models.dart';
import 'recurrence.dart';

/// Example household data for the web preview, so every screen has
/// something to show. Never used on the phone.
Future<void> seedSampleData(AppDb db) async {
  if ((await db.tasks()).isNotEmpty) return;
  final today = dateOnly(DateTime.now());
  DateTime d(int days) => DateTime(today.year, today.month, today.day + days);

  final sam = await db.savePerson(Person(uid: newUid(), name: 'Sam', phone: '555-0142'));

  Future<void> task(String title, RecurrenceRule rule, DateTime due,
      {String category = '', String instructions = '', int? who}) async {
    await db.saveTask(Task(
      uid: newUid(),
      title: title,
      rule: rule,
      startDate: due,
      nextDue: due,
      category: category,
      instructions: instructions,
      assigneeId: who,
    ));
  }

  await task('Change furnace filter', const RecurrenceRule(type: RepeatType.monthly, interval: 3), d(4),
      category: 'HVAC',
      instructions: 'Filter is 16x25x1, MERV 11. Arrow on the filter points toward the furnace.');
  await task('Take out trash and recycling', const RecurrenceRule(type: RepeatType.weekly), d(2),
      category: 'Chores', who: sam);
  await task('Water the sun room plants', const RecurrenceRule(type: RepeatType.weekly), d(0),
      category: 'Plants');
  await task('Clean dishwasher filter', const RecurrenceRule(type: RepeatType.monthly), d(-3),
      category: 'Kitchen', instructions: 'Twist out the cylinder filter, rinse under hot water, scrub with a soft brush.');
  await task('Test smoke detectors', const RecurrenceRule(type: RepeatType.monthly, interval: 6), d(12),
      category: 'Safety');
  await task('Refill water softener salt',
      const RecurrenceRule(type: RepeatType.afterDone, interval: 6, afterUnit: AfterUnit.weeks), d(9),
      category: 'Plumbing', who: sam);
  await task('Tune the piano', const RecurrenceRule(type: RepeatType.yearly), d(40), category: 'Piano room');

  final rooms = await db.rooms();
  final kit = rooms.firstWhere((r) => r.code == 'KIT');
  final cra = rooms.firstWhere((r) => r.code == 'CRA');
  final pantry = await db.addLocation(kit, 'Pantry');
  final cabinet = await db.addLocation(cra, 'Supply cabinet');
  Future<void> item(String name, int roomId, String code, {int? loc, String notes = '', int qty = 1}) =>
      db.saveItem(Item(uid: newUid(), code: code, name: name, roomId: roomId, locationId: loc, notes: notes, quantity: qty));
  await item('Stand mixer', kit.id!, 'KIT-001', notes: 'Red, 5 qt bowl-lift. Attachments in the drawer below.');
  await item('Dutch oven', kit.id!, 'KIT-002', loc: pantry, notes: '7 qt enameled cast iron');
  await item('Spare furnace filters', kit.id!, 'KIT-003', loc: pantry, qty: 3, notes: '16x25x1 MERV 11');
  await item('Sewing machine', cra.id!, 'CRA-001', notes: 'Manual is in the Binder');
  await item('Fabric scissors', cra.id!, 'CRA-002', loc: cabinet);

  await db.saveBinder(BinderEntry(
    uid: newUid(),
    title: 'Apple crumble',
    category: 'Recipes',
    body: 'Ingredients\n- 6 apples, sliced\n- 1 cup oats\n- 3/4 cup brown sugar\n- 1/2 cup flour\n- 1/2 cup butter, cold\n- 1 tsp cinnamon\n\n'
        'Steps\n1. Heat oven to 350°F.\n2. Toss apples with half the cinnamon in a baking dish.\n'
        '3. Rub butter into oats, sugar, flour and the rest of the cinnamon.\n4. Scatter over apples and bake 40 minutes.',
  ));
  await db.saveBinder(BinderEntry(
    uid: newUid(),
    title: 'Sewing machine manual',
    category: 'Manuals',
    body: 'Threading diagram on page 12. Bobbin size: class 15.',
  ));
  await db.saveBinder(BinderEntry(
    uid: newUid(),
    title: 'Dishwasher warranty',
    category: 'Warranties',
    body: 'Parts and labor until March 2028. Keep the receipt photo here.',
  ));
}
