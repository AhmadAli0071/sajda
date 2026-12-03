import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/screens/settings_screen.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';

/// Gender preference lives in Settings (Grace Mode section): the picker
/// opens from the tile, an explicit Save persists the choice locally and —
/// when signed in — to the backend profile.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget harness(AppState state) => MaterialApp(
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        // The Save handler reads StreakState to disable Grace Mode when
        // the user switches away from female.
        ChangeNotifierProvider(create: (_) => StreakState()),
      ],
      child: const SettingsScreen(),
    ),
  );

  Future<void> pumpFor(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    await tester.pump(d);
  }

  Future<void> pumpHarness(WidgetTester tester, AppState state) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(state));
    await pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Gender preference'), findsOneWidget);
  }

  testWidgets('picker opens, selecting Female + Save persists the choice', (
    tester,
  ) async {
    final state = AppState();
    expect(state.gender, 'undisclosed');
    await pumpHarness(tester, state);

    await tester.tap(find.text('Gender preference'));
    await pumpFor(tester, const Duration(milliseconds: 400));

    expect(find.text('Gender preference'), findsWidgets);
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    await tester.tap(find.text('Female'));
    await pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(find.text('Save'));
    // Sheet close + state write + snack auto-dismiss timer.
    await pumpFor(tester, const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 5));

    expect(state.gender, 'female');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sajda_gender'), 'female');
    // The Settings tile reflects the saved value.
    expect(find.text('Female'), findsOneWidget);
  });

  testWidgets('choice without Save leaves the preference unchanged', (
    tester,
  ) async {
    final state = AppState();
    await pumpHarness(tester, state);

    await tester.tap(find.text('Gender preference'));
    await pumpFor(tester, const Duration(milliseconds: 400));

    await tester.tap(find.text('Male'));
    await pumpFor(tester, const Duration(milliseconds: 200));
    // Dismiss the sheet (tap the barrier) instead of saving.
    await tester.tapAt(const Offset(8, 300));
    await pumpFor(tester, const Duration(milliseconds: 400));

    expect(state.gender, 'undisclosed');
  });
}
