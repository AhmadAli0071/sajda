import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/screens/calendar_screen.dart';
import 'package:sajda_dataplus/screens/names_screen.dart';
import 'package:sajda_dataplus/state/app_state.dart';

void main() {
  // The production app clamps text scaling to 1.25x in main.dart; the system
  // "large font" setting therefore reaches these screens at up to 1.25x. We
  // drive the platform scale to 2.0 and clamp to that same ceiling so the test
  // exercises the worst case a real device can produce.
  Future<void> setScale(WidgetTester tester, double scale) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(960, 2000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Widget appWith(Widget home, {required AppState app}) {
    return MultiProvider(
      providers: [ChangeNotifierProvider<AppState>.value(value: app)],
      child: MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    );
  }

  for (final urdu in [false, true]) {
    final suffix = urdu ? ' (Urdu)' : '';

    testWidgets('99 names: no overflow at max font scale$suffix', (tester) async {
      await setScale(tester, 2.0);
      SharedPreferences.setMockInitialValues({});
      final app = AppState();
      if (urdu) await app.setLanguage('ur');

      await tester.pumpWidget(appWith(const NamesScreen(), app: app));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(GridView), findsOneWidget);
    });

    testWidgets('calendar: no overflow at max font scale$suffix', (tester) async {
      await setScale(tester, 2.0);
      SharedPreferences.setMockInitialValues({});
      final app = AppState();
      if (urdu) await app.setLanguage('ur');

      await tester.pumpWidget(appWith(const CalendarScreen(), app: app));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}