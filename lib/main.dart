import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);

  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: true,
      respectSystemAccessibility: true,
      child: const SensorGlassApp(),
    ),
  );
}

class SensorGlassApp extends StatefulWidget {
  const SensorGlassApp({super.key});

  @override
  State<SensorGlassApp> createState() => _SensorGlassAppState();
}

class _SensorGlassAppState extends State<SensorGlassApp> {
  Brightness? _brightnessOverride;

  void _toggleTheme(Brightness currentBrightness) {
    setState(() {
      _brightnessOverride = currentBrightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = _brightnessOverride ?? platformBrightness;
    final isDark = effectiveBrightness == Brightness.dark;

    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      title: 'Sensor Glass',
      theme: CupertinoThemeData(
        brightness: effectiveBrightness,
        primaryColor: AppTheme.iosBlue,
        scaffoldBackgroundColor: isDark
            ? AppTheme.mapDarkCanvas
            : AppTheme.mapLightCanvas,
      ),
      builder: (context, child) => GlassTheme(
        data: GlassThemeData.ios26(brightness: effectiveBrightness),
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomeScreen(
        isDark: isDark,
        onToggleTheme: () => _toggleTheme(effectiveBrightness),
      ),
    );
  }
}
