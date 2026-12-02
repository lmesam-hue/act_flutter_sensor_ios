import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_theme.dart';

enum _GpsUiState { searching, active, warning }

/// Real-time OpenStreetMap + GPS tracking tab styled with Warm Earthy iOS 26
/// Liquid Glass aesthetics. Always displays the interactive map immediately
/// while acquiring or streaming live GPS coordinates.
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
  static const LatLng _defaultCenter = LatLng(6.244203, -75.581212);

  final MapController _mapController = MapController();
  final List<Timer> _pendingTimers = [];
  StreamSubscription<Position>? _positionStream;

  LatLng? _currentPosition;
  double? _accuracyMeters;
  _GpsUiState _gpsState = _GpsUiState.searching;
  String _statusTitle = 'Buscando señal GPS...';
  String _statusSubtitle = 'Puedes mover el mapa mientras conecta';
  bool _needsSettingsRedirect = false;
  bool _followUser = true;
  bool _mapReady = false;

  Future<T> _cancellableTimeout<T>(
    Future<T> future,
    Duration duration,
    T Function() onTimeout,
  ) {
    final completer = Completer<T>();
    final timer = Timer(duration, () {
      if (!completer.isCompleted) {
        completer.complete(onTimeout());
      }
    });
    _pendingTimers.add(timer);
    future.then((value) {
      timer.cancel();
      if (!completer.isCompleted) completer.complete(value);
    }).catchError((Object error, StackTrace stack) {
      timer.cancel();
      if (!completer.isCompleted) completer.completeError(error, stack);
    });
    return completer.future;
  }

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
    if (_currentPosition != null && _mapReady) {
      _mapController.move(_currentPosition!, 17.0);
    } else {
      _initLocationTracking();
    }
  }

  void _applyPosition(Position pos, {required bool isLive}) {
    if (!mounted) return;
    final nextLatLng = LatLng(pos.latitude, pos.longitude);
    setState(() {
      _currentPosition = nextLatLng;
      _accuracyMeters = pos.accuracy;
      if (isLive) {
        _gpsState = _GpsUiState.active;
        _needsSettingsRedirect = false;
        _statusTitle = 'GPS EN VIVO · ±${pos.accuracy.round()} m';
        _statusSubtitle =
            '${nextLatLng.latitude.toStringAsFixed(6)}, ${nextLatLng.longitude.toStringAsFixed(6)}';
      }
    });
    widget.onLocationChanged?.call(nextLatLng);

    if (_followUser && _mapReady) {
      _mapController.move(nextLatLng, 17.0);
    }
  }

  Future<void> _initLocationTracking() async {
    setState(() {
      _gpsState = _currentPosition == null
          ? _GpsUiState.searching
          : _GpsUiState.active;
      _needsSettingsRedirect = false;
      if (_currentPosition == null) {
        _statusTitle = 'Buscando señal GPS...';
        _statusSubtitle = 'Verificando permisos de ubicación';
      }
    });

    try {
      final serviceEnabled = await _cancellableTimeout<bool>(
        Geolocator.isLocationServiceEnabled(),
        const Duration(seconds: 4),
        () => true,
      );
      if (!mounted) return;
      if (!serviceEnabled) {
        setState(() {
          _gpsState = _GpsUiState.warning;
          _needsSettingsRedirect = true;
          _statusTitle = 'Ubicación desactivada';
          _statusSubtitle = 'Activa la ubicación en Ajustes';
        });
        return;
      }

      var permission = await _cancellableTimeout<LocationPermission>(
        Geolocator.checkPermission(),
        const Duration(seconds: 4),
        () => LocationPermission.denied,
      );
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await _cancellableTimeout<LocationPermission>(
          Geolocator.requestPermission(),
          const Duration(seconds: 12),
          () => LocationPermission.denied,
        );
        if (!mounted) return;
        if (permission == LocationPermission.denied) {
          setState(() {
            _gpsState = _GpsUiState.warning;
            _statusTitle = 'Permiso de ubicación pendiente';
            _statusSubtitle = 'Toca Reintentar para conceder GPS';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _gpsState = _GpsUiState.warning;
          _needsSettingsRedirect = true;
          _statusTitle = 'Ubicación bloqueada';
          _statusSubtitle = kIsWeb
              ? 'Permite la ubicación en el ícono junto a la URL'
              : 'Habilítala desde Ajustes de iOS';
        });
        return;
      }

      if (!mounted) return;
      if (_currentPosition == null) {
        setState(() => _statusSubtitle = 'Obteniendo coordenadas GPS...');
      }

      // Fast cached position on iOS/Android so the map jumps near the user right away.
      if (!kIsWeb) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null && _currentPosition == null) {
            _applyPosition(lastKnown, isLive: false);
            if (mounted) {
              setState(() {
                _statusTitle = 'Última ubicación · refinando GPS';
                _statusSubtitle =
                    '${lastKnown.latitude.toStringAsFixed(6)}, ${lastKnown.longitude.toStringAsFixed(6)}';
              });
            }
          }
        } catch (_) {}
      }

      // Attempt quick initial fix without hanging forever if indoors/web.
      try {
        final initialPos = await _cancellableTimeout<Position?>(
          Geolocator.getCurrentPosition(
            locationSettings: LocationSettings(
              accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
              timeLimit: const Duration(seconds: 8),
            ),
          ),
          const Duration(seconds: 9),
          () => null,
        );
        if (initialPos != null) {
          _applyPosition(initialPos, isLive: true);
        } else if (mounted && _currentPosition == null) {
          setState(() {
            _gpsState = _GpsUiState.warning;
            _statusTitle = 'Señal GPS lenta';
            _statusSubtitle = kIsWeb
                ? 'Activa Ubicación en Windows/navegador'
                : 'Esperando señal GPS en segundo plano...';
          });
        }
      } catch (e) {
        if (mounted && _currentPosition == null) {
          setState(() {
            _gpsState = _GpsUiState.warning;
            _statusTitle = 'Sin señal GPS aún';
            _statusSubtitle = 'Toca Reintentar o revisa ubicación';
          });
        }
        debugPrint('Error en posición inicial: $e');
      }

      // Start continuous real-time GPS tracking even if initial fix timed out.
      final streamSettings = LocationSettings(
        accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
        distanceFilter: kIsWeb ? 0 : 2,
      );

      await _positionStream?.cancel();
      _positionStream =
          Geolocator.getPositionStream(locationSettings: streamSettings).listen(
        (Position position) => _applyPosition(position, isLive: true),
        onError: (Object e) {
          debugPrint('Error en stream GPS: $e');
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gpsState = _GpsUiState.warning;
        _statusTitle = 'GPS no disponible';
        _statusSubtitle = 'Toca Reintentar para volver a intentar';
      });
      debugPrint('Error iniciando geolocalización: $e');
    }
  }

  @override
  void dispose() {
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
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
    final accent = AppTheme.accent(isDark);
    final gpsLive = AppTheme.gpsLive(isDark);

    final initialCenter = _currentPosition ?? _defaultCenter;
    final initialZoom = _currentPosition != null ? 17.0 : 14.5;

    final accuracySuffix = _accuracyMeters != null
        ? '±${_accuracyMeters!.round()} m'
        : 'Conectando';
    final displayTitle = _gpsState == _GpsUiState.active && _currentPosition != null
        ? 'GPS EN VIVO · $accuracySuffix'
        : _statusTitle;
    final displaySubtitle = _currentPosition != null && _gpsState == _GpsUiState.active
        ? '${_currentPosition!.latitude.toStringAsFixed(6)}, '
            '${_currentPosition!.longitude.toStringAsFixed(6)}'
        : _statusSubtitle;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: isDark ? AppTheme.espressoCanvas : AppTheme.sandCanvas,
          child: ColorFiltered(
            colorFilter: isDark
                ? const ColorFilter.mode(Color(0x16B87B4B), BlendMode.screen)
                : const ColorFilter.mode(
                    Color(0x14D8B98E),
                    BlendMode.multiply,
                  ),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: initialZoom,
                onMapReady: () {
                  _mapReady = true;
                  if (_currentPosition != null && _followUser) {
                    _mapController.move(_currentPosition!, 17.0);
                  }
                },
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
                  fallbackUrl:
                      'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.gabrielmesa.actfluttersensor',
                  tileProvider: NetworkTileProvider(silenceExceptions: true),
                  tileBuilder: isDark ? darkModeTileBuilder : null,
                ),
                if (_currentPosition != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _currentPosition!,
                        width: 68,
                        height: 68,
                        child: _EarthLocationBeacon(accentColor: accent),
                      ),
                    ],
                  ),
              ],
            ),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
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
                                    color: accent.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: _gpsState == _GpsUiState.searching
                                      ? Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: CupertinoActivityIndicator(
                                            radius: 8,
                                            color: accent,
                                          ),
                                        )
                                      : Icon(
                                          _gpsState == _GpsUiState.warning
                                              ? CupertinoIcons.location_slash_fill
                                              : CupertinoIcons.location_fill,
                                          size: 17,
                                          color: accent,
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
                                            decoration: BoxDecoration(
                                              color: _gpsState == _GpsUiState.active
                                                  ? gpsLive
                                                  : accent,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              displayTitle,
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
                                        displaySubtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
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
                    if (_gpsState == _GpsUiState.warning) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (_needsSettingsRedirect && !kIsWeb) ...[
                            GlassButton.custom(
                              height: 40,
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 20,
                              ),
                              style: GlassButtonStyle.filled,
                              label: 'Ajustes',
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Geolocator.openAppSettings();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  'Ajustes',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          GlassButton.custom(
                            height: 40,
                            shape: const LiquidRoundedSuperellipse(
                              borderRadius: 20,
                            ),
                            style: GlassButtonStyle.prominent,
                            tintColor: accent,
                            label: 'Reintentar GPS',
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _initLocationTracking();
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                'Reintentar GPS',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _EarthLocationBeacon extends StatelessWidget {
  const _EarthLocationBeacon({required this.accentColor});

  final Color accentColor;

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
            color: accentColor.withValues(alpha: 0.18),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.38),
              width: 1.5,
            ),
          ),
        ),
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accentColor,
            border: Border.all(
              color: const Color(0xFFFAF6F0),
              width: 3.5,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.42),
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
