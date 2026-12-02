import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/screens/grace_mode_screen.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, AppState app) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(960, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: app),
          ChangeNotifierProvider<StreakState>.value(value: StreakState()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const GraceModeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('renders without overflow at max font scale', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState();
    await pumpScreen(tester, app);
    expect(tester.takeException(), isNull);
    expect(find.text('Grace Mode'), findsWidgets);
    // Off by default -> a Turn ON control is shown.
    expect(find.text('Turn ON'), findsOneWidget);
  });

  testWidgets('gender options are NOT on this screen (moved to Settings)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState();
    await pumpScreen(tester, app);
    // Gender preference lives in Settings now — Grace Mode only keeps the
    // ON/OFF control, daily reflection and the privacy note.
    expect(find.text('Female'), findsNothing);
    expect(find.text('Male'), findsNothing);
    expect(find.text('Gender (optional, private)'), findsNothing);
  });

  testWidgets('Turn ON shows a confirmation dialog first', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState();
    await pumpScreen(tester, app);
    await tester.tap(find.text('Turn ON'));
    await tester.pumpAndSettle();
    // Confirmation is required before activation.
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
  });

  group('gender-gated reflection', () {
    testWidgets('offered to women and to undisclosed users', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final app = AppState();
      await app.setGender('female');
      await pumpScreen(tester, app);
      expect(find.text('Daily Islamic reflection'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      SharedPreferences.setMockInitialValues({});
      final app2 = AppState();
      await app2.setGender('undisclosed');
      await pumpScreen(tester, app2);
      expect(find.text('Daily Islamic reflection'), findsOneWidget);
    });

    testWidgets('never shown to men', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final app = AppState();
      await app.setGender('male');
      await pumpScreen(tester, app);
      expect(find.text('Daily Islamic reflection'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}