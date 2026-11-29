import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:co2/ui_kit.dart';

import 'design/appearance.dart';
import 'design/co2_colors.dart';
import 'design/co2_theme.dart';
import 'design/layout_prefs.dart';
import 'design/performance_prefs.dart';
import 'home_screen.dart';
import 'i18n/i18n.dart';
import 'stability/crash_log.dart';
import 'paint/color_memory.dart';
import 'paint/grain_texture.dart';
import 'paint/lighting_shader.dart';
import 'cloud/cloud_prefs.dart';
import 'ai/ai_prefs.dart';
import 'paint/brush_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Appearance.load();
  I18n.load();
  ColorMemory.load();
  LayoutPrefs.load();
  PerformancePrefs.load();
  await BrushStore.load();
  await CloudPrefs.load();
  await AiPrefs.load();
  await GrainTexture.ensure();
  await LightingShader.load();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    CrashLog.record(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    CrashLog.record(error, stack);
    return true;
  };

  runApp(const Co2App());
}

class Co2App extends StatefulWidget {
  const Co2App({super.key});

  @override
  State<Co2App> createState() => _Co2AppState();
}

class _Co2AppState extends State<Co2App> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Appearance.mode,
        I18n.language,
        LayoutPrefs.mode,
      ]),
      builder: (context, _) {
        final platform =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final dark = Appearance.isDark(platform);
        C.variant = dark ? Co2Variant.dark : Co2Variant.light;
        _applySystemUi(dark);
        return MaterialApp(
          title: 'Canvas of Our Own',
          debugShowCheckedModeBanner: false,
          theme: buildCo2Theme(),
          home: const HomeScreen(),
        );
      },
    );
  }

  void _applySystemUi(bool dark) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: C.chrome,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
    ));
  }
}
