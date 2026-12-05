import 'package:butlers_book/app_state.dart';
import 'package:butlers_book/db.dart';
import 'package:butlers_book/main.dart';
import 'package:butlers_book/models.dart';
import 'package:butlers_book/recurrence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<AppState> makeState() async {
  sqfliteFfiInit();
  final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  final state = AppState(db);
  final today = dateOnly(DateTime.now());
  await db.saveTask(Task(
    uid: newUid(),
    title: 'Water the plants',
    rule: const RecurrenceRule(type: RepeatType.weekly),
    startDate: today,
    nextDue: today,
    instructions: 'Use the blue can.',
  ));
  await state.load();
  return state;
}

void main() {
  testWidgets('narrow screen: list, then detail page on tap', (tester) async {
    final state = await tester.runAsync(makeState);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ButlersBookApp(state: state!));
    await tester.pumpAndSettle();
    expect(find.text('Water the plants'), findsWidgets);
    await tester.tap(find.text('Water the plants').first);
    await tester.pumpAndSettle();
    expect(find.text('Use the blue can.'), findsOneWidget);
  });

  testWidgets('wide screen (open Fold): two panes', (tester) async {
    final state = await tester.runAsync(makeState);
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ButlersBookApp(state: state!));
    await tester.pumpAndSettle();
    expect(find.text('Select a task'), findsOneWidget);
    await tester.tap(find.text('Water the plants').first);
    await tester.pumpAndSettle();
    expect(find.text('Use the blue can.'), findsOneWidget);
    expect(find.text('Select a task'), findsNothing);
  });

  testWidgets('new task form opens and validates', (tester) async {
    final state = await tester.runAsync(makeState);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ButlersBookApp(state: state!));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Task'));
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Give the task a name'), findsOneWidget);
  });
}
