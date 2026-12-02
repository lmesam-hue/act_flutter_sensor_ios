import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Warm Earthy & Terracotta color tokens and iOS 26 Liquid Glass presets.
abstract final class AppTheme {
  static const Color terracottaLight = Color(0xFFB84A24);
  static const Color terracottaDark = Color(0xFFD46A3E);
  static const Color clayAccent = Color(0xFF9E6B43);

  static const Color sageLight = Color(0xFF4A704D);
  static const Color sageDark = Color(0xFF7AA874);

  static const Color rustDangerLight = Color(0xFFB83B2E);
  static const Color rustDangerDark = Color(0xFFE06454);

  static const Color sandCanvas = Color(0xFFF3EFE6);
  static const Color espressoCanvas = Color(0xFF14110E);

  static Color accent(bool isDark) =>
      isDark ? terracottaDark : terracottaLight;

  static Color gpsLive(bool isDark) => isDark ? sageDark : sageLight;

  static Color danger(bool isDark) =>
      isDark ? rustDangerDark : rustDangerLight;

  static Color primaryText(bool isDark) =>
      isDark ? const Color(0xFFF7F3EC) : const Color(0xFF1C1714);

  static Color secondaryText(bool isDark) =>
      isDark ? const Color(0xFFB8ACA0) : const Color(0xFF63564D);

  static LiquidGlassSettings glassSettings(bool isDark) {
    return LiquidGlassSettings(
      thickness: isDark ? 28 : 24,
      blur: isDark ? 18 : 14,
      refractiveIndex: 1.18,
      saturation: isDark ? 1.18 : 1.08,
      glassColor: isDark
          ? const Color(0xB3211B17)
          : const Color(0xBAFAF6F0),
      lightIntensity: isDark ? 0.52 : 0.72,
      ambientStrength: isDark ? 0.28 : 0.34,
    );
  }
}
