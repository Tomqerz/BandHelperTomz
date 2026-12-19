import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'engine.dart';
import 'screens/home_screen.dart';
import 'storage.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final lib = Library();
  await lib.load();
  final engine = StageEngine(lib);
  await engine.init();
  runApp(BandHelperApp(scope: AppScope(lib, engine)));
}

class BandHelperApp extends StatelessWidget {
  const BandHelperApp({super.key, required this.scope});
  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BandHelperTomz',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomeScreen(scope: scope),
    );
  }
}
