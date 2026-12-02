import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_theme.dart';

/// Displays an iOS 26 Liquid Glass modal sheet previewing a captured photo
/// with its file path, optional GPS tag, and an action to save to Photos.
class PhotoPreviewSheet extends StatefulWidget {
  const PhotoPreviewSheet({
    super.key,
    required this.imageBytes,
    required this.filePath,
    required this.cameraLabel,
    this.coordinates,
  });

  final Uint8List imageBytes;
  final String filePath;
  final String cameraLabel;
  final LatLng? coordinates;

  static Future<void> show(
    BuildContext context, {
    required Uint8List imageBytes,
    required String filePath,
    required String cameraLabel,
    LatLng? coordinates,
  }) {
    return GlassModalSheet.show<void>(
      context: context,
      detents: const {GlassSheetDetent.fitted},
      initialState: GlassSheetState.half,
      topBorderRadius: 38,
      horizontalMargin: 10,
      bottomMargin: 10,
      padding: EdgeInsets.zero,
      builder: (_) => PhotoPreviewSheet(
        imageBytes: imageBytes,
        filePath: filePath,
        cameraLabel: cameraLabel,
        coordinates: coordinates,
      ),
    );
  }

  @override
  State<PhotoPreviewSheet> createState() => _PhotoPreviewSheetState();
}

class _PhotoPreviewSheetState extends State<PhotoPreviewSheet> {
  bool _isSaving = false;
  bool _saved = false;

  String get _fileName {
    final normalized = widget.filePath.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isNotEmpty && parts.last.isNotEmpty
        ? parts.last
        : 'captura.jpg';
  }

  Future<void> _saveToPhotos() async {
    if (_isSaving || _saved) return;
    HapticFeedback.mediumImpact();

    if (kIsWeb) {
      GlassToast.show(
        context,
        message: 'En navegador la foto queda disponible en memoria temporal.',
        type: GlassToastType.info,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final hasAccess = await Gal.hasPermission();
      if (!hasAccess) {
        final granted = await Gal.requestPermission();
        if (!granted) {
          if (!mounted) return;
          GlassToast.show(
            context,
            message: 'Permiso de Fotos denegado. Actívalo en Ajustes.',
            type: GlassToastType.warning,
            action: GlassToastAction(
              label: 'Ajustes',
              onPressed: () => Geolocator.openAppSettings(),
            ),
          );
          return;
        }
      }

      await Gal.putImage(widget.filePath);
      if (!mounted) return;
      setState(() => _saved = true);
      HapticFeedback.lightImpact();
      GlassToast.show(
        context,
        message: 'Foto guardada en el Carrete de iOS',
        type: GlassToastType.success,
      );
    } on GalException catch (e) {
      if (!mounted) return;
      GlassToast.show(
        context,
        message: 'No se pudo guardar: ${e.type.message}',
        type: GlassToastType.error,
      );
    } catch (e) {
      if (!mounted) return;
      GlassToast.show(
        context,
        message: 'Error al guardar la foto: $e',
        type: GlassToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final primaryText = AppTheme.primaryText(isDark);
    final secondaryText = AppTheme.secondaryText(isDark);
    final accent = AppTheme.accent(isDark);
    final savedColor = AppTheme.gpsLive(isDark);
    final maxPhotoHeight = MediaQuery.sizeOf(context).height * 0.42;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Captura lista',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.cameraLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                GlassIconButton(
                  icon: Icon(CupertinoIcons.xmark, color: primaryText),
                  size: 44,
                  iconSize: 18,
                  semanticLabel: 'Cerrar vista previa',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxPhotoHeight),
                child: Stack(
                  alignment: Alignment.bottomLeft,
                  children: [
                    Image.memory(
                      widget.imageBytes,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                    if (widget.coordinates != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: GlassContainer(
                          useOwnLayer: true,
                          shape: const LiquidRoundedSuperellipse(
                            borderRadius: 16,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppTheme.sageDark,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                '${widget.coordinates!.latitude.toStringAsFixed(4)}° · '
                                '${widget.coordinates!.longitude.toStringAsFixed(4)}°',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFF7F3EC),
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            GlassContainer(
              shape: const LiquidRoundedSuperellipse(borderRadius: 18),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.doc_text_fill,
                    size: 18,
                    color: accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                        Text(
                          widget.filePath,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GlassButton.custom(
                    height: 50,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 25),
                    style: GlassButtonStyle.filled,
                    label: 'Nueva foto',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      'Nueva foto',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: GlassButton.custom(
                    height: 50,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 25),
                    style: GlassButtonStyle.prominent,
                    tintColor: _saved ? savedColor : accent,
                    label: _saved ? 'Guardada en Fotos' : 'Guardar en Fotos',
                    enabled: !_isSaving,
                    onTap: _saveToPhotos,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isSaving)
                          const CupertinoActivityIndicator(
                            color: CupertinoColors.white,
                          )
                        else
                          Icon(
                            _saved
                                ? CupertinoIcons.checkmark_circle_fill
                                : CupertinoIcons.arrow_down_to_line,
                            size: 18,
                            color: CupertinoColors.white,
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _saved ? 'Guardada' : 'Guardar en Fotos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: CupertinoColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
