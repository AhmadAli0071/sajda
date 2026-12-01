# Sajda App — Achievements & Solo Streak Calendar: Bug Report

## Scope reviewed
`lib/data/badges.dart`, `lib/screens/achievements_screen.dart`, `lib/state/streak_state.dart`, `lib/models/streak_v2.dart`, `lib/services/streak_v2_api.dart`, `lib/screens/solo_dashboard_screen.dart`, `lib/screens/streak_home_screen.dart`, `lib/screens/solo_history_screen.dart`, `lib/services/sajda_stats_service.dart`, `lib/widgets/streak/streak_components.dart`, plus tests in `test/`.

---

## AREA 1 — ACHIEVEMENTS SYSTEM

### A1. Per-prayer badges (early_bird / night_guard) effectively unbackfillable and undercount — HIGH
- `lib/data/badges.dart:231` (`_earlyBird` → `fajrCount >= 21`), `:232` (`_nightGuard` → `ishaCount >= 30`).
- `fajrCount`/`ishaCount` only incremented by `SajdaStatsService._writeDay` via `syncToday` (`lib/services/sajda_stats_service.dart:129-142`, `:193-208`), writing only today's key.
- `mergeHistory` cannot restore per-prayer flags (`lib/services/sajda_stats_service.dart:144-167`, comment `:145-147`): history only carries counts.
- Consequence: days the app wasn't opened as "today" never contribute. These two badges can be permanently stuck even when heatmap/history shows activity. No multi-day accumulation test (`test/sajda_stats_service_test.dart` only same-day).

### A2. High-volume/long-history badges undercount because only 3 months backfilled — HIGH
- `lib/screens/achievements_screen.dart:39` `for (var i = 0; i < 3; i++)` caps backfill at 3 months.
- `totalPrayers`, `completeDays`, `activeDays` come from local `_days` (`lib/services/sajda_stats_service.dart:41-47`), only today + 3 backfilled months.
- `prayers_500` (`badges.dart:229`), `prayers_1000` (`:230`), `active_100` (`:234`) can never unlock for users with >~3 months history, even though server has data.

### A3. Streak badges depend on `StreakState.solo` populated, but screen never guarantees it — MEDIUM
- `lib/screens/achievements_screen.dart:58-61` snapshot from `streak.solo?.currentStreak ?? 0` / `bestStreak ?? 0`.
- `_backfill` (`:32-50`) only loads `SajdaStatsService` + merges history; never calls `StreakState.initialize()` / `refreshSolo()`.
- If `StreakState.solo` null/stale, all `streak_*` badges (`badges.dart:223-227`) evaluate against 0 and stay locked. Fragile state-sync dependency.

### A4. "Next badge" not closest-to-unlock (misleading logic + comment) — MEDIUM
- `lib/data/badges.dart:243-248` `nextLockedBadge` returns first locked badge in list order, but doc comment (`:243`) claims "Badge closest to unlocking."
- List ordered by category, not proximity, so hero "Next: …" (`achievements_screen.dart:63`, `:351-378`) routinely shows far-off badge (e.g. `first_prayer`) while user is one prayer from `prayers_50`.

### A5. `started` defaults to `true` on missing field — MEDIUM (affects badges via solo)
- `lib/models/streak_v2.dart:123` `started: _b(json['started'], true)`.
- A response missing `started` (e.g. empty `{}` from `completePrayer` solo parse, `streak_v2_api.dart:40-42`) treated as active streak with 0/0. `SoloStreakData.fromJson({})` yields started=true.

### A6. Heatmap/stats use device-local day while history uses location-timezone day — MEDIUM (date handling)
- `lib/services/sajda_stats_service.dart:74-78` `dayKeyOf` and `:132` `syncToday(dayKeyOf(DateTime.now()))` use device local calendar day.
- `mergeHistory` keys by server `dateKey` (`:151-159`) which is location-timezone day (streak system is location-tz based — see `test/streak_day_test.dart`).
- For device tz ≠ streak tz (Asia/Karachi), heatmap "today" cell and merged history cells can be off by one day, and `countOn` (`:53`) misattributes.

### A7. Heatmap "today" not visually distinguished + legend/label approximation — LOW
- `lib/screens/achievements_screen.dart:522-589`: no special marker for today's cell; label "Last 17 weeks" (`:594`) approximate (16 full weeks + current partial week, future cells blank). Cosmetic.

### A8. `AchievementsScreen` rebuilds whole grid on every `AppState` tick — LOW (perf)
- `lib/screens/achievements_screen.dart:54-56` uses `context.watch<AppState>()` and `context.watch<SajdaStatsService>()` at top of `build`, so unrelated `AppState` notifications (quran position saves, etc.) rebuild badge grid + heatmap. Streak widgets elsewhere avoid this via `watchLanguage` (`streak_components.dart:22-27`).

---

## AREA 2 — SOLO STREAK CALENDAR

### B1. Optimistic prayer tick NOT rolled back on network failure — HIGH (state sync)
- `lib/state/streak_state.dart:279-286` applies optimistic `_solo` immediately.
- On error, `:308-314` calls `await refreshSolo(silent: true)` to "roll back," but `refreshSolo` on network error only sets `_soloPhase = error` and does NOT reset `_solo` (`:184-196`). Optimistic (unsaved) tick remains visible, contradicting comment at `:309`. User sees tick server never recorded.

