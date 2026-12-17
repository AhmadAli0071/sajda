import 'dart:math' as math;

const int gardenSchemaVersion = 2;

const int gardenTreesTarget = 10;
const int gardenFlowersTarget = 15;
const int gardenBirdsTarget = 5;
const int gardenAnimalsTarget = 3;

const int gardenFlowerSetCost = 10;
const int gardenBirdSetCost = 12;
const int gardenAnimalSetCost = 15;

const int gardenFireflyStreak = 7;
const int gardenMaxFireflies = 9;

enum GardenPhase { simple, moderate, immersive }

class GardenWorld {
  final String id;
  final String nameEn;
  final String nameUr;
  final String descriptionEn;
  final String descriptionUr;
  final GardenPhase phase;
  final int requiredTrees;
  final int requiredFlowers;
  final int requiredBirds;
  final int requiredAnimals;

  const GardenWorld({
    required this.id,
    required this.nameEn,
    required this.nameUr,
    required this.descriptionEn,
    required this.descriptionUr,
    required this.phase,
    this.requiredTrees = gardenTreesTarget,
    this.requiredFlowers = gardenFlowersTarget,
    this.requiredBirds = 0,
    this.requiredAnimals = 0,
  });

  bool get requiresBirds => requiredBirds > 0;

  bool get requiresAnimals => requiredAnimals > 0;

  int get totalRequiredElements =>
      requiredTrees + requiredFlowers + requiredBirds + requiredAnimals;

  bool isCompleteWith(GardenProgress progress) =>
      progress.trees >= requiredTrees &&
      progress.flowers >= requiredFlowers &&
      progress.birds >= requiredBirds &&
      progress.animals >= requiredAnimals;

  double progressOf(GardenProgress progress) {
    final total = totalRequiredElements;
    if (total <= 0) return 1;
    final earned =
        math.min(progress.trees, requiredTrees) +
        math.min(progress.flowers, requiredFlowers) +
        math.min(progress.birds, requiredBirds) +
        math.min(progress.animals, requiredAnimals);
    return (earned / total).clamp(0.0, 1.0);
  }
}

class GardenProgress {
  final int trees;
  final int flowers;
  final int birds;
  final int animals;

  const GardenProgress({
    this.trees = 0,
    this.flowers = 0,
    this.birds = 0,
    this.animals = 0,
  });

  static const empty = GardenProgress();

  Map<String, dynamic> toJson() => {
    'trees': trees,
    'flowers': flowers,
    'birds': birds,
    'animals': animals,
  };

  factory GardenProgress.fromJson(Map<String, dynamic> json) => GardenProgress(
    trees: _safeInt(json['trees']),
    flowers: _safeInt(json['flowers']),
    birds: _safeInt(json['birds']),
    animals: _safeInt(json['animals']),
  );

  GardenProgress copyWith({
    int? trees,
    int? flowers,
    int? birds,
    int? animals,
  }) => GardenProgress(
    trees: trees ?? this.trees,
    flowers: flowers ?? this.flowers,
    birds: birds ?? this.birds,
    animals: animals ?? this.animals,
  );

  @override
  bool operator ==(Object other) =>
      other is GardenProgress &&
      other.trees == trees &&
      other.flowers == flowers &&
      other.birds == birds &&
      other.animals == animals;

  @override
  int get hashCode => Object.hash(trees, flowers, birds, animals);
}

