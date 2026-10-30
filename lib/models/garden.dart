import 'dart:math' as math;

/// Versioned on-device model for the Prayer Garden journey.
///
/// Progression is derived from the authoritative stats in
/// `SajdaStatsService`; this model only stores high-water marks and
/// completion/collection metadata so earned progress can never regress.

const int gardenSchemaVersion = 1;

/// Extra tasbeeh milestones (completed sets) used for decorative bonuses.
const List<int> gardenTasbeehMilestones = [10, 50, 150, 400, 1000];

/// Best-streak milestones used for atmospheric bonuses.
const List<int> gardenStreakMilestones = [7, 30, 100];

int gardenTasbeehTier(int sets) {
  var tier = 0;
  for (final milestone in gardenTasbeehMilestones) {
    if (sets >= milestone) tier++;
  }
  return tier;
}

int gardenStreakTier(int bestStreak) {
  var tier = 0;
  for (final milestone in gardenStreakMilestones) {
    if (bestStreak >= milestone) tier++;
  }
  return tier;
}

/// Flower balance earned from completed tasbeeh sets.
///
/// Every ten completed sets add ten flowers. The balance is capped at 100 for
/// rewards/unlocks, while the underlying set history stays uncapped.
int gardenFlowerBalance(int sets) =>
    math.min((sets ~/ 10) * 10, gardenFlowerLimit);

/// Backwards-compatible name for [gardenFlowerBalance].
int gardenFlowerBonus(int sets) => gardenFlowerBalance(sets);

const int gardenFlowerLimit = 100;

/// A compact visual density for the procedural scene. The full 0–100 balance
/// is the reward currency; the artwork uses at most 24 extra blooms so dense
/// gardens stay readable.
int gardenFlowerDensity(int flowers) {
  if (flowers <= 0) return 0;
  return ((flowers / gardenFlowerLimit) * 24).ceil().clamp(1, 24);
}

/// Legacy fireflies used `ceil(best/7)` behind a `>= 7` gate; keep the
/// visible behaviour while making the earned tiers explicit.
int gardenFireflies(int bestStreak) {
  if (bestStreak < gardenStreakMilestones.first) return 0;
  return (bestStreak ~/ gardenStreakMilestones.first).clamp(1, 9);
}

class GardenWorld {
  final String id;
  final String nameEn;
  final String nameUr;
  final String descriptionEn;
  final String descriptionUr;

  /// Flowers required to enter this world. Active prayer days grow the
  /// current world but never unlock a new one.
  final int unlockFlowers;

  /// Four absolute active-day thresholds: beginning, growing, flourishing,
  /// complete. Must be ascending.
  final List<int> stageActiveDays;

  const GardenWorld({
    required this.id,
    required this.nameEn,
    required this.nameUr,
    required this.descriptionEn,
    required this.descriptionUr,
    required this.unlockFlowers,
    required this.stageActiveDays,
  });

  int get completeActiveDays => stageActiveDays.last;

  bool isUnlockedAtFlowers(int flowers) => flowers >= unlockFlowers;

  double unlockProgressAt(int flowers) {
    if (unlockFlowers <= 0) return 1;
    return (flowers / unlockFlowers).clamp(0.0, 1.0);
  }

  int stageIndexAt(int activeDays) {
    var stage = 0;
    for (var i = 0; i < stageActiveDays.length; i++) {
      if (activeDays >= stageActiveDays[i]) stage = i;
    }
    return stage;
  }

  double progressAt(int activeDays) {
    final firstStage = stageActiveDays.first;
    final span = completeActiveDays - firstStage;
    if (span <= 0) return activeDays >= completeActiveDays ? 1 : 0;
    return ((activeDays - firstStage) / span).clamp(0.0, 1.0);
  }

  /// Next active-day threshold after [activeDays], or null once complete.
  int? nextThresholdAfter(int activeDays) {
    for (final threshold in stageActiveDays) {
      if (activeDays < threshold) return threshold;
    }
    return null;
  }
}

String gardenStageName(int stage, bool isUrdu) {
  switch (stage) {
    case 0:
      return isUrdu ? 'ابتدا' : 'Beginning';
    case 1:
      return isUrdu ? 'نشوونما' : 'Growing';
    case 2:
      return isUrdu ? 'بہار' : 'Flourishing';
    default:
      return isUrdu ? 'مکمل' : 'Complete';
  }
}

class GardenCompletion {
  final String worldId;
  final DateTime? completedAt;
  final int activeDays;
  final int tasbeehSets;
  final int bestStreak;
  final bool migrated;

  const GardenCompletion({
    required this.worldId,
    this.completedAt,
    required this.activeDays,
    required this.tasbeehSets,
    required this.bestStreak,
    this.migrated = false,
  });

  Map<String, dynamic> toJson() => {
    'at': completedAt?.toIso8601String(),
    'days': activeDays,
    'sets': tasbeehSets,
    'best': bestStreak,
    'migrated': migrated,
  };

