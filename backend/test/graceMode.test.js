import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  currentRunFromDays,
  currentRunFromDaysWithGrace,
  graceModeWindow,
  inGraceModeWindow,
  graceModeDayKeys,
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

// ---------------------------------------------------------------------------
// GRACE MODE WINDOW — protection must span the WHOLE enabled period, not
// just the single day the user tapped "Turn ON".
// ---------------------------------------------------------------------------

const TZ = 'Asia/Karachi'; // UTC+5, no DST — fully deterministic
const NOON = (day) => new Date(`2026-09-${day}T12:00:00+05:00`);

test('graceModeWindow is null until Grace Mode is activated', () => {
  assert.equal(graceModeWindow(null, TZ), null);
  assert.equal(graceModeWindow({}, TZ), null);
  assert.equal(graceModeWindow({ deactivatedAt: NOON('09') }, TZ), null);
});

test('an ACTIVE Grace Mode window covers every day up to today', () => {
  const win = graceModeWindow({ activatedAt: NOON('07') }, TZ, undefined, NOON('10'));
  assert.equal(win.start, '2026-09-07');
  assert.equal(win.end, null); // still enabled
  assert.equal(win.today, '2026-09-10');
  for (const day of ['07', '08', '09', '10']) {
    assert.equal(inGraceModeWindow(win, `2026-09-${day}`), true, day);
  }
  assert.equal(inGraceModeWindow(win, '2026-09-06'), false, 'before activation');
  assert.equal(inGraceModeWindow(win, '2026-09-11'), false, 'never the future');
});

test('deactivation ends the window on that day (inclusive)', () => {
  const win = graceModeWindow(
    { activatedAt: NOON('07'), deactivatedAt: NOON('09') },
    TZ,
    undefined,
    NOON('12'),
  );
  assert.equal(win.end, '2026-09-09');
  assert.equal(inGraceModeWindow(win, '2026-09-07'), true);
  assert.equal(inGraceModeWindow(win, '2026-09-08'), true);
  assert.equal(inGraceModeWindow(win, '2026-09-09'), true, 'the day they turned it off');
  assert.equal(inGraceModeWindow(win, '2026-09-10'), false, 'tracking resumes the next day');
  assert.equal(inGraceModeWindow(win, '2026-09-06'), false);
});

test('same-day enable + disable still protects that day', () => {
  const win = graceModeWindow(
    { activatedAt: NOON('07'), deactivatedAt: NOON('07') },
    TZ,
    undefined,
    NOON('20'),
  );
  assert.equal(inGraceModeWindow(win, '2026-09-07'), true);
  assert.equal(inGraceModeWindow(win, '2026-09-08'), false);
});

test('activation during the midnight→Fajr clock lands on the previous day', () => {
  // 2026-09-07T22:00Z = 2026-09-08 03:00 in Karachi, still inside the grace
  // clock — so the active prayer day is Sep 07, exactly like the streak engine.
  const win = graceModeWindow(
    { activatedAt: new Date('2026-09-07T22:00:00Z') },
    TZ,
    undefined,
    NOON('10'),
  );
  assert.equal(win.start, '2026-09-07');
  assert.equal(inGraceModeWindow(win, '2026-09-08'), true);
});

test('graceModeDayKeys lists the whole window and honours `since`', () => {
  const win = graceModeWindow(
    { activatedAt: NOON('01'), deactivatedAt: NOON('20') },
    TZ,
    undefined,
    NOON('25'),
  );
  const all = graceModeDayKeys(win);
  assert.equal(all.length, 20); // Sep 1 .. Sep 20, inclusive
  assert.equal(all[0], '2026-09-01');
  assert.equal(all[19], '2026-09-20');

  const bounded = graceModeDayKeys(win, '2026-09-15');
  assert.equal(bounded[0], '2026-09-15', 'never starts before the streak start');
  assert.equal(bounded[bounded.length - 1], '2026-09-20');

  assert.deepEqual(graceModeDayKeys(null), []);
});

test('a multi-day Grace Mode window keeps the run alive end to end', () => {
  // Complete Sep 06, Grace Mode ON for 07+08+09, complete Sep 10 (today).
  // The window alone must bridge all three protected days.
  const win = graceModeWindow(
    { activatedAt: NOON('07'), deactivatedAt: NOON('09') },
    TZ,
    undefined,
    NOON('10'),
  );
  const complete = ['2026-09-06', '2026-09-10'];
  const { run, startDate } = currentRunFromDaysWithGrace(
    complete,
    graceModeDayKeys(win),
    '2026-09-10',
  );
  assert.equal(run, 2);
  assert.equal(startDate, '2026-09-06');
  // And without the window the very same data collapses to a broken run.
  assert.equal(currentRunFromDaysWithGrace(complete, [], '2026-09-10').run, 1);
});