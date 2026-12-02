# Sensor Glass — Flutter iOS 26 Liquid Glass

Adaptación a **iOS (iPhone 17 Pro Max)** del proyecto base [`carloscastrox/act_flutter_sensor`](https://github.com/carloscastrox/act_flutter_sensor), rediseñada con estética **iOS 26 Liquid Glass** (`liquid_glass_widgets`) y compilación automatizada en la nube vía **GitHub Actions (`macos-26`)**.

## Funcionalidades
- **Mapa en Tiempo Real (`MapTab`)**:
  - OpenStreetMap 100% gratuito (`flutter_map` + `latlong2`, sin API keys).
  - Rastreo GPS continuo con `geolocator`, indicador de precisión (`±m`) y adaptación automática al modo claro/oscuro del sistema (`darkModeTileBuilder`).
  - HUD flotante Liquid Glass respetando Dynamic Island / Safe Area y botón flotante separado para recentrar el GPS.
  - Manejo de permisos con acceso directo a *Ajustes* (`Geolocator.openAppSettings()`).
- **Cámara (`CameraTab`)**:
  - Visor *edge-to-edge* con `camera` y retícula fotográfica sutil.
  - Controles Liquid Glass para encender/apagar, cambiar entre cámara trasera y frontal, selector de zoom (`0.5x` / `1x` / `2x` según soporte del lente) y obturador con respuesta háptica.
  - Modal Liquid Glass (`PhotoPreviewSheet`) para previsualizar la foto capturada, ver la ruta temporal, etiqueta GPS y guardarla en la app **Fotos** de iOS (`gal`).

## Cómo compilar e instalar en tu iPhone 17 Pro Max (desde Windows, sin Apple Developer de pago)

1. Haz `push` a `main` (o ejecuta manualmente el workflow **Build Unsigned iOS IPA** en la pestaña **Actions** de GitHub).
2. Al finalizar el job en `macos-26`, descarga el artefacto **`SensorGlass-iOS-IPA`** y descomprímelo para obtener **`SensorGlass.ipa`**.
3. En tu PC con **Windows**:
   - Instala **iTunes** e **iCloud** descargándolos directamente desde el sitio oficial de Apple (no desde Microsoft Store).
   - Instala **Sideloadly**.
   - Conecta tu iPhone 17 Pro Max por USB y toca **Confiar** en el iPhone.
   - Arrastra `SensorGlass.ipa` en Sideloadly, ingresa tu Apple ID gratuito y presiona **Start**.
4. En tu **iPhone 17 Pro Max**:
   - Activa **Ajustes > Privacidad y seguridad > Modo de desarrollador** (si no estaba activo).
   - Ve a **Ajustes > General > VPN y gestión de dispositivos** y toca **Confiar** en tu Apple ID.
   - *(Recuerda re-firmar con Sideloadly cada 7 días al usar un Apple ID gratuito).*

## Desarrollo y previsualización local en Windows

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
