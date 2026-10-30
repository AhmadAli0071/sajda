import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/data/garden_worlds.dart';
import 'package:sajda_dataplus/models/garden.dart';
import 'package:sajda_dataplus/models/streak_v2.dart';
import 'package:sajda_dataplus/screens/garden_collection_screen.dart';
import 'package:sajda_dataplus/screens/prayer_garden_screen.dart';
import 'package:sajda_dataplus/services/garden_progression_service.dart';
import 'package:sajda_dataplus/services/sajda_stats_service.dart';
import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';

Future<void> _seedStats({required int days, int sets = 0}) async {
  final stats = SajdaStatsService.instance;
  await stats.reload();
  final now = DateTime.now();
  for (var i = 0; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day - i);
    await stats.mergeHistory(
      HistoryData(
        year: day.year,
        month: day.month,
        calendar: [
          MonthDay(
            dateKey: SajdaStatsService.dayKeyOf(day),
            day: day.day,
            state: 'none',
            completedCount: 1,
          ),
        ],
      ),
    );
  }
  for (var i = 0; i < sets; i++) {
    await stats.addTasbeehSet();
  }
}

Widget _harness(Widget child, {required AppState app}) {
  final garden = GardenProgressionService.instance;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AppState>.value(value: app),
      ChangeNotifierProvider<SajdaStatsService>.value(
        value: SajdaStatsService.instance,
      ),
      ChangeNotifierProvider<StreakState>.value(value: StreakState()),
      ChangeNotifierProvider<GardenProgressionService>.value(value: garden),
    ],
    child: MaterialApp(theme: ThemeData(useMaterial3: true), home: child),
  );
}

Future<void> _settleScreen(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final garden = GardenProgressionService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await garden.resetForTesting();
    await SajdaStatsService.instance.reload();
  });

  tearDown(() async {
    await garden.resetForTesting();
  });

  testWidgets('renders the active world, stats and journey content', (
    tester,
  ) async {
    await _seedStats(days: 16, sets: 10);
    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);

    expect(find.text('Prayer Garden'), findsOneWidget);
    expect(find.text('Mountain Valley'), findsWidgets);
    expect(find.text('Active prayer days'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text("Today's prayers"), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    expect(find.text('10/100'), findsOneWidget);
    expect(garden.save.unlockedWorldIds, contains('mountain_valley'));
    expect(find.text('MashaAllah — this garden is complete.'), findsNothing);

    await tester.drag(find.byType(ListView).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your journey'), findsOneWidget);
    expect(find.textContaining('2 of 6 unlocked'), findsOneWidget);
    expect(find.text('Prayer guidance'), findsOneWidget);
    expect(find.textContaining('4 more active prayer days'), findsOneWidget);
    expect(
      find.textContaining('10 more flowers to unlock Emerald Forest'),
      findsOneWidget,
    );
    expect(find.text('Bonus blessings'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Garden Collection'), findsOneWidget);
    expect(garden.save.completions['desert_oasis'], isNotNull);
    expect(garden.save.pendingCelebrations, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('garden guidance fits a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _seedStats(days: 16, sets: 10);
    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Prayer guidance'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Garden Collection'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('shows a one-time completion celebration and acknowledges it', (
    tester,
  ) async {
    final stored = GardenSave(
      version: 1,
      activeWorldId: 'desert_oasis',
      unlockedWorldIds: const {'desert_oasis'},
      completions: const {},
      activeDaysHighWater: 9,
      tasbeehSetsHighWater: 4,
      bestStreakHighWater: 2,
      pendingCelebrations: const [],
      legacySeeded: true,
    );
    SharedPreferences.setMockInitialValues({
      GardenProgressionService.storageKey: jsonEncode(stored.toJson()),
    });
    await garden.resetForTesting();
    await _seedStats(days: 10, sets: 4);

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Your Garden Is Complete'), findsOneWidget);
    expect(find.text('Oasis'), findsWidgets);
    expect(garden.save.pendingCelebrations, ['desert_oasis']);

    await tester.tap(find.text('Continue to the next world'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your Garden Is Complete'), findsNothing);
    expect(garden.save.pendingCelebrations, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('collection shows locked and completed worlds with feedback', (
    tester,
  ) async {
    final seeded = reconcileGarden(
      save: GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: 12,
      tasbeehSets: 10,
      bestStreak: 7,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    SharedPreferences.setMockInitialValues({
      GardenProgressionService.storageKey: jsonEncode(seeded.save.toJson()),
    });
    await garden.resetForTesting();

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const GardenCollectionScreen(), app: app));
    await tester.pumpAndSettle();

    expect(find.text('Garden Collection'), findsOneWidget);
    for (final world in gardenWorlds) {
      expect(find.text(world.nameEn), findsWidgets);
    }
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(4));
    expect(find.text('20 flowers'), findsOneWidget);
    expect(find.text('10 / 20'), findsOneWidget);

    await tester.ensureVisible(find.text('Emerald Forest'));
    await tester.tap(find.text('Emerald Forest'));
    await tester.pump();

    expect(
      find.textContaining('Earn 20 flowers to unlock Emerald Forest'),
      findsOneWidget,
    );
    expect(find.textContaining('You have 10 of 20'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('collection fits a narrow phone and shows lock progress', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seeded = reconcileGarden(
      save: GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: 12,
      tasbeehSets: 10,
      bestStreak: 7,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    SharedPreferences.setMockInitialValues({
      GardenProgressionService.storageKey: jsonEncode(seeded.save.toJson()),
    });
    await garden.resetForTesting();

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const GardenCollectionScreen(), app: app));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('10 / 20'), findsOneWidget);

    await tester.ensureVisible(find.text('Emerald Forest'));
    await tester.tap(find.text('Emerald Forest'));
    await tester.pump();
    expect(
      find.textContaining('Earn 20 flowers to unlock Emerald Forest'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  testWidgets('opens a completed world from the collection', (tester) async {
    final seeded = reconcileGarden(
      save: GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: 12,
      tasbeehSets: 10,
      bestStreak: 7,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    SharedPreferences.setMockInitialValues({
      GardenProgressionService.storageKey: jsonEncode(seeded.save.toJson()),
    });
    await garden.resetForTesting();

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const GardenCollectionScreen(), app: app));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Oasis'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Garden complete'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Garden image'), findsOneWidget);
    expect(find.text('Achievement card'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
