import 'package:flutter/cupertino.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'package:act_flutter_sensor_ios/main.dart';

void main() {
  testWidgets(
      'SensorGlassApp shows FlutterMap immediately and switches cleanly to Cámara',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        child: const SensorGlassApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Mapa'), findsWidgets);
    expect(find.text('Cámara'), findsWidgets);

    await tester.tap(find.text('Cámara').first);
    await tester.pump();

    expect(find.text('Visor de Cámara'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.camera_fill), findsWidgets);
  });
}
