import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  currentRunFromDays,
  currentRunFromDaysWithGrace,
} from '../backend/services/streakV2Logic.js';
import { nextDateKey } from '../backend/services/streakLogic.js';

// ---------------------------------------------------------------------------
// GRACE MODE — protected days are NEUTRAL: they neither break nor extend the
// solo streak run, and never fabricate a completed-prayer day.
// ---------------------------------------------------------------------------

test('with an empty neutral set it is identical to currentRunFromDays', () => {
  const today = '2026-09-10';
  const complete = ['2026-09-08', '2026-09-09', '2026-09-10'];
  const a = currentRunFromDays(complete, today);
  const b = currentRunFromDaysWithGrace(complete, [], today);
  assert.deepEqual(b, a);
});

test('a protected day in the middle does NOT break the run', () => {
  // Complete 08, protected 09, complete 10 (today). Run counts the 2 completed
  // days (the protected day is skipped, not counted) and is not reset to 1.
  const today = '2026-09-10';
  const complete = ['2026-09-08', '2026-09-10'];
  const neutral = ['2026-09-09'];
  const { run, startDate } = currentRunFromDaysWithGrace(complete, neutral, today);
  assert.equal(run, 2);
  assert.equal(startDate, '2026-09-08');
});

test('a run of protected days between two completed blocks is bridged', () => {
  // 06 complete, 07+08 protected, 09 complete, 10 today in progress.
  // The two completed days are bridged across the protected gap (run = 2).
  const today = '2026-09-10';
  const complete = ['2026-09-06', '2026-09-09'];
  const neutral = ['2026-09-07', '2026-09-08'];
  const { run, startDate } = currentRunFromDaysWithGrace(complete, neutral, today);
  assert.equal(run, 2);
  assert.equal(startDate, '2026-09-06');
});

test('today being protected keeps the streak alive through yesterday', () => {
  // Yesterday complete, today protected (still active) -> run counts yesterday.
  const today = '2026-09-10';
  const complete = ['2026-09-09'];
  const neutral = ['2026-09-10'];
  const { run } = currentRunFromDaysWithGrace(complete, neutral, today);
  assert.equal(run, 1);
});

test('leading protected days are not counted as the start', () => {
  // 09 protected (leading), 10 complete today. Start is the completed day.
  const today = '2026-09-10';
  const { run, startDate } = currentRunFromDaysWithGrace(['2026-09-10'], ['2026-09-09'], today);
  assert.equal(run, 1);
  assert.equal(startDate, '2026-09-10');
});

test('only protected days and no completions yields an empty run', () => {
  const today = '2026-09-10';
  const { run, startDate } = currentRunFromDaysWithGrace([], ['2026-09-08', '2026-09-09', '2026-09-10'], today);
  assert.equal(run, 0);
  assert.equal(startDate, null);
});

test('a missed (non-protected) day still resets the run', () => {
  // 08 complete, 09 missed (NOT protected), 10 complete today -> run 1.
  const today = '2026-09-10';
  const complete = ['2026-09-08', '2026-09-10'];
  const { run } = currentRunFromDaysWithGrace(complete, [], today);
  assert.equal(run, 1);
});

test('protected days never appear as completed in the run start chain', () => {
  // Sanity: startDate must always be a COMPLETED day, never a neutral one.
  const today = '2026-09-12';
  const complete = ['2026-09-10', '2026-09-12'];
  const neutral = ['2026-09-11'];
  const { run, startDate } = currentRunFromDaysWithGrace(complete, neutral, today);
  assert.equal(run, 2);
  assert.ok(complete.includes(startDate), 'startDate must be a completed day');
  assert.ok(!neutral.includes(startDate), 'startDate must never be a protected day');
  // Consecutive-day helper agrees the span is contiguous ignoring neutrals.
  assert.equal(nextDateKey('2026-09-10'), '2026-09-11');
});