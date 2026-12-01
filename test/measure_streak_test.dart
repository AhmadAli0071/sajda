import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';
import 'package:sajda_dataplus/widgets/home/home_cards.dart';

void main() {
  // Manual design-reference generator: writes design_reference/*.png and keeps
  // a real async image codec alive, so it never lets the test runner exit.
  // Run explicitly with:  GENERATE_PREVIEWS=1 flutter test test/measure_streak_test.dart
  final generate = Platform.environment.containsKey('GENERATE_PREVIEWS');

  testWidgets('render streak card preview', (tester) async {
    if (!generate) return;
    final app = AppState();
    final streak = StreakState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: app,
        child: ChangeNotifierProvider<StreakState>.value(
          value: streak,
          child: const MaterialApp(
            home: Scaffold(
              backgroundColor: Color(0xFFF7F2E6),
              body: Center(
                child: RepaintBoundary(
                  key: Key('streak-preview'),
                  child: SizedBox(
                    width: 350,
                    child: StreakSummaryCard(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Force real async so Image.asset decoding completes.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await tester.pump();

    final size = tester.getSize(find.byType(StreakSummaryCard));
    debugPrint('CARD_SIZE=${size.width}x${size.height}');

    final boundary = tester.renderObject(
      find.byKey(const Key('streak-preview')),
    ) as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(
      'design_reference/streak_card_preview.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
    debugPrint('WROTE streak_card_preview.png');
  });
}
