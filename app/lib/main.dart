import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design/co2_colors.dart';
import 'design/co2_theme.dart';
import 'paint/paint_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.panel,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: Colors.transparent,
  ));
  runApp(const Co2App());
}

class Co2App extends StatelessWidget {
  const Co2App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Canvas of Our Own',
      debugShowCheckedModeBanner: false,
      theme: buildCo2Theme(),
      home: const PaintScreen(),
    );
  }
}
