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
            state: 'complete',
            completedCount: 5,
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

Future<void> _storeGarden(GardenSave save) async {
  SharedPreferences.setMockInitialValues({
    GardenProgressionService.storageKey: jsonEncode(save.toJson()),
  });
  await GardenProgressionService.instance.resetForTesting();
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

  testWidgets('renders the active garden, element stats and journey', (
    tester,
  ) async {
    await garden.startGarden(activeDays: 0, tasbeehSets: 0);
    await _seedStats(days: 16, sets: 10);
    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);

    expect(find.text('Prayer Garden'), findsOneWidget);
    expect(find.text('Oasis Garden'), findsWidgets);
    expect(find.text("Today's prayers"), findsOneWidget);
    expect(find.text('5/5'), findsOneWidget);
    expect(find.text('Garden days'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('11 of 25 elements grown'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('1/15'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('10/10'), findsOneWidget);
    expect(find.text('1/15'), findsOneWidget);
    expect(garden.save.completions, isEmpty);
    expect(garden.save.activeWorldId, 'oasis_garden');
    expect(garden.save.pendingCelebrations, isEmpty);

    await tester.scrollUntilVisible(
      find.text('Your journey'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 of 10 unlocked'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Garden growth'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Garden growth'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Fireflies bonus'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 tree per 5/5 prayer day'), findsOneWidget);
    expect(find.text('1 flower per 10 tasbeeh sets'), findsOneWidget);
    expect(find.text('No fireflies yet'), findsOneWidget);
    expect(find.textContaining('0 of 7 days'), findsOneWidget);
    expect(find.textContaining('Best streak: 0 days'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Garden Collection'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('0 of 10 gardens preserved'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('garden stays closed until the user starts it', (tester) async {
    await _seedStats(days: 60, sets: 40);
    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);

    expect(find.text('Your garden is waiting'), findsOneWidget);
    expect(find.text('Start My Garden'), findsOneWidget);
    expect(find.text('Oasis Garden'), findsNothing);
    expect(garden.save.started, false);
    expect(garden.save.activeDaysHighWater, 0);
    expect(garden.save.completions, isEmpty);

    await tester.tap(find.text('Start My Garden'));
    await _settleScreen(tester);

    expect(find.text('Your garden is waiting'), findsNothing);
    expect(garden.save.started, true);
    expect(garden.save.daysBaseline, 60);
    expect(garden.save.activeDaysHighWater, 0);
    expect(garden.save.progress['oasis_garden'], GardenProgress.empty);
    expect(find.text('Oasis Garden'), findsWidgets);
    expect(find.text('Garden days'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('prayer garden fits a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await garden.startGarden(activeDays: 0, tasbeehSets: 0);
    await _seedStats(days: 16, sets: 10);
    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Garden growth'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Garden Collection'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('immersive element stats fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final allocation = allocateGardenProgress(
      worlds: gardenWorlds,
      activeDays: 100,
      tasbeehSets: 2145,
      bestStreak: 0,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    await _storeGarden(
      GardenSave.empty().copyWith(
        started: true,
        activeWorldId: allocation.activeWorldId,
        unlockedWorldIds: allocation.unlockedWorldIds,
        progress: allocation.progress,
        completions: allocation.completions,
        activeDaysHighWater: 100,
        tasbeehSetsHighWater: 2145,
        legacySeeded: true,
      ),
    );

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);

    expect(find.text('Valley Garden'), findsWidgets);
    expect(find.text('10/10'), findsOneWidget);
    expect(find.text('15/15'), findsOneWidget);
    expect(find.text('5/5'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('shows a one-time completion celebration and acknowledges it', (
    tester,
  ) async {
    await _storeGarden(
      GardenSave.empty().copyWith(
        started: true,
        activeWorldId: 'oasis_garden',
        unlockedWorldIds: const {'oasis_garden'},
        progress: const {
          'oasis_garden': GardenProgress(trees: 10, flowers: 14),
        },
        activeDaysHighWater: 10,
        tasbeehSetsHighWater: 140,
        legacySeeded: true,
      ),
    );
    await _seedStats(days: 10, sets: 150);

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const PrayerGardenScreen(), app: app));
    await _settleScreen(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Your Garden Is Complete'), findsOneWidget);
    expect(find.text('Oasis Garden'), findsWidgets);

    await tester.tap(find.text('Continue to the next world'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your Garden Is Complete'), findsNothing);
    expect(garden.save.pendingCelebrations, isEmpty);
    expect(garden.save.activeWorldId, 'snow_garden');
    expect(garden.save.isCompleted('oasis_garden'), true);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('collection shows ten gardens and locked feedback', (
    tester,
  ) async {
    final seeded = reconcileGarden(
      save: GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: 10,
      tasbeehSets: 150,
      bestStreak: 7,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    await _storeGarden(seeded.save);

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const GardenCollectionScreen(), app: app));
    await tester.pumpAndSettle();

    expect(find.text('Garden Collection'), findsOneWidget);
    expect(find.text('1 of 10 gardens complete'), findsOneWidget);
    for (final world in gardenWorlds) {
      expect(find.text(world.nameEn), findsWidgets);
    }
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(8));
    expect(find.text('CURRENT'), findsOneWidget);
    expect(find.text('Complete Snow Garden'), findsWidgets);

    await tester.tap(find.text('Orchard Garden'));
    await tester.pump();

    expect(
      find.text('Complete Snow Garden to unlock Orchard Garden.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('collection fits a narrow phone and opens a completed garden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seeded = reconcileGarden(
      save: GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: 10,
      tasbeehSets: 150,
      bestStreak: 7,
      now: DateTime(2026, 10, 28),
      suppressCelebrations: true,
    );
    await _storeGarden(seeded.save);

    final app = AppState();
    addTearDown(app.dispose);

    await tester.pumpWidget(_harness(const GardenCollectionScreen(), app: app));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Oasis Garden'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Garden complete'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.descendant(
        of: find.byType(GardenWorldViewScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -260),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Garden image'), findsOneWidget);
    expect(find.text('Achievement card'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
