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

class SensorGlassApp extends StatelessWidget {
  const SensorGlassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      title: 'Sensor Glass',
      theme: CupertinoThemeData(
        primaryColor: AppTheme.accent(false),
        scaffoldBackgroundColor: AppTheme.sandCanvas,
      ),
      builder: (context, child) {
        final brightness = MediaQuery.platformBrightnessOf(context);
        final isDark = brightness == Brightness.dark;
        return CupertinoTheme(
          data: CupertinoThemeData(
            brightness: brightness,
            primaryColor: AppTheme.accent(isDark),
            scaffoldBackgroundColor:
                isDark ? AppTheme.espressoCanvas : AppTheme.sandCanvas,
          ),
          child: GlassTheme(
            data: GlassThemeData.ios26(brightness: brightness),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const HomeScreen(),
    );
  }
}
