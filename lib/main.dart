import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app_state.dart';
import 'db.dart';
import 'reminders.dart';
import 'sample_data.dart';
import 'photos.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Reminders.instance.init();
  await PhotoStore.init();
  final AppDb db;
  if (kIsWeb) {
    // Browser preview: sample data in an in-browser database.
    db = await AppDb.open(factory: databaseFactoryFfiWebNoWebWorker, path: 'butlers_book_preview.db');
    await seedSampleData(db);
  } else {
    db = await AppDb.open();
  }
  final state = AppState(db);
  await state.load();
  runApp(ButlersBookApp(state: state));
}

class ButlersBookApp extends StatelessWidget {
  const ButlersBookApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3B5B4A);
    return MaterialApp(
      title: "Butler's Book",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, surface: const Color(0xFFFBFAF5)),
      ),
      darkTheme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
      ),
      home: Shell(state: state),
    );
  }
}
