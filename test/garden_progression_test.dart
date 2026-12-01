import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/data/garden_worlds.dart';
import 'package:sajda_dataplus/models/garden.dart';
import 'package:sajda_dataplus/services/garden_progression_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 10, 28, 12);

  GardenAllocation allocate({
    int days = 0,
    int sets = 0,
    int best = 0,
    bool suppress = false,
    Map<String, GardenCompletion> existing = const {},
  }) {
    return allocateGardenProgress(
      worlds: gardenWorlds,
      activeDays: days,
      tasbeehSets: sets,
      bestStreak: best,
      now: fixedNow,
      suppressCelebrations: suppress,
      existingCompletions: existing,
    );
  }

  GardenSyncResult sync({
    int days = 0,
    int sets = 0,
    int best = 0,
    int current = 0,
    GardenSave? save,
    bool suppress = false,
  }) {
    return reconcileGarden(
      save: save ?? GardenSave.empty(),
      worlds: gardenWorlds,
      activeDays: days,
      tasbeehSets: sets,
      bestStreak: best,
      currentStreak: current,
      now: fixedNow,
      suppressCelebrations: suppress,
    );
  }

  group('Garden world configuration', () {
    test('ten distinct two-word gardens with the published phases', () {
      expect(gardenWorlds.length, 10);
      expect(gardenWorlds.map((w) => w.id).toSet().length, 10);
      for (final world in gardenWorlds) {
        expect(world.nameEn.split(' ').length, 2, reason: world.nameEn);
        expect(world.nameUr.trim(), isNotEmpty);
        expect(world.requiredTrees, gardenTreesTarget);
        expect(world.requiredFlowers, gardenFlowersTarget);
      }
      expect(
        gardenWorlds.take(3).every((w) => w.phase == GardenPhase.simple),
        isTrue,
      );
      expect(
        gardenWorlds
            .skip(3)
            .take(2)
            .every((w) => w.phase == GardenPhase.moderate),
        isTrue,
      );
      expect(
        gardenWorlds
            .skip(5)
            .every((w) => w.phase == GardenPhase.immersive),
        isTrue,
      );
    });

    test('element requirements follow the simple/moderate/immersive rules', () {
      expect(
        gardenWorlds
            .take(3)
            .every((w) => !w.requiresBirds && !w.requiresAnimals),
        isTrue,
      );
      expect(
        gardenWorlds
            .skip(3)
            .take(2)
            .every((w) => w.requiresBirds && !w.requiresAnimals),
        isTrue,
      );
      expect(
        gardenWorlds
            .skip(5)
            .every((w) => w.requiresBirds && w.requiresAnimals),
        isTrue,
      );
      expect(gardenWorlds.first.totalRequiredElements, 25);
      expect(gardenWorlds[3].totalRequiredElements, 30);
      expect(gardenWorlds.last.totalRequiredElements, 33);
    });

    test('the journey unlocks sequentially from the first garden', () {
      expect(gardenWorlds.first.id, 'oasis_garden');
      expect(gardenWorlds.first.nameEn, 'Oasis Garden');
      expect(gardenWorlds.last.id, 'valley_garden');
      expect(gardenWorlds.last.nameEn, 'Valley Garden');
      expect(gardenWorldFor('missing'), isNull);
      expect(gardenWorldFor('snow_garden')!.nameEn, 'Snow Garden');
      expect(firstGardenWorld, same(gardenWorlds.first));
    });
  });

  group('Garden element allocation', () {
    test('empty progress unlocks only the first garden', () {
      final result = allocate();
      expect(result.unlockedWorldIds, {'oasis_garden'});
      expect(result.activeWorldId, 'oasis_garden');
      expect(result.completions, isEmpty);
      expect(result.progress['oasis_garden'], GardenProgress.empty);
    });

    test('ten complete days and 150 sets complete the first garden', () {
      final result = allocate(days: 10, sets: 150);
      expect(result.completions.keys, ['oasis_garden']);
      expect(result.unlockedWorldIds, {'oasis_garden', 'snow_garden'});
      expect(result.activeWorldId, 'snow_garden');
      expect(
        result.progress['oasis_garden'],
        const GardenProgress(trees: 10, flowers: 15),
      );
    });

    test('spending order is flowers, birds, then animals per garden', () {
      final result = allocate(days: 20, sets: 320);
      expect(result.completions.keys, ['oasis_garden', 'snow_garden']);
      expect(result.activeWorldId, 'orchard_garden');
      expect(result.unlockedWorldIds, contains('orchard_garden'));
      expect(
        result.progress['orchard_garden'],
        const GardenProgress(flowers: 2),
      );
    });

    test('moderate gardens consume bird sets before the next garden', () {
      final result = allocate(days: 40, sets: 690);
      expect(result.completions.keys, [
        'oasis_garden',
        'snow_garden',
        'orchard_garden',
        'coastal_garden',
      ]);
      expect(
        result.progress['coastal_garden'],
        const GardenProgress(trees: 10, flowers: 15, birds: 5),
      );
      expect(result.activeWorldId, 'peace_garden');
      expect(
        result.progress['peace_garden'],
        const GardenProgress(flowers: 3),
      );
    });

    test('an incomplete garden holds later gardens back sequentially', () {
      final held = allocate(days: 0, sets: 1000);
      expect(held.completions, isEmpty);
      expect(held.activeWorldId, 'oasis_garden');
      expect(
        held.progress['oasis_garden'],
        const GardenProgress(flowers: 15),
      );
      expect(held.progress['snow_garden'], isNull);

      final treesReady = allocate(days: 10, sets: 1000);
      expect(treesReady.completions.keys, ['oasis_garden']);
      expect(treesReady.activeWorldId, 'snow_garden');
      expect(
        treesReady.progress['snow_garden'],
        const GardenProgress(flowers: 15),
      );
      expect(treesReady.progress['orchard_garden'], isNull);
    });

    test('the full journey needs one hundred days and 2145 sets', () {
      final result = allocate(days: 100, sets: 2145);
      expect(result.completions.length, gardenWorlds.length);
      expect(result.activeWorldId, gardenWorlds.last.id);
      expect(result.unlockedWorldIds.length, gardenWorlds.length);
      for (final world in gardenWorlds) {
        expect(
          result.progress[world.id],
          GardenProgress(
            trees: world.requiredTrees,
            flowers: world.requiredFlowers,
            birds: world.requiredBirds,
            animals: world.requiredAnimals,
          ),
        );
      }

      final short = allocate(days: 99, sets: 2145);
      expect(short.completions.length, 9);
      expect(short.activeWorldId, gardenWorlds.last.id);
      expect(short.progress[gardenWorlds.last.id]!.trees, 9);
    });
  });

  group('Garden fireflies', () {
    test('only a continuous seven-day streak lights them', () {
      expect(gardenFireflies(0), 0);
      expect(gardenFireflies(6), 0);
      expect(gardenFireflies(7), 1);
      expect(gardenFireflies(13), 1);
      expect(gardenFireflies(14), 2);
      expect(gardenFireflies(62), 8);
      expect(gardenFireflies(63), 9);
      expect(gardenFireflies(1000), gardenMaxFireflies);
    });
  });

  group('Garden reconciliation', () {
    test('multiple completions queue in world order', () {
      final result = sync(days: 30, sets: 480);
      expect(result.newlyCompleted.map((c) => c.worldId), [
        'oasis_garden',
        'snow_garden',
        'orchard_garden',
      ]);
      expect(result.queuedCelebrations, [
        'oasis_garden',
        'snow_garden',
        'orchard_garden',
      ]);
      expect(result.save.pendingCelebrations, [
        'oasis_garden',
        'snow_garden',
        'orchard_garden',
      ]);
      expect(result.save.activeWorldId, 'coastal_garden');
      expect(result.save.unlockedWorldIds, contains('coastal_garden'));
      for (final completion in result.newlyCompleted) {
        expect(completion.completedAt, fixedNow);
        expect(completion.activeDays, 30);
        expect(completion.tasbeehSets, 480);
      }
    });

    test('repeated syncs stay idempotent', () {
      final first = sync(days: 30, sets: 480);
      final second = sync(days: 30, sets: 480, save: first.save);
      expect(second.newlyCompleted, isEmpty);
      expect(second.queuedCelebrations, isEmpty);
      expect(second.save.pendingCelebrations, first.save.pendingCelebrations);
      expect(second.save.completions.length, 3);
    });

    test('progress is monotonic when stats regress', () {
      final high = sync(days: 30, sets: 480);
      final low = sync(save: high.save);
      expect(low.newlyCompleted, isEmpty);
      expect(low.save.activeDaysHighWater, 30);
      expect(low.save.tasbeehSetsHighWater, 480);
      expect(low.save.completions.length, 3);
      expect(low.save.activeWorldId, 'coastal_garden');
      expect(low.save.pendingCelebrations, high.save.pendingCelebrations);
    });

    test('legacy saves ignore stale completions and suppress celebrations', () {
      final legacy = GardenSave.empty().copyWith(
        version: 1,
        activeWorldId: 'snow_garden',
        unlockedWorldIds: {'oasis_garden', 'snow_garden'},
        completions: {
          'snow_garden': const GardenCompletion(
            worldId: 'snow_garden',
            activeDays: 99,
            tasbeehSets: 99,
            bestStreak: 99,
          ),
        },
        activeDaysHighWater: 10,
        tasbeehSetsHighWater: 150,
        legacySeeded: true,
      );
      final result = sync(
        days: 10,
        sets: 150,
        save: legacy,
        suppress: true,
      );
      expect(result.save.version, gardenSchemaVersion);
      expect(result.save.completions.keys, ['oasis_garden']);
      expect(result.save.completions.containsKey('snow_garden'), isFalse);
      expect(result.save.pendingCelebrations, isEmpty);
      expect(result.queuedCelebrations, isEmpty);
      expect(result.save.completions['oasis_garden']!.completedAt, isNull);
      expect(result.save.completions['oasis_garden']!.migrated, true);
      expect(result.save.activeWorldId, 'snow_garden');
    });

    test('a completed final world keeps the last world active', () {
      final result = sync(days: 100, sets: 2145, suppress: true);
      expect(result.save.completions.length, gardenWorlds.length);
      expect(result.save.activeWorldId, gardenWorlds.last.id);
      expect(result.save.unlockedWorldIds.length, gardenWorlds.length);
    });

    test('scene data reflects completion, progress and fireflies', () {
      final first = sync(days: 10, sets: 150);
      final firstWorld = gardenWorlds.first;
      final firstScene = GardenSceneData.fromSave(first.save, firstWorld);
      expect(firstScene.complete, true);
      expect(firstScene.trees, firstWorld.requiredTrees);
      expect(firstScene.flowers, firstWorld.requiredFlowers);
      expect(firstScene.fireflies, 0);
      expect(firstScene.stage, 3);

      final secondWorld = gardenWorlds[1];
      final secondScene = GardenSceneData.fromSave(first.save, secondWorld);
      expect(secondScene.complete, false);
      expect(secondScene.fireflies, 0);

      final active = sync(
        days: 10,
        sets: 150,
        current: 14,
        save: first.save,
      );
      final activeScene = GardenSceneData.fromSave(active.save, secondWorld);
      expect(activeScene.fireflies, 2);
      expect(
        GardenSceneData.fromSave(active.save, gardenWorlds[2]).fireflies,
        0,
      );
    });
  });

  group('Garden save serialization', () {
    test('round-trips versioned state', () {
      final save = GardenSave.empty().copyWith(
        activeWorldId: 'snow_garden',
        unlockedWorldIds: {'oasis_garden', 'snow_garden'},
        progress: {
          'oasis_garden': const GardenProgress(trees: 10, flowers: 15),
          'snow_garden': const GardenProgress(trees: 4, flowers: 2),
        },
        completions: {
          'oasis_garden': GardenCompletion(
            worldId: 'oasis_garden',
            completedAt: fixedNow,
            activeDays: 10,
            tasbeehSets: 150,
            bestStreak: 7,
          ),
        },
        activeDaysHighWater: 14,
        tasbeehSetsHighWater: 170,
        bestStreakHighWater: 9,
        currentStreak: 7,
        pendingCelebrations: ['oasis_garden'],
        legacySeeded: true,
      );
      final roundTrip = GardenSave.fromJson(
        jsonDecode(jsonEncode(save.toJson())) as Map<String, dynamic>,
      );
      expect(roundTrip.version, gardenSchemaVersion);
      expect(roundTrip.activeWorldId, 'snow_garden');
      expect(roundTrip.unlockedWorldIds, {'oasis_garden', 'snow_garden'});
      expect(roundTrip.progress['snow_garden']!.flowers, 2);
      expect(
        roundTrip.completions['oasis_garden']!.completedAt,
        fixedNow,
      );
      expect(roundTrip.completions['oasis_garden']!.bestStreak, 7);
      expect(roundTrip.activeDaysHighWater, 14);
      expect(roundTrip.currentStreak, 7);
      expect(roundTrip.pendingCelebrations, ['oasis_garden']);
      expect(roundTrip.legacySeeded, true);
    });

    test('tolerates malformed fields', () {
      final malformed = GardenSave.fromJson({
        'version': 'oops',
        'active': '',
        'unlocked': ['oasis_garden', null, 7],
        'progress': {
          'oasis_garden': {'trees': 4, 'flowers': -2, 'birds': 'x'},
          'bad': 'not-a-map',
        },
        'completed': {
          'oasis_garden': 'not-a-map',
          'snow_garden': {'at': 'bad-date', 'days': -4, 'sets': 'x'},
        },
        'days': -2,
        'sets': 'x',
        'best': null,
        'streak': -3,
        'pending': [null, 'oasis_garden'],
        'legacySeeded': 'yes',
      });
      expect(malformed.version, gardenSchemaVersion);
      expect(malformed.activeWorldId, isNull);
      expect(malformed.unlockedWorldIds, {'oasis_garden', '7'});
      expect(malformed.progress['oasis_garden'], const GardenProgress(trees: 4));
      expect(malformed.completions.length, 1);
      expect(malformed.completions['snow_garden']!.completedAt, isNull);
      expect(malformed.completions['snow_garden']!.activeDays, 0);
      expect(malformed.activeDaysHighWater, 0);
      expect(malformed.tasbeehSetsHighWater, 0);
      expect(malformed.currentStreak, 0);
      expect(malformed.pendingCelebrations, ['oasis_garden']);
      expect(malformed.legacySeeded, false);
    });
  });

  group('Garden start gate', () {
    final garden = GardenProgressionService.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await garden.resetForTesting();
    });

    test('sync does nothing before the garden is started', () async {
      final result = await garden.sync(
        activeDays: 60,
        tasbeehSets: 900,
        bestStreak: 60,
        currentStreak: 60,
        now: fixedNow,
      );

      expect(garden.save.started, false);
      expect(garden.save.activeDaysHighWater, 0);
      expect(garden.save.tasbeehSetsHighWater, 0);
      expect(garden.save.completions, isEmpty);
      expect(result.newlyCompleted, isEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(GardenProgressionService.storageKey), isNull);
    });

    test('days earned before the start line never plant trees', () async {
      await garden.startGarden(
        activeDays: 60,
        tasbeehSets: 900,
        bestStreak: 60,
      );
      expect(garden.save.started, true);
      expect(garden.save.daysBaseline, 60);
      expect(garden.save.setsBaseline, 900);
      expect(garden.save.bestStreakHighWater, 60);
      expect(garden.save.activeDaysHighWater, 0);
      expect(garden.save.unlockedWorldIds, {'oasis_garden'});

      // The same lifetime stats as before the start: still nothing grown.
      final unchanged = await garden.sync(
        activeDays: 60,
        tasbeehSets: 900,
        bestStreak: 60,
        currentStreak: 60,
        now: fixedNow,
      );
      expect(unchanged.save.activeDaysHighWater, 0);
      expect(unchanged.save.progress['oasis_garden'], GardenProgress.empty);
      expect(unchanged.newlyCompleted, isEmpty);

      // Five complete days after the start line -> five trees.
      final grown = await garden.sync(
        activeDays: 65,
        tasbeehSets: 910,
        bestStreak: 60,
        currentStreak: 65,
        now: fixedNow,
      );
      expect(grown.save.activeDaysHighWater, 5);
      expect(grown.save.tasbeehSetsHighWater, 10);
      expect(grown.save.progress['oasis_garden']!.trees, 5);
      expect(grown.save.progress['oasis_garden']!.flowers, 1);
    });

    test('starting twice keeps the original baseline', () async {
      await garden.startGarden(activeDays: 10, tasbeehSets: 20);
      await garden.startGarden(activeDays: 999, tasbeehSets: 999);
      expect(garden.save.daysBaseline, 10);
      expect(garden.save.setsBaseline, 20);
    });

    test('legacy saves without a started key keep running untouched', () async {
      final legacy = GardenSave.empty().copyWith(
        activeWorldId: 'oasis_garden',
        unlockedWorldIds: const {'oasis_garden'},
        progress: const {
          'oasis_garden': GardenProgress(trees: 10, flowers: 15),
        },
        activeDaysHighWater: 12,
        tasbeehSetsHighWater: 151,
        legacySeeded: true,
      );
      SharedPreferences.setMockInitialValues({
        GardenProgressionService.storageKey: jsonEncode(
          legacy.toJson()..remove('started'),
        ),
      });
      await garden.resetForTesting();
      expect(garden.save.started, true);
      expect(garden.save.daysBaseline, 0);

      final result = await garden.sync(
        activeDays: 12,
        tasbeehSets: 151,
        bestStreak: 8,
        now: fixedNow,
      );
      expect(result.save.activeDaysHighWater, 12);
      expect(result.save.progress['oasis_garden']!.trees, 10);
    });
  });

  group('GardenProgressionService persistence', () {
    final garden = GardenProgressionService.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await garden.resetForTesting();
    });

    test('first sync seeds progress without celebrations', () async {
      await garden.startGarden(activeDays: 0, tasbeehSets: 0);
      final result = await garden.sync(
        activeDays: 12,
        tasbeehSets: 151,
        bestStreak: 8,
        currentStreak: 7,
        now: fixedNow,
      );
      expect(result.newlyCompleted.map((c) => c.worldId), ['oasis_garden']);
      expect(garden.save.pendingCelebrations, isEmpty);
      expect(garden.save.completions['oasis_garden']!.completedAt, isNull);
      expect(garden.save.completions['oasis_garden']!.migrated, true);
      expect(garden.save.activeWorldId, 'snow_garden');
      expect(garden.save.currentStreak, 7);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(GardenProgressionService.storageKey);
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, dynamic>;
      expect(decoded['version'], gardenSchemaVersion);
      expect(decoded['streak'], 7);
      expect(decoded['legacySeeded'], true);

      final second = await garden.sync(
        activeDays: 20,
        tasbeehSets: 320,
        bestStreak: 8,
        currentStreak: 14,
        now: fixedNow,
      );
      expect(second.newlyCompleted.map((c) => c.worldId), ['snow_garden']);
      expect(garden.save.pendingCelebrations, ['snow_garden']);
      expect(
        garden.save.completions['snow_garden']!.completedAt,
        fixedNow,
      );
      expect(garden.save.currentStreak, 14);
    });

    test('celebration acknowledgement is idempotent and persisted', () async {
      await garden.startGarden(activeDays: 0, tasbeehSets: 0);
      await garden.sync(
        activeDays: 10,
        tasbeehSets: 150,
        bestStreak: 0,
        now: fixedNow,
      );
      await garden.sync(
        activeDays: 20,
        tasbeehSets: 320,
        bestStreak: 0,
        now: fixedNow,
      );
      expect(garden.save.pendingCelebrations, ['snow_garden']);

      await garden.acknowledgeCelebration('snow_garden');
      await garden.acknowledgeCelebration('snow_garden');
      expect(garden.save.pendingCelebrations, isEmpty);

      await garden.reload();
      expect(garden.save.pendingCelebrations, isEmpty);
      expect(garden.save.isCompleted('snow_garden'), true);
    });

    test('stored legacy version is migrated safely on sync', () async {
      final legacy = GardenSave.empty().copyWith(
        version: 1,
        activeWorldId: 'snow_garden',
        unlockedWorldIds: {'oasis_garden', 'snow_garden'},
        completions: {
          'snow_garden': const GardenCompletion(
            worldId: 'snow_garden',
            activeDays: 99,
            tasbeehSets: 99,
            bestStreak: 99,
          ),
        },
        activeDaysHighWater: 20,
        tasbeehSetsHighWater: 320,
        legacySeeded: true,
      );
      SharedPreferences.setMockInitialValues({
        GardenProgressionService.storageKey: jsonEncode(
          legacy.toJson()..remove('started'),
        ),
      });
      await garden.resetForTesting();
      expect(garden.save.started, true);

      final result = await garden.sync(
        activeDays: 20,
        tasbeehSets: 320,
        bestStreak: 9,
        now: fixedNow,
      );
      expect(result.save.version, gardenSchemaVersion);
      expect(result.save.completions.keys, [
        'oasis_garden',
        'snow_garden',
      ]);
      expect(result.save.pendingCelebrations, isEmpty);
      for (final completion in garden.save.completions.values) {
        expect(completion.completedAt, isNull);
        expect(completion.migrated, true);
      }
      expect(result.save.activeWorldId, 'orchard_garden');
    });

    test('corrupt Garden state recovers without touching stats', () async {
      SharedPreferences.setMockInitialValues({
        'sajda_stats_v1': '{"days":{},"tasbeeh":3}',
        GardenProgressionService.storageKey: '{not json',
      });
      await garden.resetForTesting();
      expect(garden.loaded, true);
      expect(garden.save.completions, isEmpty);
      expect(garden.save.started, false);

      await garden.startGarden(activeDays: 0, tasbeehSets: 0);
      final result = await garden.sync(
        activeDays: 25,
        tasbeehSets: 480,
        bestStreak: 0,
        now: fixedNow,
      );
      expect(result.save.completions.length, 2);
      expect(result.save.pendingCelebrations, isEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('sajda_stats_v1'), '{"days":{},"tasbeeh":3}');
      expect(prefs.getString(GardenProgressionService.storageKey), isNotNull);
    });
  });
}
