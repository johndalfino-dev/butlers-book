import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'db.dart';
import 'reminders.dart';
import 'photos.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Reminders.instance.init();
  await PhotoStore.init();
  final db = await AppDb.open();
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
