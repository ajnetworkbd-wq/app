import 'package:flutter/material.dart';
import 'screens.dart';
import 'state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(AjApp(state));
}

class AjApp extends StatelessWidget {
  final AppState state;
  const AjApp(this.state, {super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AJ Network',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        darkTheme: ThemeData(colorSchemeSeed: Colors.indigo, brightness: Brightness.dark, useMaterial3: true),
        home: HomeShell(state),
      );
}
