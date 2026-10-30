import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sajda_dataplus/models/models.dart';
import 'package:sajda_dataplus/widgets/qibla_compass.dart';

void main() {
  testWidgets('shows a clear message when the device has no compass sensor', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: QiblaCompass(
              qibla: QiblaResponse(
                degree: 268,
                direction: 'West',
                distance: 4000,
              ),
              isUrdu: false,
              sensorAvailabilityCheck: () async => false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Qibla sensor not available in your device'),
      findsOneWidget,
    );
    expect(find.textContaining('physical compass'), findsOneWidget);
  });
}