  factory GardenCompletion.fromJson(String worldId, Map<String, dynamic> json) {
    return GardenCompletion(
      worldId: worldId,
      completedAt: DateTime.tryParse(json['at']?.toString() ?? ''),
      activeDays: _safeInt(json['days']),
      tasbeehSets: _safeInt(json['sets']),
      bestStreak: _safeInt(json['best']),
      migrated: json['migrated'] == true,
    );
  }
}

class GardenSave {
  final int version;
  final String? activeWorldId;
  final Set<String> unlockedWorldIds;
  final Map<String, GardenCompletion> completions;
  final int activeDaysHighWater;
  final int tasbeehSetsHighWater;
  final int bestStreakHighWater;
  final List<String> pendingCelebrations;
  final bool legacySeeded;

  const GardenSave({
    required this.version,
    required this.activeWorldId,
    required this.unlockedWorldIds,
    required this.completions,
    required this.activeDaysHighWater,
    required this.tasbeehSetsHighWater,
    required this.bestStreakHighWater,
    required this.pendingCelebrations,
    required this.legacySeeded,
  });

  factory GardenSave.empty() => const GardenSave(
    version: gardenSchemaVersion,
    activeWorldId: null,
    unlockedWorldIds: {},
    completions: {},
    activeDaysHighWater: 0,
    tasbeehSetsHighWater: 0,
    bestStreakHighWater: 0,
    pendingCelebrations: [],
    legacySeeded: false,
  );

  bool isCompleted(String worldId) => completions.containsKey(worldId);

  bool isUnlocked(String worldId) =>
      unlockedWorldIds.contains(worldId) || isCompleted(worldId);

  static const Object _unset = Object();

  GardenSave copyWith({
    int? version,
    Object? activeWorldId = _unset,
    Set<String>? unlockedWorldIds,
    Map<String, GardenCompletion>? completions,
    int? activeDaysHighWater,
    int? tasbeehSetsHighWater,
    int? bestStreakHighWater,
    List<String>? pendingCelebrations,
    bool? legacySeeded,
  }) {
    return GardenSave(
      version: version ?? this.version,
      activeWorldId: identical(activeWorldId, _unset)
          ? this.activeWorldId
          : activeWorldId as String?,
      unlockedWorldIds: unlockedWorldIds ?? this.unlockedWorldIds,
      completions: completions ?? this.completions,
      activeDaysHighWater: activeDaysHighWater ?? this.activeDaysHighWater,
      tasbeehSetsHighWater: tasbeehSetsHighWater ?? this.tasbeehSetsHighWater,
      bestStreakHighWater: bestStreakHighWater ?? this.bestStreakHighWater,
      pendingCelebrations: pendingCelebrations ?? this.pendingCelebrations,
      legacySeeded: legacySeeded ?? this.legacySeeded,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'active': activeWorldId,
    'unlocked': unlockedWorldIds.toList()..sort(),
    'completed': {
      for (final entry in completions.entries) entry.key: entry.value.toJson(),
    },
    'days': activeDaysHighWater,
    'sets': tasbeehSetsHighWater,
    'best': bestStreakHighWater,
    'pending': pendingCelebrations,
    'legacySeeded': legacySeeded,
  };

  factory GardenSave.fromJson(Map<String, dynamic> json) {
    final completed = <String, GardenCompletion>{};
    final rawCompleted = json['completed'];
    if (rawCompleted is Map) {
      for (final entry in rawCompleted.entries) {
        final value = entry.value;
        if (value is Map) {
          completed[entry.key.toString()] = GardenCompletion.fromJson(
            entry.key.toString(),
            Map<String, dynamic>.from(value),
          );
        }
      }
    }
    final rawUnlocked = json['unlocked'];
    final unlocked = <String>{};
    if (rawUnlocked is List) {
      for (final id in rawUnlocked) {
        if (id != null && id.toString().isNotEmpty) unlocked.add(id.toString());
      }
    }
    final rawPending = json['pending'];
    final pending = <String>[];
    if (rawPending is List) {
      for (final id in rawPending) {
        if (id != null && id.toString().isNotEmpty) pending.add(id.toString());
      }
    }
    final active = json['active']?.toString();
    return GardenSave(
      version: _safeInt(json['version'], gardenSchemaVersion),
      activeWorldId: (active == null || active.isEmpty) ? null : active,
      unlockedWorldIds: unlocked,
      completions: completed,
      activeDaysHighWater: _safeInt(json['days']),
      tasbeehSetsHighWater: _safeInt(json['sets']),
      bestStreakHighWater: _safeInt(json['best']),
      pendingCelebrations: pending,
      legacySeeded: json['legacySeeded'] == true,
    );
  }
}

class GardenSyncResult {
  final GardenSave save;
  final List<GardenCompletion> newlyCompleted;
  final List<String> queuedCelebrations;