String gardenPhaseName(GardenPhase phase, bool isUrdu) {
  switch (phase) {
    case GardenPhase.simple:
      return isUrdu ? 'سادہ' : 'Simple';
    case GardenPhase.moderate:
      return isUrdu ? 'درمیانہ' : 'Moderate';
    case GardenPhase.immersive:
      return isUrdu ? 'مکمل' : 'Immersive';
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
  final Map<String, GardenProgress> progress;
  final Map<String, GardenCompletion> completions;
  final int activeDaysHighWater;
  final int tasbeehSetsHighWater;
  final int bestStreakHighWater;
  final int currentStreak;
  final List<String> pendingCelebrations;
  final bool legacySeeded;

  /// Whether the user has explicitly started their garden. Until [started]
  /// is true no progress is allocated — a fresh install with a long prayer
  /// streak must not open the Garden to a forest it never grew.
  final bool started;

  /// Lifetime stats captured the moment the garden was started. Garden
  /// growth counts only what happens *after* the start line.
  final int daysBaseline;
  final int setsBaseline;

  const GardenSave({
    required this.version,
    required this.activeWorldId,
    required this.unlockedWorldIds,
    required this.progress,
    required this.completions,
    required this.activeDaysHighWater,
    required this.tasbeehSetsHighWater,
    required this.bestStreakHighWater,
    required this.currentStreak,
    required this.pendingCelebrations,
    required this.legacySeeded,
    required this.started,
    required this.daysBaseline,
    required this.setsBaseline,
  });

  factory GardenSave.empty() => const GardenSave(
    version: gardenSchemaVersion,
    activeWorldId: null,
    unlockedWorldIds: {},
    progress: {},
    completions: {},
    activeDaysHighWater: 0,
    tasbeehSetsHighWater: 0,
    bestStreakHighWater: 0,
    currentStreak: 0,
    pendingCelebrations: [],
    legacySeeded: false,
    started: false,
    daysBaseline: 0,
    setsBaseline: 0,
  );

  bool isCompleted(String worldId) => completions.containsKey(worldId);

  bool isUnlocked(String worldId) =>
      unlockedWorldIds.contains(worldId) || isCompleted(worldId);

  GardenProgress progressOf(String worldId) =>
      progress[worldId] ?? GardenProgress.empty;

  static const Object _unset = Object();

  GardenSave copyWith({
    int? version,
    Object? activeWorldId = _unset,
    Set<String>? unlockedWorldIds,
    Map<String, GardenProgress>? progress,
    Map<String, GardenCompletion>? completions,
    int? activeDaysHighWater,
    int? tasbeehSetsHighWater,
    int? bestStreakHighWater,
    int? currentStreak,
    List<String>? pendingCelebrations,
    bool? legacySeeded,
    bool? started,
    int? daysBaseline,
    int? setsBaseline,
  }) {
    return GardenSave(
      version: version ?? this.version,
      activeWorldId: identical(activeWorldId, _unset)
          ? this.activeWorldId
          : activeWorldId as String?,
      unlockedWorldIds: unlockedWorldIds ?? this.unlockedWorldIds,
      progress: progress ?? this.progress,
      completions: completions ?? this.completions,
      activeDaysHighWater: activeDaysHighWater ?? this.activeDaysHighWater,
      tasbeehSetsHighWater: tasbeehSetsHighWater ?? this.tasbeehSetsHighWater,
      bestStreakHighWater: bestStreakHighWater ?? this.bestStreakHighWater,
      currentStreak: currentStreak ?? this.currentStreak,
      pendingCelebrations: pendingCelebrations ?? this.pendingCelebrations,
      legacySeeded: legacySeeded ?? this.legacySeeded,
      started: started ?? this.started,
      daysBaseline: daysBaseline ?? this.daysBaseline,
      setsBaseline: setsBaseline ?? this.setsBaseline,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'active': activeWorldId,
    'unlocked': unlockedWorldIds.toList()..sort(),
    'progress': {
      for (final entry in progress.entries) entry.key: entry.value.toJson(),
    },
    'completed': {
      for (final entry in completions.entries) entry.key: entry.value.toJson(),
    },
    'days': activeDaysHighWater,
    'sets': tasbeehSetsHighWater,
    'best': bestStreakHighWater,
    'streak': currentStreak,
    'pending': pendingCelebrations,
    'legacySeeded': legacySeeded,
    'started': started,
    'day0': daysBaseline,
    'set0': setsBaseline,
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
    final progress = <String, GardenProgress>{};
    final rawProgress = json['progress'];
    if (rawProgress is Map) {
      for (final entry in rawProgress.entries) {
        final value = entry.value;
        if (value is Map) {
          progress[entry.key.toString()] = GardenProgress.fromJson(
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
      progress: progress,
      completions: completed,
      activeDaysHighWater: _safeInt(json['days']),
      tasbeehSetsHighWater: _safeInt(json['sets']),
      bestStreakHighWater: _safeInt(json['best']),
      currentStreak: _safeInt(json['streak']),
      pendingCelebrations: pending,
      legacySeeded: json['legacySeeded'] == true,
      // Saves written before this schema existed only exist because the
      // user opened the Garden — those gardens are already running.
      started: json['started'] != false,
      daysBaseline: _safeInt(json['day0']),
      setsBaseline: _safeInt(json['set0']),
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

class GardenAllocation {
  final Map<String, GardenProgress> progress;
  final Set<String> unlockedWorldIds;
  final Map<String, GardenCompletion> completions;
  final List<GardenCompletion> newlyCompleted;
  final String? activeWorldId;

  const GardenAllocation({
    required this.progress,
    required this.unlockedWorldIds,
    required this.completions,
    required this.newlyCompleted,
    required this.activeWorldId,
  });
}

GardenAllocation allocateGardenProgress({
  required List<GardenWorld> worlds,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  required DateTime now,
  bool suppressCelebrations = false,
  Map<String, GardenCompletion> existingCompletions = const {},
}) {
  final progress = <String, GardenProgress>{};
  final unlocked = <String>{};
  final completions = <String, GardenCompletion>{};
  final newlyCompleted = <GardenCompletion>[];
  var dayBudget = math.max(0, activeDays);
  var setBudget = math.max(0, tasbeehSets);
  String? activeWorldId;

  if (worlds.isEmpty) {
    return GardenAllocation(
      progress: progress,
      unlockedWorldIds: unlocked,
      completions: completions,
      newlyCompleted: newlyCompleted,
      activeWorldId: null,
    );
  }

  unlocked.add(worlds.first.id);

  for (var index = 0; index < worlds.length; index++) {
    final world = worlds[index];
    final trees = math.min(world.requiredTrees, dayBudget);
    dayBudget -= trees;
    final flowers = math.min(world.requiredFlowers, setBudget ~/ gardenFlowerSetCost);
    setBudget -= flowers * gardenFlowerSetCost;
    final birds = math.min(world.requiredBirds, setBudget ~/ gardenBirdSetCost);
    setBudget -= birds * gardenBirdSetCost;
    final animals = math.min(
      world.requiredAnimals,
      setBudget ~/ gardenAnimalSetCost,
    );
    setBudget -= animals * gardenAnimalSetCost;

    final worldProgress = GardenProgress(
      trees: trees,
      flowers: flowers,
      birds: birds,
      animals: animals,
    );
    progress[world.id] = worldProgress;
    final complete = world.isCompleteWith(worldProgress);
    if (!complete) {
      activeWorldId = world.id;
      break;
    }

    final existing = existingCompletions[world.id];
    final completion =
        existing ??
        GardenCompletion(
          worldId: world.id,
          completedAt: suppressCelebrations ? null : now,
          activeDays: activeDays,
          tasbeehSets: tasbeehSets,
          bestStreak: bestStreak,
          migrated: suppressCelebrations,
        );
    completions[world.id] = completion;
    if (existing == null) newlyCompleted.add(completion);
    if (index + 1 < worlds.length) {
      unlocked.add(worlds[index + 1].id);
    } else {
      activeWorldId = world.id;
    }
  }

  activeWorldId ??= worlds.last.id;

  return GardenAllocation(
    progress: progress,
    unlockedWorldIds: unlocked,
    completions: completions,
    newlyCompleted: newlyCompleted,
    activeWorldId: activeWorldId,
  );
}

GardenSyncResult reconcileGarden({
  required GardenSave save,
  required List<GardenWorld> worlds,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  int currentStreak = 0,
  required DateTime now,
  bool suppressCelebrations = false,
}) {
  // Growth only ever counts what happened after the garden was started:
  // the baselines are the lifetime stats captured on start day.
  final days = math.max(
    save.activeDaysHighWater,
    math.max(0, activeDays - save.daysBaseline),
  );
  final sets = math.max(
    save.tasbeehSetsHighWater,
    math.max(0, tasbeehSets - save.setsBaseline),
  );
  final best = math.max(save.bestStreakHighWater, math.max(0, bestStreak));
  final streak = math.max(0, currentStreak);
  final migrating = save.version < gardenSchemaVersion;
  final existing = migrating
      ? const <String, GardenCompletion>{}
      : save.completions;

  final allocation = allocateGardenProgress(
    worlds: worlds,
    activeDays: days,
    tasbeehSets: sets,
    bestStreak: best,
    now: now,
    suppressCelebrations: suppressCelebrations,
    existingCompletions: existing,
  );

  final knownIds = worlds.map((w) => w.id).toSet();
  final pending = save.pendingCelebrations
      .where(knownIds.contains)
      .toList(growable: true);
  final queued = <String>[];
  if (!suppressCelebrations) {
    for (final completion in allocation.newlyCompleted) {
      if (!pending.contains(completion.worldId)) {
        pending.add(completion.worldId);
        queued.add(completion.worldId);
      }
    }
  }

  final completions = <String, GardenCompletion>{};
  for (final entry in allocation.completions.entries) {
    completions[entry.key] = existing[entry.key] ?? entry.value;
  }

  return GardenSyncResult(
    save: save.copyWith(
      version: gardenSchemaVersion,
      activeWorldId: allocation.activeWorldId,
      unlockedWorldIds: allocation.unlockedWorldIds,
      progress: allocation.progress,
      completions: completions,
      activeDaysHighWater: days,
      tasbeehSetsHighWater: sets,
      bestStreakHighWater: best,
      currentStreak: streak,
      pendingCelebrations: pending,
      legacySeeded: true,
    ),
    newlyCompleted: allocation.newlyCompleted,
    queuedCelebrations: queued,
  );
}

int gardenFireflies(int currentStreak) {
  if (currentStreak < gardenFireflyStreak) return 0;
  return (1 + (currentStreak - gardenFireflyStreak) ~/ gardenFireflyStreak).clamp(1, gardenMaxFireflies);
}

class GardenSceneData {
  final String worldId;
  final GardenProgress progress;
  final int fireflies;
  final bool complete;
  final int stage;

  const GardenSceneData({
    required this.worldId,
    required this.progress,
    required this.fireflies,
    required this.complete,
    required this.stage,
  });

  /// [streakOverride] lets the caller supply the LIVE streak when it is
  /// fresher than the stored copy, so fireflies never render stale.
  factory GardenSceneData.fromSave(
    GardenSave save,
    GardenWorld world, {
    int? streakOverride,
  }) {
    final completed = save.isCompleted(world.id);
    final progress = completed
        ? GardenProgress(
            trees: world.requiredTrees,
            flowers: world.requiredFlowers,
            birds: world.requiredBirds,
            animals: world.requiredAnimals,
          )
        : save.progressOf(world.id);
    final active = save.activeWorldId == world.id;
    final fireflies = active
        ? gardenFireflies(streakOverride ?? save.currentStreak)
        : 0;
    final fraction = world.progressOf(progress);
    return GardenSceneData(
      worldId: world.id,
      progress: progress,
      fireflies: fireflies,
      complete: completed,
      stage: (fraction * 3).floor().clamp(0, 3),
    );
  }

  int get trees => progress.trees;

  int get flowers => progress.flowers;

  int get birds => progress.birds;

  int get animals => progress.animals;

  @override
  bool operator ==(Object other) =>
      other is GardenSceneData &&
      other.worldId == worldId &&
      other.progress == progress &&
      other.fireflies == fireflies &&
      other.complete == complete &&
      other.stage == stage;

  @override
  int get hashCode => Object.hash(worldId, progress, fireflies, complete, stage);
}

int _safeInt(Object? value, [int fallback = 0]) {
  if (value is num) {
    final intValue = value.toInt();
    return intValue < 0 ? 0 : intValue;
  }
  return fallback;
}
