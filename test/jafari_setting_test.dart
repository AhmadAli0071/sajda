import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/screens/settings_screen.dart';
import 'package:sajda_dataplus/state/app_state.dart';

/// Fiqh-e-Jafria (AlAdhan method 0) selection flow in Settings:
/// -> applies method 0, aligns Asr to the standard rule
/// -> flags a manual override on the calculation inputs
/// -> persists the choice in SharedPreferences.
///
/// Notifications are disabled by default, so `_onPrayerCalcChanged` exits
/// before any network/schedule call — no HTTP needed here.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget harness(AppState state) => MaterialApp(
    home: ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const SettingsScreen(),
    ),
  );

  Future<void> pumpFor(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    await tester.pump(d);
  }

  /// Tall test surface: the whole Settings list fits, so the 'Calculation
  /// Method' tap target is always hit-tested in-bounds (no ListView
  /// scrolling with ballistic momentum, which overshoots in tests).
  Future<void> pumpHarness(WidgetTester tester, AppState state) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness(state));
    await pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Prayer Timing Method'), findsOneWidget);
  }

  testWidgets('selecting Shia Ithna-Ashari applies method 0 and aligns Asr', (
    tester,
  ) async {
    final state = AppState();
    await pumpHarness(tester, state);

    // Default install state: ISNA (2), no manual override.
    expect(state.prayerMethod, 2);
    expect(state.prayerMethodManual, isFalse);

    await tester.tap(find.text('Prayer Timing Method'));
    await pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.text('Shia Ithna-Ashari (Fiqh-e-Jafria)'), findsOneWidget);
    // The Jafari hint explains the angles & Asr convention.
    expect(find.textContaining('Maghrib 4'), findsOneWidget);

    await tester.tap(find.text('Shia Ithna-Ashari (Fiqh-e-Jafria)'));
    await pumpFor(tester, const Duration(milliseconds: 400));

    expect(state.prayerMethod, 0);
    // Jafari calendars use the standard (single-shadow) Asr — the aligning
    // gesture prevents mixing a Hanafi Asr row with Jafari Fajr/Isha.
    expect(state.asrSchool, 0);
    expect(state.prayerMethodManual, isTrue);
  });

  testWidgets('the Jafari choice persists and becomes the shown default', (
    tester,
  ) async {
    final state = AppState();
    await pumpHarness(tester, state);

    await tester.tap(find.text('Prayer Timing Method'));
    await pumpFor(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text('Shia Ithna-Ashari (Fiqh-e-Jafria)'));
    // Let the sheet close, the state write finish, and the snack timer run
    // out (SnackBar holds a ~4s auto-dismiss Timer while pending).
    await pumpFor(tester, const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 5));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('sajda_prayer_method'), 0);
    expect(prefs.getBool('sajda_prayer_method_manual'), isTrue);

    // The main Settings tile now names Jafari as the active method.
    expect(find.text('Shia Ithna-Ashari (Fiqh-e-Jafria)'), findsOneWidget);

    // A fresh state built over the same mock store reads the choice back.
    SharedPreferences.setMockInitialValues({
      'sajda_prayer_method': 0,
      'sajda_asr_school': 0,
      'sajda_prayer_method_manual': true,
    });
    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.prayerMethod, 0);
    expect(reloaded.prayerMethodManual, isTrue);
  });
}