  const GardenSyncResult({
    required this.save,
    required this.newlyCompleted,
    required this.queuedCelebrations,
  });
}

/// Pure, idempotent reconciliation of persisted Garden state against the
/// authoritative stats snapshot.
///
/// - High-water marks make progression monotonic.
/// - Worlds complete once, in order, and completion records are never removed.
/// - [suppressCelebrations] is used for legacy seeding/corrupt-state recovery
///   so existing progress is preserved without replaying a burst of modals.
GardenSyncResult reconcileGarden({
  required GardenSave save,
  required List<GardenWorld> worlds,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  required DateTime now,
  bool suppressCelebrations = false,
}) {
  final days = math.max(save.activeDaysHighWater, math.max(0, activeDays));
  final sets = math.max(save.tasbeehSetsHighWater, math.max(0, tasbeehSets));
  final best = math.max(save.bestStreakHighWater, math.max(0, bestStreak));
  final flowers = gardenFlowerBalance(sets);

  final unlocked = <String>{...save.unlockedWorldIds, ...save.completions.keys};
  for (final world in worlds) {
    if (world.isUnlockedAtFlowers(flowers)) unlocked.add(world.id);
  }

  final completions = Map<String, GardenCompletion>.from(save.completions);
  final newlyCompleted = <GardenCompletion>[];
  for (final world in worlds) {
    if (!unlocked.contains(world.id)) continue;
    if (days < world.completeActiveDays) continue;
    if (completions.containsKey(world.id)) continue;
    final completion = GardenCompletion(
      worldId: world.id,
      completedAt: suppressCelebrations ? null : now,
      activeDays: days,
      tasbeehSets: sets,
      bestStreak: best,
      migrated: suppressCelebrations,
    );
    completions[world.id] = completion;
    unlocked.add(world.id);
    newlyCompleted.add(completion);
  }

  final knownIds = worlds.map((w) => w.id).toSet();
  final pending = save.pendingCelebrations
      .where(knownIds.contains)
      .toList(growable: true);
  final queued = <String>[];
  if (!suppressCelebrations) {
    for (final completion in newlyCompleted) {
      if (!pending.contains(completion.worldId)) {
        pending.add(completion.worldId);
        queued.add(completion.worldId);
      }
    }
  }

  String? activeWorldId = save.activeWorldId;
  final activeValid =
      activeWorldId != null &&
      unlocked.contains(activeWorldId) &&
      !completions.containsKey(activeWorldId);
  if (!activeValid) {
    GardenWorld? next;
    for (final world in worlds) {
      if (unlocked.contains(world.id) && !completions.containsKey(world.id)) {
        next = world;
        break;
      }
    }
    if (next != null) {
      activeWorldId = next.id;
    } else {
      for (final world in worlds) {
        if (unlocked.contains(world.id)) activeWorldId = world.id;
      }
    }
  }

  return GardenSyncResult(
    save: save.copyWith(
      version: gardenSchemaVersion,
      activeWorldId: activeWorldId,
      unlockedWorldIds: unlocked,
      completions: completions,
      activeDaysHighWater: days,
      tasbeehSetsHighWater: sets,
      bestStreakHighWater: best,
      pendingCelebrations: pending,
      legacySeeded: true,
    ),
    newlyCompleted: newlyCompleted,
    queuedCelebrations: queued,
  );
}

/// Deterministic scene inputs shared by the live Garden, collection previews
/// and exported images. Animation phase is deliberately not part of this
/// model.
class GardenSceneData {
  final String worldId;
  final int stage;
  final bool complete;
  final int flowers;
  final int fireflies;
  final int tasbeehTier;
  final int streakTier;

  const GardenSceneData({
    required this.worldId,
    required this.stage,
    required this.complete,
    required this.flowers,
    required this.fireflies,
    required this.tasbeehTier,
    required this.streakTier,
  });

  factory GardenSceneData.fromSave(GardenSave save, GardenWorld world) {
    final completed = save.isCompleted(world.id);
    final stage = completed ? 3 : world.stageIndexAt(save.activeDaysHighWater);
    final flowers = gardenFlowerBalance(save.tasbeehSetsHighWater);
    return GardenSceneData(
      worldId: world.id,
      stage: stage,
      complete: completed,
      flowers: flowers,
      fireflies: gardenFireflies(save.bestStreakHighWater),
      tasbeehTier: gardenTasbeehTier(save.tasbeehSetsHighWater),
      streakTier: gardenStreakTier(save.bestStreakHighWater),
    );
  }

  int get flowerDensity => gardenFlowerDensity(flowers);

  @override
  bool operator ==(Object other) =>
      other is GardenSceneData &&
      other.worldId == worldId &&
      other.stage == stage &&
      other.complete == complete &&
      other.flowers == flowers &&
      other.fireflies == fireflies &&
      other.tasbeehTier == tasbeehTier &&
      other.streakTier == streakTier;

  @override
  int get hashCode => Object.hash(
    worldId,
    stage,
    complete,
    flowers,
    fireflies,
    tasbeehTier,
    streakTier,
  );
}

int _safeInt(Object? value, [int fallback = 0]) {
  if (value is num) {
    final intValue = value.toInt();
    return intValue < 0 ? 0 : intValue;
  }
  return fallback;
}