### B2. `setState` after `await` before `mounted` check in auth gate — HIGH (null/crash)
- `lib/screens/streak_home_screen.dart:155-156`:
  ```dart
  setState(() => _loading = false);   // line 155 — no mounted guard
  if (!mounted) return;               // line 156 — checked too late
  ```
- If gate removed from tree during awaited Google sign-in (auth flips, navigation), calls `setState` on disposed `State` → exception.

### B3. Day-rollover detection uses device-local day, not streak timezone — MEDIUM (date handling)
- `lib/state/streak_state.dart:78-83` `_todayLocalKey` and `:86-87` `isStaleDay` compare device-local days.
- Streak day boundary is location-tz (`test/streak_day_test.dart`). For users in different timezone than streak zone, midnight rollover (`:89-94` day watch, `:155-165` `refreshIfDayChanged`) fires at wrong instant or fails to refresh at correct boundary → stale "yesterday" ticks.

### B4. Calendar grid keys days by day-of-month only; missing `day` field breaks cells — MEDIUM
- `lib/screens/solo_history_screen.dart:183` `dayMap = {for (final d in data.calendar) d.day: d}`.
- `MonthDay.day` defaults to `0` when absent (`lib/models/streak_v2.dart:151`, `_i(json['day'])`). A server entry with valid `dateKey` but missing/zero `day` never matches `dayNum >= 1` (`:214-218`) and renders as empty `none` cell even if `state == 'complete'`.

### B5. `_shift` allows unbounded navigation into future (and pre-history) — LOW/MEDIUM
- `lib/screens/solo_history_screen.dart:78-93`: no clamp on `_month/_year`. Right chevron (`:126-130`) lets user page into future months (empty grids) and arbitrarily far back. No "jump to today" affordance.

### B6. Calendar does not refresh on day/month rollover or app resume — LOW
- `lib/screens/solo_history_screen.dart:42-49` loads once in `initState` for then-current month. Left open across midnight/month boundary, shows stale data with no refresh path (MonthHistoryView has no day-watch/reload trigger).

### B7. `currentStreakStartDate` parsing format-fragile — LOW
- `lib/screens/solo_dashboard_screen.dart:147-149` does `substring(4,6)`/`substring(6,8)` assuming `YYYYMMDD` (matches `test/streak_models_test.dart:14`). No digit validation; a `YYYY-MM-DD` value renders garbage. Label "Started" also refers to current streak start, not overall start (ambiguous UX).

### B8. `completePrayer` overwrites solo with `{}` → started=true, zeroed streak on partial response — MEDIUM (API mismatch)
- `lib/services/streak_v2_api.dart:39-46`: `SoloStreakData.fromJson(data['solo'] ?? {})`. If backend returns groups-only/partial payload, empty map parses to `started=true, currentStreak=0, bestStreak=0` (see A5), wiping visible streak.

### B9. Nudge endpoint/param inconsistency — LOW (API mismatch)
- `lib/services/streak_v2_api.dart:249` posts to `/group/v2/nudge` (different base than `/streak/v2`) and sends `'prayerName'` (`:248`) whereas rest of API uses `'prayer'`. Verify backend contract; easy to silently break nudges.

### B10. `initialize()` keeps day-watch timer running after auth failure — LOW
- `lib/state/streak_state.dart:97-120`: even when `refreshSolo`/`refreshGroups` set `_authFailed=true` (`:184-196`, `:209-219`), `initialize` still calls `_startDayWatch()` (`:116`), leaving a 30s timer polling `refreshIfDayChanged` against a failed session.

---

## Tests: gaps that let these slip through
- `test/badges_test.dart` only checks single-snapshot unlock thresholds; does not test accumulation across days (A1) or backfill depth (A2).
- `test/sajda_stats_service_test.dart` never exercises `syncToday` across a day boundary or `mergeHistory` interaction with `fajrCount`/`ishaCount` (A1/A6).
- `test/streak_models_test.dart` doesn't cover missing `started` (A5) or empty-solo parse (B8).
- No widget test covers `_GoogleAuthGate` unmount-during-signin (B2) or optimistic rollback path (B1).
- No test for `MonthHistoryView` grid with missing `day` / future-month navigation (B4/B5).

---

## Highest-priority fixes
1. **B2** — move `if (!mounted) return;` before the second `setState` (`streak_home_screen.dart:155`).
2. **B1** — on network error in `togglePrayer`, restore last authoritative `_solo` (cache before optimistic update) instead of relying on `refreshSolo` which no-ops on network failure (`streak_state.dart:308-314`).
3. **A1/A2** — backfill per-prayer flags and full history (not just 3 months), or compute `fajrCount`/`ishaCount`/volume badges from server history; otherwise `early_bird`, `night_guard`, `prayers_1000`, `active_100` unreachable.
4. **A6/B3** — unify on streak location-timezone for `dayKeyOf`/`syncToday`/day-rollover instead of device-local `DateTime.now()`.
5. **B4/B8** — key calendar by `dateKey` (not `day`) and guard `completePrayer` solo parsing against empty/partial payloads.
