import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/garden_worlds.dart';
import '../models/garden.dart';

/// Persists Garden-only progression under `sajda_garden_v1`.
///
/// `SajdaStatsService` / `sajda_stats_v1` remain the single source of truth
/// for prayer and tasbeeh statistics. This service stores high-water marks,
/// unlock/completion records and the pending-celebration queue so the Garden
/// can never regress and remains available offline.
class GardenProgressionService extends ChangeNotifier {
  GardenProgressionService._();
  static final GardenProgressionService instance = GardenProgressionService._();

  static const storageKey = 'sajda_garden_v1';

  GardenSave _save = GardenSave.empty();
  bool _loaded = false;
  bool _hadStoredState = false;

  GardenSave get save => _save;
  bool get loaded => _loaded;
  GardenWorld? get activeWorld => gardenWorldFor(_save.activeWorldId);

  Future<void> load() async {
    if (_loaded) return;
    await reload();
  }

  @visibleForTesting
  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    var parsed = false;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _save = GardenSave.fromJson(decoded);
          parsed = true;
        }
      } catch (_) {
        // Corrupt Garden cache: treat as legacy recovery rather than crash.
      }
    }
    _hadStoredState = parsed;
    if (!parsed) {
      _save = GardenSave.empty();
    }
    _loaded = true;
    notifyListeners();
  }

  /// Idempotently folds the authoritative stats into the Garden state.
  ///
  /// No-ops until the user has started the Garden ([GardenSave.started]):
  /// a prayer streak earned before the garden exists must not plant trees
  /// the moment the screen is opened.
  ///
  /// [suppressCelebrations] is intentionally automatic on the first valid
  /// sync without stored Garden data: a user upgrading from the derived
  /// legacy garden keeps their progress without a burst of completion modals.
  Future<GardenSyncResult> sync({
    required int activeDays,
    required int tasbeehSets,
    required int bestStreak,
    int currentStreak = 0,
    DateTime? now,
  }) async {
    await load();
    if (!_save.started) {
      return GardenSyncResult(
        save: _save,
        newlyCompleted: const [],
        queuedCelebrations: const [],
      );
    }
    final suppress = !_hadStoredState || _save.version < gardenSchemaVersion;
    final result = reconcileGarden(
      save: _save,
      worlds: gardenWorlds,
      activeDays: activeDays,
      tasbeehSets: tasbeehSets,
      bestStreak: bestStreak,
      currentStreak: currentStreak,
      now: now ?? DateTime.now(),
      suppressCelebrations: suppress,
    );
    await _apply(result.save);
    _hadStoredState = true;
    return result;
  }

  /// Explicitly starts the Garden.
  ///
  /// [activeDays] / [tasbeehSets] are frozen as the baseline: everything
  /// the user already earned stays theirs, but it never plants a single
  /// tree. Growth starts with the prayers completed after this tap.
  Future<void> startGarden({
    required int activeDays,
    required int tasbeehSets,
    int bestStreak = 0,
  }) async {
    await load();
    if (_save.started) return;
    final first = firstGardenWorld;
    await _apply(
      GardenSave.empty().copyWith(
        started: true,
        daysBaseline: activeDays < 0 ? 0 : activeDays,
        setsBaseline: tasbeehSets < 0 ? 0 : tasbeehSets,
        bestStreakHighWater: bestStreak < 0 ? 0 : bestStreak,
        unlockedWorldIds: {first.id},
        activeWorldId: first.id,
      ),
    );
  }

  /// Clears one queued celebration after it has been shown and dismissed.
  /// Calling this twice is safe.
  Future<void> acknowledgeCelebration(String worldId) async {
    await load();
    if (!_save.pendingCelebrations.contains(worldId)) return;
    final pending = _save.pendingCelebrations
        .where((id) => id != worldId)
        .toList(growable: false);
    await _apply(_save.copyWith(pendingCelebrations: pending));
  }

  Future<void> _apply(GardenSave next) async {
    final before = jsonEncode(_save.toJson());
    final after = jsonEncode(next.toJson());
    _save = next;
    if (before == after) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, after);
    notifyListeners();
  }

  /// Test-only helper that mirrors [reload] after replacing the backing
  /// SharedPreferences store.
  @visibleForTesting
  Future<void> resetForTesting() async {
    _save = GardenSave.empty();
    _loaded = false;
    _hadStoredState = false;
    await reload();
  }
}
