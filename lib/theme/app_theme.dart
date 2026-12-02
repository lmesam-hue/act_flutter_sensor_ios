import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Semantic colors and Liquid Glass presets calibrated for iOS 26.
abstract final class AppTheme {
  static const Color iosBlue = Color(0xFF007AFF);
  static const Color sensorTeal = Color(0xFF0EA5A4);
  static const Color gpsLive = Color(0xFF30D158);
  static const Color dangerRed = Color(0xFFFF453A);

  static const Color mapLightCanvas = Color(0xFFEEF3F7);
  static const Color mapDarkCanvas = Color(0xFF0B1220);

  static LiquidGlassSettings glassSettings(bool isDark) {
    return LiquidGlassSettings(
      thickness: isDark ? 28 : 24,
      blur: isDark ? 18 : 14,
      refractiveIndex: 1.18,
      saturation: isDark ? 1.25 : 1.15,
      glassColor: isDark
          ? const Color(0x9E182030)
          : const Color(0xA6FFFFFF),
      lightIntensity: isDark ? 0.55 : 0.75,
      ambientStrength: isDark ? 0.28 : 0.35,
    );
  }

  static Color primaryText(bool isDark) =>
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

  static Color secondaryText(bool isDark) =>
      isDark ? const Color(0xFFB0BED0) : const Color(0xFF475569);

  static BoxDecoration glassBorderFallback(bool isDark, double radius) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark
            ? const Color(0x3DFFFFFF)
            : const Color(0xC7FFFFFF),
        width: 1,
      ),
    );
  }
}
