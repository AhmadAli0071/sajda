import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/config.dart';
import 'package:sajda_dataplus/services/prayer_checkin_service.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/widgets/streak/streak_components.dart';

/// A known Friday — Dec 4 2026.
final friday = DateTime(2026, 12, 4);
final notFriday = DateTime(2026, 12, 2); // Wednesday

void main() {
  group('gender-aware Friday prayer label', () {
    test('women keep Zuhr, men get Jummah, undisclosed stays neutral', () {
      expect(
        AppStrings.fridayPrayerLabel(gender: 'female'),
        'Zuhr',
      );
      expect(AppStrings.fridayPrayerLabel(gender: 'male'), 'Jummah');
      expect(AppStrings.fridayPrayerLabel(gender: 'undisclosed'), 'Friday');
      expect(AppStrings.fridayPrayerLabel(), 'Friday');
    });

    test('Urdu labels follow the same rule', () {
      expect(
        AppStrings.fridayPrayerLabel(isUrdu: true, gender: 'female'),
        'ظہر',
      );
      expect(
        AppStrings.fridayPrayerLabel(isUrdu: true, gender: 'male'),
        'جمعہ',
      );
      expect(
        AppStrings.fridayPrayerLabel(isUrdu: true, gender: 'undisclosed'),
        'جمعہ',
      );
    });

    test('prayerDisplayName applies it only to Dhuhr on Fridays', () {
      expect(
        AppStrings.prayerDisplayName('Dhuhr', date: friday, gender: 'female'),
        'Zuhr',
      );
      expect(
        AppStrings.prayerDisplayName('Dhuhr', date: friday, gender: 'male'),
        'Jummah',
      );
      // Not Friday → the ordinary name for every gender.
      expect(
        AppStrings.prayerDisplayName('Dhuhr', date: notFriday, gender: 'male'),
        'Dhuhr',
      );
      expect(
        AppStrings.prayerDisplayName('Dhuhr', date: notFriday, gender: 'female'),
        'Dhuhr',
      );
      // Other prayers are never renamed.
      expect(
        AppStrings.prayerDisplayName('Fajr', date: friday, gender: 'male'),
        'Fajr',
      );
      expect(
        AppStrings.prayerDisplayName('Isha', date: friday, gender: 'female'),
        'Isha',
      );
    });

    test('check-in notification body uses the reader\'s gender', () {
      expect(
        PrayerCheckinService.checkInDisplayName(
          'Dhuhr',
          isFriday: true,
          gender: 'female',
        ),
        'Zuhr',
      );
      expect(
        PrayerCheckinService.checkInDisplayName(
          'Dhuhr',
          isFriday: true,
          gender: 'male',
        ),
        'Jummah',
      );
      expect(
        PrayerCheckinService.checkInDisplayName(
          'Dhuhr',
          isFriday: true,
          gender: 'undisclosed',
        ),
        'Friday',
      );
      expect(
        PrayerCheckinService.checkInDisplayName(
          'Dhuhr',
          isFriday: false,
          gender: 'male',
        ),
        'Dhuhr',
      );
      expect(
        PrayerCheckinService.checkInDisplayName(
          'Fajr',
          isFriday: true,
          gender: 'male',
        ),
        'Fajr',
      );
    });
  });

  group('PrayerTickTile', () {
    Future<void> pump(WidgetTester tester, Widget child) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: AppState(),
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
    }

    testWidgets('shows Zuhr for a woman on a Friday', (tester) async {
      await pump(
        tester,
        PrayerTickTile(
          prayer: 'dhuhr',
          done: false,
          gender: 'female',
          date: friday,
          onToggle: (_) {},
        ),
      );
      expect(find.text('Zuhr'), findsOneWidget);
      expect(find.text('Friday'), findsNothing);
      expect(find.text('Jummah'), findsNothing);
    });

    testWidgets('shows Jummah for a man on a Friday', (tester) async {
      await pump(
        tester,
        PrayerTickTile(
          prayer: 'dhuhr',
          done: false,
          gender: 'male',
          date: friday,
          onToggle: (_) {},
        ),
      );
      expect(find.text('Jummah'), findsOneWidget);
    });

    testWidgets('shows the plain Dhuhr name on a non-Friday', (tester) async {
      await pump(
        tester,
        PrayerTickTile(
          prayer: 'dhuhr',
          done: false,
          gender: 'male',
          date: notFriday,
          onToggle: (_) {},
        ),
      );
      expect(find.text('Dhuhr'), findsOneWidget);
      expect(find.text('Jummah'), findsNothing);
    });

    testWidgets('Grace Mode locks the tile so no prayer can be marked', (
      tester,
    ) async {
      var tapped = false;
      await pump(
        tester,
        PrayerTickTile(
          prayer: 'fajr',
          done: false,
          enabled: false,
          date: friday,
          onToggle: (_) => tapped = true,
        ),
      );
      await tester.tap(find.byType(PrayerTickTile), warnIfMissed: false);
      await tester.pump();
      expect(tapped, isFalse);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });
  });
}
