import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/data/garden_worlds.dart';
import 'package:sajda_dataplus/models/garden.dart';
import 'package:sajda_dataplus/services/garden_progression_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 10, 28, 12);

  group('Garden world configuration', () {
    test('six distinct worlds with ascending stage thresholds', () {
      expect(gardenWorlds.length, 6);
      expect(gardenWorlds.map((w) => w.id).toSet().length, 6);
      for (final world in gardenWorlds) {
        expect(world.stageActiveDays.length, 4);
        expect(world.completeActiveDays, world.stageActiveDays.last);
        for (var i = 1; i < world.stageActiveDays.length; i++) {
          expect(
            world.stageActiveDays[i],
            greaterThan(world.stageActiveDays[i - 1]),
          );
        }
      }
    });

    test('worlds unlock in order at their flower requirements', () {
      expect(gardenWorlds.map((w) => w.unlockFlowers), [0, 10, 20, 30, 40, 50]);
      expect(gardenWorlds.first.id, 'desert_oasis');
      expect(gardenWorlds.first.nameEn, 'Oasis');
    });

    test('flower requirements are exact for every world', () {
      for (final world in gardenWorlds) {
        expect(world.isUnlockedAtFlowers(world.unlockFlowers), true);
        expect(world.unlockProgressAt(world.unlockFlowers), 1);
        if (world.unlockFlowers > 0) {
          expect(world.isUnlockedAtFlowers(world.unlockFlowers - 1), false);
          expect(world.unlockProgressAt(0), 0);
        }
      }
    });

    test('every world hits each stage at the exact active-day boundary', () {
      for (final world in gardenWorlds) {
        expect(world.stageIndexAt(world.stageActiveDays.first), 0);
        for (var i = 0; i < world.stageActiveDays.length; i++) {
          expect(world.stageIndexAt(world.stageActiveDays[i]), i);
          if (i > 0) {
            expect(world.stageIndexAt(world.stageActiveDays[i] - 1), i - 1);
          }
        }
      }
    });
    test('desert stage boundaries are exact', () {
      final desert = gardenWorlds.first;
      expect(desert.stageIndexAt(0), 0);
      expect(desert.stageIndexAt(2), 0);
      expect(desert.stageIndexAt(3), 1);
      expect(desert.stageIndexAt(5), 1);
      expect(desert.stageIndexAt(6), 2);
      expect(desert.stageIndexAt(9), 2);
      expect(desert.stageIndexAt(10), 3);
      expect(desert.nextThresholdAfter(0), 3);
      expect(desert.nextThresholdAfter(3), 6);
      expect(desert.nextThresholdAfter(9), 10);
      expect(desert.nextThresholdAfter(10), isNull);
      expect(desert.progressAt(5), closeTo(0.5, 0.0001));
    });
  });

  group('Garden bonus thresholds', () {
    test('tasbeeh tiers and flowers use floor semantics', () {
      expect(gardenTasbeehTier(0), 0);
      expect(gardenTasbeehTier(9), 0);
      expect(gardenTasbeehTier(10), 1);
      expect(gardenTasbeehTier(49), 1);
      expect(gardenTasbeehTier(50), 2);
      expect(gardenTasbeehTier(150), 3);
      expect(gardenTasbeehTier(400), 4);
      expect(gardenTasbeehTier(1000), 5);

      expect(gardenFlowerBalance(0), 0);
      expect(gardenFlowerBalance(1), 0);
      expect(gardenFlowerBalance(9), 0);
      expect(gardenFlowerBalance(10), 10);
      expect(gardenFlowerBalance(19), 10);
      expect(gardenFlowerBalance(20), 20);
      expect(gardenFlowerBalance(99), 90);
      expect(gardenFlowerBalance(100), 100);
      expect(gardenFlowerBalance(239), 100);
      expect(gardenFlowerBalance(10000), 100);
      expect(gardenFlowerDensity(0), 0);
      expect(gardenFlowerDensity(10), 3);
      expect(gardenFlowerDensity(50), 12);
      expect(gardenFlowerDensity(100), 24);
    });

    test('streak tiers and fireflies gate at seven days', () {
      expect(gardenStreakTier(6), 0);
      expect(gardenStreakTier(7), 1);
      expect(gardenStreakTier(29), 1);
      expect(gardenStreakTier(30), 2);
      expect(gardenStreakTier(100), 3);

      expect(gardenFireflies(0), 0);
      expect(gardenFireflies(6), 0);
      expect(gardenFireflies(7), 1);
      expect(gardenFireflies(13), 1);
      expect(gardenFireflies(14), 2);
      expect(gardenFireflies(1000), 9);
    });
  });

  group('Garden reconciliation', () {
    GardenSyncResult sync(
      int days, {
      GardenSave? save,
      int sets = 0,
      int best = 0,
      bool suppress = false,
    }) {
      return reconcileGarden(
        save: save ?? GardenSave.empty(),
        worlds: gardenWorlds,
        activeDays: days,
        tasbeehSets: sets,
        bestStreak: best,
        now: fixedNow,
        suppressCelebrations: suppress,
      );
    }

    test('completes a world once and advances the active world', () {
      final first = sync(10, sets: 10);
      expect(first.newlyCompleted.map((c) => c.worldId), ['desert_oasis']);
      expect(first.queuedCelebrations, ['desert_oasis']);
      expect(first.save.completions['desert_oasis']!.completedAt, fixedNow);
      expect(first.save.activeWorldId, 'mountain_valley');
      expect(first.save.unlockedWorldIds, contains('mountain_valley'));
      expect(first.save.completions['desert_oasis']!.activeDays, 10);

      final second = sync(10, sets: 10, save: first.save);
      expect(second.newlyCompleted, isEmpty);
      expect(second.queuedCelebrations, isEmpty);
      expect(second.save.pendingCelebrations, ['desert_oasis']);
    });

    test('flowers unlock worlds while active days never do', () {
      final lowFlowers = sync(100);
      expect(lowFlowers.save.unlockedWorldIds, {'desert_oasis'});
      expect(lowFlowers.save.completions.keys, ['desert_oasis']);
      expect(lowFlowers.save.activeWorldId, 'desert_oasis');

      final flowersOnly = sync(0, sets: 20);
      expect(flowersOnly.save.unlockedWorldIds, {
        'desert_oasis',
        'mountain_valley',
        'emerald_forest',
      });
      expect(flowersOnly.save.completions, isEmpty);
      expect(flowersOnly.save.activeWorldId, 'desert_oasis');
    });

    test('repeated syncs do not duplicate flower rewards or unlocks', () {
      final first = sync(0, sets: 10);
      final second = sync(0, sets: 10, save: first.save);
      expect(second.save.tasbeehSetsHighWater, 10);
      expect(second.save.unlockedWorldIds, first.save.unlockedWorldIds);
      expect(
        GardenSceneData.fromSave(second.save, firstGardenWorld).flowers,
        10,
      );
    });
    test('multiple worlds completing together queue in world order', () {
      final result = sync(25, sets: 20, suppress: true);
      expect(result.save.completions.keys, ['desert_oasis', 'mountain_valley']);
      expect(result.save.activeWorldId, 'emerald_forest');
      expect(result.save.pendingCelebrations, isEmpty);
      expect(result.save.completions['desert_oasis']!.completedAt, isNull);
      expect(result.save.completions['desert_oasis']!.migrated, true);
    });

    test('progress is monotonic when stats regress', () {
      final high = sync(30, sets: 20, suppress: true);
      expect(high.save.completions.length, 2);
      final low = sync(0, sets: 0, save: high.save);
      expect(low.newlyCompleted, isEmpty);
      expect(low.save.activeDaysHighWater, 30);
      expect(low.save.completions.length, 2);
      expect(low.save.unlockedWorldIds, contains('emerald_forest'));
      expect(low.save.activeWorldId, 'emerald_forest');
      expect(low.save.pendingCelebrations, isEmpty);
    });

    test('legacy unlocked ids are preserved without new grants', () {
      final legacy = GardenSave.empty().copyWith(
        activeDaysHighWater: 70,
        activeWorldId: 'snow_garden',
        unlockedWorldIds: {'desert_oasis', 'mountain_valley', 'snow_garden'},
        legacySeeded: true,
      );
      final result = sync(70, sets: 0, save: legacy, suppress: true);
      expect(result.save.unlockedWorldIds, contains('snow_garden'));
      expect(result.save.unlockedWorldIds, isNot(contains('emerald_forest')));
      expect(result.save.completions.keys, ['desert_oasis', 'mountain_valley']);
      expect(result.save.activeWorldId, 'snow_garden');
    });
    test('legacy migration suppresses celebrations and fake dates', () {
      final result = sync(70, sets: 50, suppress: true);
      expect(result.queuedCelebrations, isEmpty);
      expect(result.save.pendingCelebrations, isEmpty);
      expect(result.save.completions.length, 4);
      for (final completion in result.save.completions.values) {
        expect(completion.completedAt, isNull);
        expect(completion.migrated, true);
      }
      expect(result.save.activeWorldId, 'snow_garden');
      expect(result.save.legacySeeded, true);
    });

    test('a completed final world keeps the last world active', () {
      final result = sync(140, sets: 50, suppress: true);
      expect(result.save.completions.length, 6);
      expect(result.save.activeWorldId, 'coastal_garden');
    });

    test('scene data reflects stage, flowers and fireflies', () {
      final result = sync(
        17,
        sets: 12,
        best: 7,
        save: GardenSave.empty().copyWith(
          legacySeeded: true,
          activeDaysHighWater: 12,
          unlockedWorldIds: {'desert_oasis', 'mountain_valley'},
          activeWorldId: 'mountain_valley',
        ),
        suppress: true,
      );
      final mountain = gardenWorldFor('mountain_valley')!;
      final scene = GardenSceneData.fromSave(result.save, mountain);
      expect(scene.stage, 1);
      expect(scene.complete, false);
      expect(scene.flowers, 10);
      expect(scene.flowerDensity, 3);
      expect(scene.fireflies, 1);
      expect(scene.tasbeehTier, 1);
      expect(scene.streakTier, 1);

      final desert = gardenWorldFor('desert_oasis')!;
      final completeScene = GardenSceneData.fromSave(result.save, desert);
      expect(completeScene.stage, 3);
      expect(completeScene.complete, true);
    });
  });

  group('Garden save serialization', () {
    test('round-trips versioned state and tolerates malformed fields', () {
      const save = GardenSave(
        version: 1,
        activeWorldId: 'mountain_valley',
        unlockedWorldIds: {'desert_oasis', 'mountain_valley'},
        completions: {
          'desert_oasis': GardenCompletion(
            worldId: 'desert_oasis',
            completedAt: null,
            activeDays: 12,
            tasbeehSets: 4,
            bestStreak: 3,
            migrated: true,
          ),
        },
        activeDaysHighWater: 12,
        tasbeehSetsHighWater: 4,
        bestStreakHighWater: 3,
        pendingCelebrations: [],
        legacySeeded: true,
      );
      final roundTrip = GardenSave.fromJson(
        jsonDecode(jsonEncode(save.toJson())) as Map<String, dynamic>,
      );
      expect(roundTrip.activeWorldId, 'mountain_valley');
      expect(roundTrip.unlockedWorldIds, contains('desert_oasis'));
      expect(roundTrip.completions['desert_oasis']!.completedAt, isNull);
      expect(roundTrip.activeDaysHighWater, 12);

      final malformed = GardenSave.fromJson({
        'version': 'oops',
        'active': '',
        'unlocked': ['desert_oasis', null, 7],
        'completed': {
          'desert_oasis': 'not-a-map',
          'mountain_valley': {'at': 'bad-date', 'days': -4},
        },
        'days': -2,
        'sets': 'x',
        'pending': [null, 'desert_oasis'],
        'legacySeeded': 'yes',
      });
      expect(malformed.activeWorldId, isNull);
      expect(malformed.unlockedWorldIds, {'desert_oasis', '7'});
      expect(malformed.completions.length, 1);
      expect(malformed.completions['mountain_valley']!.completedAt, isNull);
      expect(malformed.activeDaysHighWater, 0);
      expect(malformed.tasbeehSetsHighWater, 0);
      expect(malformed.pendingCelebrations, ['desert_oasis']);
      expect(malformed.legacySeeded, false);
    });
  });

  group('GardenProgressionService persistence', () {
    final garden = GardenProgressionService.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await garden.resetForTesting();
    });

    test('first sync seeds legacy progress without celebrations', () async {
      final result = await garden.sync(
        activeDays: 12,
        tasbeehSets: 15,
        bestStreak: 8,
        now: fixedNow,
      );
      expect(result.newlyCompleted.map((c) => c.worldId), ['desert_oasis']);
      expect(garden.save.pendingCelebrations, isEmpty);
      expect(garden.save.completions['desert_oasis']!.completedAt, isNull);
      expect(garden.save.activeWorldId, 'mountain_valley');

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(GardenProgressionService.storageKey);
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, dynamic>;
      expect(decoded['version'], 1);
      expect(decoded['legacySeeded'], true);

      final second = await garden.sync(
        activeDays: 25,
        tasbeehSets: 15,
        bestStreak: 8,
        now: fixedNow,
      );
      expect(second.newlyCompleted.map((c) => c.worldId), ['mountain_valley']);
      expect(garden.save.pendingCelebrations, ['mountain_valley']);
      expect(garden.save.completions['mountain_valley']!.completedAt, fixedNow);
    });

    test('celebration acknowledgement is idempotent and persisted', () async {
      await garden.sync(
        activeDays: 10,
        tasbeehSets: 10,
        bestStreak: 0,
        now: fixedNow,
      );
      await garden.sync(
        activeDays: 25,
        tasbeehSets: 10,
        bestStreak: 0,
        now: fixedNow,
      );
      expect(garden.save.pendingCelebrations, ['mountain_valley']);

      await garden.acknowledgeCelebration('mountain_valley');
      await garden.acknowledgeCelebration('mountain_valley');
      expect(garden.save.pendingCelebrations, isEmpty);

      await garden.reload();
      expect(garden.save.pendingCelebrations, isEmpty);
      expect(garden.save.isCompleted('mountain_valley'), true);
    });

    test(
      'corrupt Garden state recovers safely and preserves stats key',
      () async {
        SharedPreferences.setMockInitialValues({
          'sajda_stats_v1': '{"days":{},"tasbeeh":3}',
          GardenProgressionService.storageKey: '{not json',
        });
        await garden.resetForTesting();
        expect(garden.loaded, true);
        expect(garden.save.completions, isEmpty);

        final result = await garden.sync(
          activeDays: 25,
          tasbeehSets: 3,
          bestStreak: 0,
          now: fixedNow,
        );
        expect(result.save.completions.length, 1);
        expect(result.save.pendingCelebrations, isEmpty);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('sajda_stats_v1'), '{"days":{},"tasbeeh":3}');
        expect(prefs.getString(GardenProgressionService.storageKey), isNotNull);
      },
    );

    test('setActiveWorld only accepts unlocked worlds', () async {
      await garden.sync(
        activeDays: 12,
        tasbeehSets: 0,
        bestStreak: 0,
        now: fixedNow,
      );
      await garden.setActiveWorld('mountain_valley');
      await garden.setActiveWorld('snow_garden');
      expect(garden.save.activeWorldId, 'desert_oasis');
      await garden.setActiveWorld('desert_oasis');
      expect(garden.save.activeWorldId, 'desert_oasis');
    });
  });
}
