import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_theme.dart';
import '../widgets/photo_preview_sheet.dart';

/// Edge-to-edge camera viewfinder tab with iOS 26 Liquid Glass controls,
/// zoom lens presets, camera switching, and quick photo preview modal.
class CameraTab extends StatefulWidget {
  const CameraTab({
    super.key,
    required this.currentCoordinates,
  });

  final LatLng? Function() currentCoordinates;

  @override
  State<CameraTab> createState() => CameraTabState();
}

class CameraTabState extends State<CameraTab> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;

  bool _isCameraInitialized = false;
  bool _isInitializing = false;
  bool _isCapturing = false;
  bool _permissionDenied = false;
  String _statusMessage = 'Presiona el botón para activar la cámara';

  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  List<double> _zoomPresets = const [];

  Uint8List? _lastPhotoBytes;
  String? _lastPhotoPath;
  String _lastPhotoCameraLabel = 'Cámara';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      controller.dispose();
      if (mounted) {
        setState(() {
          _controller = null;
          _isCameraInitialized = false;
        });
      }
    } else if (state == AppLifecycleState.resumed && !_isInitializing) {
      _initCameraController(_selectedCameraIndex);
    }
  }

  String get _activeCameraLabel {
    if (_cameras.isEmpty || _selectedCameraIndex >= _cameras.length) {
      return 'Cámara';
    }
    final cam = _cameras[_selectedCameraIndex];
    return switch (cam.lensDirection) {
      CameraLensDirection.front => 'Cámara Frontal',
      CameraLensDirection.back => 'Cámara Trasera',
      CameraLensDirection.external => 'Cámara Externa',
    };
  }

  Future<void> _initCameraController(int cameraIndex) async {
    if (_cameras.isEmpty) return;

    final previousController = _controller;
    setState(() {
      _isInitializing = true;
      _isCameraInitialized = false;
      _permissionDenied = false;
      _controller = null;
      _statusMessage = 'Iniciando óptica...';
    });
    await previousController?.dispose();

    final newController = CameraController(
      _cameras[cameraIndex],
      kIsWeb ? ResolutionPreset.medium : ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await newController.initialize();
      double minZ = 1.0;
      double maxZ = 1.0;
      try {
        minZ = await newController.getMinZoomLevel();
        maxZ = await newController.getMaxZoomLevel();
      } catch (_) {
        minZ = 1.0;
        maxZ = 1.0;
      }

      if (!mounted) {
        await newController.dispose();
        return;
      }

      final presets = <double>[
        if (minZ <= 0.55) 0.5,
        1.0,
        if (maxZ >= 2.0) 2.0,
      ];

      setState(() {
        _controller = newController;
        _selectedCameraIndex = cameraIndex;
        _isCameraInitialized = true;
        _isInitializing = false;
        _minZoom = minZ;
        _maxZoom = maxZ;
        _currentZoom = 1.0.clamp(minZ, maxZ);
        _zoomPresets = presets.length > 1 ? presets : const [];
      });
    } on CameraException catch (e) {
      await newController.dispose();
      if (!mounted) return;
      final isDenied = e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt' ||
          e.code == 'cameraPermission';
      setState(() {
        _isInitializing = false;
        _permissionDenied = isDenied;
        _statusMessage = isDenied
            ? 'Permiso de cámara denegado. Actívalo en Ajustes de iOS.'
            : 'No se pudo iniciar la cámara: ${e.description ?? e.code}';
      });
    } catch (e) {
      await newController.dispose();
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _statusMessage = 'Error al iniciar la cámara: $e';
      });
    }
  }

  Future<void> _startCamera() async {
    HapticFeedback.selectionClick();
    setState(() {
      _isInitializing = true;
      _permissionDenied = false;
      _statusMessage = 'Detectando cámaras...';
    });
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _statusMessage = 'No se encontraron cámaras en este dispositivo.';
        });
        return;
      }

      // Prefer back camera initially when available
      final backIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      final targetIdx = backIdx >= 0 ? backIdx : 0;
      await _initCameraController(targetIdx);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _statusMessage = 'Error al obtener cámaras: $e';
      });
    }
  }

  Future<void> _switchCamera() async {
    HapticFeedback.mediumImpact();
    if (_cameras.length < 2) {
      GlassToast.show(
        context,
        message: 'Solo hay una cámara disponible en este dispositivo',
        type: GlassToastType.info,
      );
      return;
    }

    final currentDirection = _cameras[_selectedCameraIndex].lensDirection;
    final oppositeIdx = _cameras.indexWhere(
      (c) => c.lensDirection != currentDirection,
    );
    final nextIndex = oppositeIdx >= 0
        ? oppositeIdx
        : (_selectedCameraIndex + 1) % _cameras.length;

    await _initCameraController(nextIndex);
  }

  Future<void> _stopCamera() async {
    HapticFeedback.selectionClick();
    await _controller?.dispose();
    if (!mounted) return;
    setState(() {
      _controller = null;
      _isCameraInitialized = false;
      _statusMessage = 'Cámara apagada';
    });
  }

  Future<void> _setZoom(double zoom) async {
    final controller = _controller;
    if (controller == null || !_isCameraInitialized) return;
    final clamped = zoom.clamp(_minZoom, _maxZoom);
    HapticFeedback.selectionClick();
    try {
      await controller.setZoomLevel(clamped);
      if (mounted) {
        setState(() => _currentZoom = clamped);
      }
    } catch (e) {
      debugPrint('Zoom no soportado: $e');
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null || !_isCameraInitialized || _isCapturing) return;

    HapticFeedback.heavyImpact();
    setState(() => _isCapturing = true);
    try {
      final image = await controller.takePicture();
      final bytes = await image.readAsBytes();
      final label = _activeCameraLabel;

      if (!mounted) return;
      setState(() {
        _lastPhotoBytes = bytes;
        _lastPhotoPath = image.path;
        _lastPhotoCameraLabel = label;
      });

      await PhotoPreviewSheet.show(
        context,
        imageBytes: bytes,
        filePath: image.path,
        cameraLabel: label,
        coordinates: widget.currentCoordinates(),
      );
    } catch (e) {
      if (!mounted) return;
      GlassToast.show(
        context,
        message: 'Error al capturar foto: $e',
        type: GlassToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  void _openLastPhoto() {
    if (_lastPhotoBytes == null || _lastPhotoPath == null) {
      GlassToast.show(
        context,
        message: 'Captura una foto primero para ver la vista previa',
        type: GlassToastType.info,
      );
      return;
    }
    HapticFeedback.selectionClick();
    PhotoPreviewSheet.show(
      context,
      imageBytes: _lastPhotoBytes!,
      filePath: _lastPhotoPath!,
      cameraLabel: _lastPhotoCameraLabel,
      coordinates: widget.currentCoordinates(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final darkGlass = AppTheme.glassSettings(true);

    if (!_isCameraInitialized || _controller == null) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A1426),
              Color(0xFF101C31),
              Color(0xFF070B13),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: AdaptiveLiquidGlassLayer(
                settings: darkGlass,
                child: GlassContainer.card(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 32),
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isInitializing)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 18),
                          child: GlassProgressIndicator.circular(
                            size: 38,
                            strokeWidth: 3,
                            color: AppTheme.iosBlue,
                          ),
                        )
                      else
                        Container(
                          width: 68,
                          height: 68,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: CupertinoColors.white.withValues(alpha: 0.09),
                            border: Border.all(
                              color: CupertinoColors.white.withValues(
                                alpha: 0.18,
                              ),
                            ),
                          ),
                          child: const Icon(
                            CupertinoIcons.camera_fill,
                            size: 30,
                            color: CupertinoColors.white,
                          ),
                        ),
                      Text(
                        _isInitializing ? 'Preparando cámara...' : 'Visor de Cámara',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: CupertinoColors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: Color(0xFFB0BED0),
                        ),
                      ),
                      if (!_isInitializing) ...[
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            if (_permissionDenied && !kIsWeb)
                              GlassButton.custom(
                                height: 48,
                                shape: const LiquidRoundedSuperellipse(
                                  borderRadius: 24,
                                ),
                                style: GlassButtonStyle.filled,
                                label: 'Abrir Ajustes',
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Geolocator.openAppSettings();
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 20),
                                  child: Text(
                                    'Abrir Ajustes',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: CupertinoColors.white,
                                    ),
                                  ),
                                ),
                              ),
                            GlassButton.custom(
                              height: 48,
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 24,
                              ),
                              style: GlassButtonStyle.prominent,
                              tintColor: AppTheme.iosBlue,
                              label: 'Activar Cámara',
                              onTap: _startCamera,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 22),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      CupertinoIcons.camera_fill,
                                      size: 18,
                                      color: CupertinoColors.white,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Activar Cámara',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: CupertinoColors.white,
                                      ),
                                    ),
                                  ],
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
        ),
      );
    }

    final controller = _controller!;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final zoomText = '${_currentZoom.toStringAsFixed(_currentZoom == _currentZoom.roundToDouble() ? 0 : 1)}x';

    return ColoredBox(
      color: CupertinoColors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Edge-to-edge viewfinder
          _EdgeToEdgeCameraPreview(controller: controller),

          // Subtle rule-of-thirds photography grid
          const IgnorePointer(child: _ViewfinderGrid()),

          // Top HUD (Camera status pill + Power off button)
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AdaptiveLiquidGlassLayer(
                  settings: darkGlass,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GlassContainer(
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 24,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.gpsLive,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$_activeCameraLabel · $zoomText · HD',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: CupertinoColors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GlassIconButton(
                        icon: const Icon(
                          CupertinoIcons.power,
                          color: AppTheme.dangerRed,
                        ),
                        size: 48,
                        iconSize: 21,
                        semanticLabel: 'Apagar cámara',
                        onPressed: _stopCamera,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Bottom Camera Dock (Zoom segmented control + Shutter row)
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomInset + 104,
            child: AdaptiveLiquidGlassLayer(
              settings: darkGlass,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_zoomPresets.isNotEmpty) ...[
                    SizedBox(
                      width: _zoomPresets.length * 54.0 + 16,
                      child: GlassSegmentedControl(
                        height: 36,
                        selectedIndex: _closestZoomIndex(),
                        onSegmentSelected: (idx) => _setZoom(_zoomPresets[idx]),
                        selectedTextStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.white,
                        ),
                        unselectedTextStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFD1D9E6),
                        ),
                        segments: _zoomPresets
                            .map(
                              (z) => GlassSegment(
                                label: z == 0.5
                                    ? '0.5x'
                                    : '${z.toStringAsFixed(0)}x',
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Last captured photo preview button
                      GestureDetector(
                        onTap: _openLastPhoto,
                        child: _lastPhotoBytes != null
                            ? Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: CupertinoColors.white.withValues(
                                      alpha: 0.75,
                                    ),
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: Image.memory(
                                    _lastPhotoBytes!,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                            : GlassIconButton(
                                icon: const Icon(
                                  CupertinoIcons.photo,
                                  color: CupertinoColors.white,
                                ),
                                size: 52,
                                iconSize: 22,
                                semanticLabel: 'Última foto',
                                onPressed: _openLastPhoto,
                              ),
                      ),
                      const SizedBox(width: 40),

                      // Concentric iOS Shutter Button
                      _ShutterButton(
                        isCapturing: _isCapturing,
                        onTap: _capturePhoto,
                      ),
                      const SizedBox(width: 40),

                      // Flip / Switch Camera Button
                      GlassIconButton(
                        icon: const Icon(
                          CupertinoIcons.arrow_2_circlepath,
                          color: CupertinoColors.white,
                        ),
                        size: 52,
                        iconSize: 22,
                        semanticLabel: 'Cambiar cámara',
                        onPressed: _switchCamera,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _closestZoomIndex() {
    if (_zoomPresets.isEmpty) return 0;
    var bestIdx = 0;
    var bestDiff = (_zoomPresets[0] - _currentZoom).abs();
    for (var i = 1; i < _zoomPresets.length; i++) {
      final diff = (_zoomPresets[i] - _currentZoom).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        bestIdx = i;
      }
    }
    return bestIdx;
  }
}

class _EdgeToEdgeCameraPreview extends StatelessWidget {
  const _EdgeToEdgeCameraPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final orientation = controller.value.deviceOrientation;
    final isLandscape = orientation == DeviceOrientation.landscapeLeft ||
        orientation == DeviceOrientation.landscapeRight;
    final rawRatio = controller.value.aspectRatio;
    final effectiveRatio = isLandscape ? rawRatio : (1 / rawRatio);

    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: 1000,
          height: 1000 / effectiveRatio,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _ViewfinderGrid extends StatelessWidget {
  const _ViewfinderGrid();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x1CFFFFFF)
      ..strokeWidth = 0.8;

    for (final fraction in const [1 / 3, 2 / 3]) {
      final x = size.width * fraction;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ShutterButton extends StatefulWidget {
  const _ShutterButton({
    required this.isCapturing,
    required this.onTap,
  });

  final bool isCapturing;
  final VoidCallback onTap;

  @override
  State<_ShutterButton> createState() => _ShutterButtonState();
}

class _ShutterButtonState extends State<_ShutterButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Capturar foto',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          if (!widget.isCapturing) widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CupertinoColors.white.withValues(alpha: 0.16),
              border: Border.all(
                color: CupertinoColors.white.withValues(alpha: 0.92),
                width: 3.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: CupertinoColors.black.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isCapturing
                    ? const Color(0xFFD1D5DB)
                    : CupertinoColors.white,
              ),
              child: widget.isCapturing
                  ? const Center(
                      child: CupertinoActivityIndicator(
                        color: CupertinoColors.black,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
