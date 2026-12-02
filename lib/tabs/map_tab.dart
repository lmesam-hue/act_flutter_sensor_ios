import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_theme.dart';

/// Real-time OpenStreetMap + GPS tracking tab styled for iOS 26 Liquid Glass.
class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    this.onLocationChanged,
    this.onFollowChanged,
  });

  final bool isDark;
  final VoidCallback onToggleTheme;
  final ValueChanged<LatLng?>? onLocationChanged;
  final ValueChanged<bool>? onFollowChanged;

  @override
  State<MapTab> createState() => MapTabState();
}

class MapTabState extends State<MapTab> {
  final MapController _mapController = MapController();
  StreamSubscription<Position>? _positionStream;

  LatLng? _currentPosition;
  double? _accuracyMeters;
  String _statusMessage = 'Iniciando ubicación...';
  bool _isLoading = true;
  bool _needsSettingsRedirect = false;
  bool _followUser = true;

  LatLng? get currentPosition => _currentPosition;
  bool get followUser => _followUser;

  @override
  void initState() {
    super.initState();
    _initLocationTracking();
  }

  /// Recenters the map on the user's live GPS location and re-enables tracking.
  void recenter() {
    HapticFeedback.mediumImpact();
    setState(() => _followUser = true);
    widget.onFollowChanged?.call(true);
    if (_currentPosition != null) {
      _mapController.move(_currentPosition!, 17.0);
    } else {
      _initLocationTracking();
    }
  }

  Future<void> _initLocationTracking() async {
    setState(() {
      _isLoading = true;
      _needsSettingsRedirect = false;
      _statusMessage = 'Verificando permisos de ubicación...';
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _needsSettingsRedirect = true;
          _statusMessage =
              'Los servicios de ubicación están desactivados en el dispositivo.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _statusMessage =
                'Permiso de ubicación denegado. Concédelo para mostrar el mapa en vivo.';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _needsSettingsRedirect = true;
          _statusMessage =
              'Permiso de ubicación bloqueado. Actívalo desde Ajustes de iOS.';
        });
        return;
      }

      if (!mounted) return;
      setState(() => _statusMessage = 'Obteniendo coordenadas GPS...');

      final initialPos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        ),
      );

      if (!mounted) return;
      final initialLatLng = LatLng(initialPos.latitude, initialPos.longitude);
      setState(() {
        _isLoading = false;
        _currentPosition = initialLatLng;
        _accuracyMeters = initialPos.accuracy;
      });
      widget.onLocationChanged?.call(initialLatLng);

      final streamSettings = LocationSettings(
        accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
        distanceFilter: kIsWeb ? 0 : 2,
      );

      await _positionStream?.cancel();
      _positionStream =
          Geolocator.getPositionStream(locationSettings: streamSettings).listen(
        (Position position) {
          if (!mounted) return;
          final nextLatLng = LatLng(position.latitude, position.longitude);
          setState(() {
            _currentPosition = nextLatLng;
            _accuracyMeters = position.accuracy;
          });
          widget.onLocationChanged?.call(nextLatLng);

          if (_followUser) {
            _mapController.move(nextLatLng, 17.0);
          }
        },
        onError: (Object e) {
          debugPrint('Error en stream GPS: $e');
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _statusMessage = 'No se pudo obtener la ubicación ($e).';
      });
    }
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final glassSettings = AppTheme.glassSettings(isDark);
    final primaryText = AppTheme.primaryText(isDark);
    final secondaryText = AppTheme.secondaryText(isDark);

    if (_currentPosition == null) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF0A1424), Color(0xFF060B14)]
                : const [Color(0xFFE7F0F8), Color(0xFFF6FAFD)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: AdaptiveLiquidGlassLayer(
                settings: glassSettings,
                child: GlassContainer.card(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 30),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: GlassProgressIndicator.circular(
                            size: 36,
                            strokeWidth: 3,
                            color: AppTheme.iosBlue,
                          ),
                        )
                      else
                        Container(
                          width: 56,
                          height: 56,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppTheme.iosBlue.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.location_slash_fill,
                            size: 26,
                            color: AppTheme.iosBlue,
                          ),
                        ),
                      Text(
                        _isLoading ? 'Localizando...' : 'Ubicación requerida',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          if (_needsSettingsRedirect && !kIsWeb)
                            GlassButton.custom(
                              height: 46,
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 23,
                              ),
                              style: GlassButtonStyle.filled,
                              label: 'Abrir Ajustes',
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Geolocator.openAppSettings();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                child: Text(
                                  'Abrir Ajustes',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                              ),
                            ),
                          GlassButton.custom(
                            height: 46,
                            shape: const LiquidRoundedSuperellipse(
                              borderRadius: 23,
                            ),
                            style: GlassButtonStyle.prominent,
                            tintColor: AppTheme.iosBlue,
                            label: 'Reintentar',
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _initLocationTracking();
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 22),
                              child: Text(
                                'Reintentar',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final accuracyText = _accuracyMeters != null
        ? '±${_accuracyMeters!.round()} m'
        : 'Alta precisión';

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: isDark ? AppTheme.mapDarkCanvas : AppTheme.mapLightCanvas,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentPosition!,
              initialZoom: 17.0,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture && _followUser) {
                  setState(() => _followUser = false);
                  widget.onFollowChanged?.call(false);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.gabrielmesa.actfluttersensor',
                tileBuilder: isDark ? darkModeTileBuilder : null,
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _currentPosition!,
                    width: 68,
                    height: 68,
                    child: const _IosLocationBeacon(),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 16,
          right: 16,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AdaptiveLiquidGlassLayer(
                settings: glassSettings,
                child: Row(
                  children: [
                    Expanded(
                      child: GlassContainer(
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 28,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppTheme.sensorTeal.withValues(
                                  alpha: 0.18,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                CupertinoIcons.location_fill,
                                size: 17,
                                color: isDark
                                    ? const Color(0xFF2DD4BF)
                                    : const Color(0xFF0F766E),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: AppTheme.gpsLive,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'GPS EN VIVO · $accuracyText',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.2,
                                            color: secondaryText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_currentPosition!.latitude.toStringAsFixed(6)}, '
                                    '${_currentPosition!.longitude.toStringAsFixed(6)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: primaryText,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GlassIconButton(
                      icon: Icon(
                        isDark
                            ? CupertinoIcons.sun_max_fill
                            : CupertinoIcons.moon_stars_fill,
                        color: primaryText,
                      ),
                      size: 52,
                      iconSize: 21,
                      semanticLabel: isDark
                          ? 'Cambiar a mapa claro'
                          : 'Cambiar a mapa oscuro',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        widget.onToggleTheme();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IosLocationBeacon extends StatelessWidget {
  const _IosLocationBeacon();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.iosBlue.withValues(alpha: 0.16),
            border: Border.all(
              color: AppTheme.iosBlue.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
        ),
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.iosBlue,
            border: Border.all(
              color: CupertinoColors.white,
              width: 3.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.iosBlue.withValues(alpha: 0.45),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
