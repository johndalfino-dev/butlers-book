import 'package:butlers_book/db.dart';
import 'package:butlers_book/sample_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('preview sample data loads once', () async {
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    await seedSampleData(db);
    await seedSampleData(db);
    expect((await db.tasks()).length, 7);
    expect((await db.items()).length, 5);
    expect((await db.binder()).length, 3);
    await db.close();
  });
}
