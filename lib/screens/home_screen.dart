import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../tabs/camera_tab.dart';
import '../tabs/map_tab.dart';
import '../theme/app_theme.dart';

/// Root two-tab navigation shell using iOS 26 Liquid Glass [GlassScaffold]
/// and floating [GlassTabBar.bottom].
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
  });

  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<MapTabState> _mapKey = GlobalKey<MapTabState>();
  final GlobalKey<CameraTabState> _cameraKey = GlobalKey<CameraTabState>();

  int _selectedIndex = 0;
  LatLng? _latestCoords;
  bool _isFollowingUser = true;

  @override
  Widget build(BuildContext context) {
    final isMapTab = _selectedIndex == 0;
    final effectiveDark = isMapTab ? widget.isDark : true;
    final glassSettings = AppTheme.glassSettings(effectiveDark);

    return GlassScaffold(
      edgeToEdge: true,
      edgeFade: false,
      extendBody: true,
      statusBarStyle:
          effectiveDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      backgroundColor: effectiveDark
          ? AppTheme.mapDarkCanvas
          : AppTheme.mapLightCanvas,
      settings: glassSettings,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          MapTab(
            key: _mapKey,
            isDark: widget.isDark,
            onToggleTheme: widget.onToggleTheme,
            onLocationChanged: (coords) => _latestCoords = coords,
            onFollowChanged: (follow) {
              if (mounted) {
                setState(() => _isFollowingUser = follow);
              }
            },
          ),
          CameraTab(
            key: _cameraKey,
            currentCoordinates: () =>
                _mapKey.currentState?.currentPosition ?? _latestCoords,
          ),
        ],
      ),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: _selectedIndex,
        onTabSelected: (index) {
          HapticFeedback.selectionClick();
          setState(() => _selectedIndex = index);
        },
        settings: glassSettings,
        indicatorPinchStrength: 0.4,
        selectedIconColor: AppTheme.iosBlue,
        selectedLabelColor: AppTheme.iosBlue,
        unselectedIconColor: effectiveDark
            ? const Color(0xFFDCE4F0)
            : const Color(0xFF334155),
        unselectedLabelColor: effectiveDark
            ? const Color(0xFFB0BED0)
            : const Color(0xFF475569),
        extraButton: isMapTab
            ? GlassTabBarExtraButton(
                icon: Icon(
                  _isFollowingUser
                      ? CupertinoIcons.location_fill
                      : CupertinoIcons.location,
                ),
                iconColor: _isFollowingUser
                    ? AppTheme.iosBlue
                    : AppTheme.secondaryText(effectiveDark),
                label: 'Centrar GPS',
                onTap: () => _mapKey.currentState?.recenter(),
              )
            : null,
        tabs: const [
          GlassTab(
            icon: Icon(CupertinoIcons.map),
            activeIcon: Icon(CupertinoIcons.map_fill),
            label: 'Mapa',
            glowColor: AppTheme.iosBlue,
          ),
          GlassTab(
            icon: Icon(CupertinoIcons.camera),
            activeIcon: Icon(CupertinoIcons.camera_fill),
            label: 'Cámara',
            glowColor: AppTheme.iosBlue,
          ),
        ],
      ),
    );
  }
}
