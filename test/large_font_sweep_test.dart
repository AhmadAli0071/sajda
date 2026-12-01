import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/screens/achievements_screen.dart';
import 'package:sajda_dataplus/screens/adhkar_screen.dart';
import 'package:sajda_dataplus/screens/garden_collection_screen.dart';
import 'package:sajda_dataplus/screens/prayer_garden_screen.dart';
import 'package:sajda_dataplus/screens/prayer_screen.dart';
import 'package:sajda_dataplus/screens/qibla_screen.dart';
import 'package:sajda_dataplus/screens/quiz_screen.dart';
import 'package:sajda_dataplus/screens/quran_screen.dart';
import 'package:sajda_dataplus/screens/radio_screen.dart';
import 'package:sajda_dataplus/screens/ramadan_screen.dart';
import 'package:sajda_dataplus/screens/settings_screen.dart';
import 'package:sajda_dataplus/screens/solo_dashboard_screen.dart';
import 'package:sajda_dataplus/screens/streak_home_screen.dart';
import 'package:sajda_dataplus/screens/tasbeeh_screen.dart';
import 'package:sajda_dataplus/services/adhkar_service.dart';
import 'package:sajda_dataplus/services/auth_service.dart';
import 'package:sajda_dataplus/services/azkar_audio_provider.dart';
import 'package:sajda_dataplus/services/garden_progression_service.dart';
import 'package:sajda_dataplus/services/quran_translation_provider.dart';
import 'package:sajda_dataplus/services/sajda_stats_service.dart';
import 'package:sajda_dataplus/services/tafsir_provider.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/audio_player_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';

void main() {
  // Renders the primary user-facing screens at the app's maximum text scale
  // (main.dart clamps to 1.25x; we drive the platform to 2.0 and clamp) and
  // fails only on a real layout overflow — network/other runtime errors from
  // screens that fetch on init are ignored so the sweep stays focused.
  Future<void> setScale(WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(960, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Widget appWith(Widget home, AppState app, StreakState streak) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: app),
        ChangeNotifierProvider<SajdaStatsService>.value(
          value: SajdaStatsService.instance,
        ),
        ChangeNotifierProvider<GardenProgressionService>.value(
          value: GardenProgressionService.instance,
        ),
        ChangeNotifierProvider<StreakState>.value(value: streak),
        ChangeNotifierProvider<AudioPlayerState>.value(
          value: AudioPlayerState(),
        ),
        ChangeNotifierProvider<AzkarAudioProvider>.value(
          value: AzkarAudioProvider(),
        ),
        ChangeNotifierProvider<AdhkarService>.value(
          value: AdhkarService.instance,
        ),
        ChangeNotifierProvider<QuranTranslationProvider>.value(
          value: QuranTranslationProvider(),
        ),
        ChangeNotifierProvider<TafsirProvider>.value(value: TafsirProvider()),
        Provider<AuthService>.value(value: AuthService.instance),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    );
  }

  bool isOverflow(Object? e) {
    if (e == null) return false;
    final s = e.toString();
    return s.contains('overflow') || s.contains('RenderFlex');
  }

  final screens = <String, Widget Function()>{
    'PrayerScreen': () => const PrayerScreen(),
    'QuranScreen': () => const QuranScreen(),
    'AdhkarScreen': () => const AdhkarScreen(),
    'QiblaScreen': () => const QiblaScreen(),
    'TasbeehScreen': () => const TasbeehScreen(),
    'SettingsScreen': () => const SettingsScreen(),
    'RadioScreen': () => const RadioScreen(),
    'RamadanScreen': () => const RamadanScreen(),
    'QuizScreen': () => const QuizScreen(),
    'AchievementsScreen': () => const AchievementsScreen(),
    'SoloDashboardScreen': () => const SoloDashboardScreen(),
    'StreakHomeScreen': () => const StreakHomeScreen(),
    'PrayerGardenScreen': () => const PrayerGardenScreen(),
    'GardenCollectionScreen': () => const GardenCollectionScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: no layout overflow at max font scale', (
      tester,
    ) async {
      await setScale(tester);
      SharedPreferences.setMockInitialValues({});
      final app = AppState();
      final streak = StreakState();

      try {
        await tester.pumpWidget(appWith(entry.value(), app, streak));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pump(const Duration(milliseconds: 80));
      } catch (_) {
        // A build-time network/config error is not a layout overflow.
      }

      var overflow = false;
      Object? ex;
      while ((ex = tester.takeException()) != null) {
        if (isOverflow(ex)) overflow = true;
      }
      expect(overflow, isFalse, reason: '${entry.key} overflowed at 1.25x');
    });
  }
}