import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../tabs/camera_tab.dart';
import '../tabs/map_tab.dart';
import '../theme/app_theme.dart';

/// Root two-tab navigation shell using iOS 26 Liquid Glass [GlassScaffold]
/// and floating [GlassTabBar.bottom] with Warm Earthy accents.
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
    final accent = AppTheme.accent(effectiveDark);

    return GlassScaffold(
      edgeToEdge: true,
      edgeFade: false,
      extendBody: true,
      statusBarStyle:
          effectiveDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      backgroundColor:
          effectiveDark ? AppTheme.espressoCanvas : AppTheme.sandCanvas,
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
        selectedIconColor: accent,
        selectedLabelColor: accent,
        unselectedIconColor: effectiveDark
            ? const Color(0xFFDCD3C8)
            : const Color(0xFF4A3F38),
        unselectedLabelColor: AppTheme.secondaryText(effectiveDark),
        extraButton: isMapTab
            ? GlassTabBarExtraButton(
                icon: Icon(
                  _isFollowingUser
                      ? CupertinoIcons.location_fill
                      : CupertinoIcons.location,
                ),
                iconColor: _isFollowingUser
                    ? accent
                    : AppTheme.secondaryText(effectiveDark),
                label: 'Centrar GPS',
                onTap: () => _mapKey.currentState?.recenter(),
              )
            : null,
        tabs: [
          GlassTab(
            icon: const Icon(CupertinoIcons.map),
            activeIcon: const Icon(CupertinoIcons.map_fill),
            label: 'Mapa',
            glowColor: accent,
          ),
          GlassTab(
            icon: const Icon(CupertinoIcons.camera),
            activeIcon: const Icon(CupertinoIcons.camera_fill),
            label: 'Cámara',
            glowColor: accent,
          ),
        ],
      ),
    );
  }
}
