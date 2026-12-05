import 'package:butlers_book/app_state.dart';
import 'package:butlers_book/db.dart';
import 'package:butlers_book/main.dart';
import 'package:butlers_book/models.dart';
import 'package:butlers_book/search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('starter rooms, item codes and location codes', () async {
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final rooms = await db.rooms();
    expect(rooms.map((r) => r.code).take(3), ['KIT', 'DIN', 'SUN']);
    expect(rooms.length, 10);
    final kit = rooms.first;
    expect(await db.nextItemCode(kit), 'KIT-001');
    await db.saveItem(Item(uid: newUid(), code: 'KIT-001', name: 'Stand mixer', roomId: kit.id!));
    await db.saveItem(Item(uid: newUid(), code: 'KIT-002', name: 'Toaster', roomId: kit.id!));
    expect(await db.nextItemCode(kit), 'KIT-003');
    expect(await db.nextItemCode(rooms[1]), 'DIN-001');
    final locId = await db.addLocation(kit, 'Pantry');
    expect((await db.locations()).singleWhere((l) => l.id == locId).code, 'KIT-L01');
    await db.close();
  });

  test('upgrading a version 1 database adds inventory tables and rooms', () async {
    final path = '${(await databaseFactoryFfi.getDatabasesPath())}/upgrade_test.db';
    await databaseFactoryFfi.deleteDatabase(path);
    final v1 = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) => db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)')));
    await v1.close();
    final db = await AppDb.open(factory: databaseFactoryFfi, path: path);
    expect((await db.rooms()).length, 10);
    await db.close();
    await databaseFactoryFfi.deleteDatabase(path);
  });

  test('search finds items by room, binder by body text', () async {
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final s = AppState(db);
    final kit = (await db.rooms()).first;
    await db.saveItem(Item(uid: newUid(), code: 'KIT-001', name: 'Stand mixer', roomId: kit.id!, notes: 'KitchenAid red'));
    await db.saveBinder(BinderEntry(uid: newUid(), title: 'Apple pie', body: 'Ingredients\n2 cups flour'));
    await s.load();
    expect(search(s, 'kitchen mixer').items.single.code, 'KIT-001');
    expect(search(s, 'red').items, hasLength(1));
    expect(search(s, 'FLOUR').binder.single.title, 'Apple pie');
    expect(search(s, 'flour mixer').isEmpty, isTrue);
    await db.close();
  });

  testWidgets('bottom bar switches to Inventory and shows rooms', (tester) async {
    final state = await tester.runAsync(() async {
      final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      final s = AppState(db);
      await s.load();
      return s;
    });
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ButlersBookApp(state: state!));
    await tester.pumpAndSettle();
    expect(find.text('This Month'), findsWidgets);
    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();
    expect(find.text('Piano room'), findsOneWidget);
    expect(find.text('Snap item'), findsOneWidget);
    await tester.tap(find.text('Binder'));
    await tester.pumpAndSettle();
    expect(find.text('Snap page'), findsOneWidget);
  });
}

