# Streak Module — Unit & Integration Test Report

**Date:** 2026-12-03
**Scope:** Solo Streak + Group Streak (backend)
**Framework:** `node --test` (Node 24)

---

## 1. Test Results Summary

| Suite | Tests | Pass | Fail | Notes |
|-------|-------|------|------|-------|
| Unit (`streakLogic`, `streakV2Logic`, `graceMode`, `appConfig`) | 77 | 77 | 0 | Pure logic, no DB |
| Integration (`gracePrivacy.integration`, DB-backed) | 7 | 7 | 0 | Dedicated test DB `sajda_integration_test` |
| **Total** | **84** | **84** | **0** | |

Integration tests run on the VPS against a **dedicated test database** (production `test` DB untouched; test drops only its own DB).

---

## 2. Coverage

### Solo Streak
- Calendar-day model (timezone-aware, never rolling 24h)
- Streak run derivation (consecutive complete days + yesterday grace)
- Day completion derived from `completedCount >= 5` (never from request flag)
- Grace window (midnight→Fajr) day attribution
- Grace Mode: neutral protected days, multi-day window bridging, activation/deactivation
- `completePrayer` refused (409 `GRACE_MODE_ACTIVE`) while Grace Mode on
- `setGraceOn` idempotent (one protected row/day)
- `deleteAccount` purges grace data
- Month history calendar states (complete/missed/today/future/none)

### Group Streak
- Group day completes only when EVERY eligible active member is 5/5
- New-member join eligibility (counts from next day, never retroactive)
- Ghost-member exclusion (0 activity across window)
- Weekly group shield (≥80% rule)
- Invite codes / group ids / member limit
- Group dashboard **privacy**: no gender/grace leaked to members
- Group dashboard **authorization**: non-member denied (403/404)

---

## 3. Issues Found & Fixed (Test Harness — NOT production bugs)

1. **`Group` creation missing required `inviteCode`** — 2 integration tests failed with `ValidationError: inviteCode required`, so group privacy/authorization were never actually validated. **Fix:** added unique `inviteCode` to test fixtures.
2. **False-positive privacy assertions** — tests used `groupId`/`inviteCode`/group name containing the substring "grace" (e.g. `grace-group-1`, `GRACE1`, "Grace Group"), and a blanket `/grace/i` regex over the whole payload matched those, failing the test. **Fix:** renamed fixtures to neutral values (`priv-group-1`, `PRIV1`, "Privacy Group").
3. **Verified production code is correct** — with neutral fixtures the member DTO contains **no** `gender`/`grace`/`graceMode` fields and `required:false` (reason not disclosed). No real leak.

---

## 4. Production Code Findings

- **No privacy leak** in group dashboard (gender/grace never serialized to members).
- **Authorization enforced** (non-members get 403/404, no member data).
- **Streak derivation correct** (set-based walk + counter rules agree).
- **Grace Mode** correctly neutral (never fabricates a completed day, never breaks run).
- **Day completion** derived from count, not request flag (regression covered).

---

## 5. Non-Blocking Warnings

- `mongoose: the 'new' option for findOneAndUpdate() is deprecated` → use `returnDocument: 'after'`.
- `mongoose: Duplicate schema index on {"inviteCode":1} for model "SharedStreak"` → index declared twice (`index:true` + `schema.index()`); remove one.

These are warnings, not failures, but should be cleaned up.

---

## 6. Not Run (and why)

- **`group_streak_e2e.py`** (full HTTP e2e, 1381 lines) — requires a **running backend** and seeds tagged `TEST-` groups into the DB. Not run to avoid writing test data into the production database. Recommended to run in a staging environment with `--cleanup`.

---

## 7. Recommendations

1. Add a `test` script to `backend/package.json` that runs unit + integration (with a test DB) in one command.
2. Fix the two mongoose warnings (deprecation + duplicate index).
3. Run `group_streak_e2e.py` in staging before major releases.
4. Add `lastActiveAt` update on API activity (currently null for all users → DAU/MAU cannot be measured directly).