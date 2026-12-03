// DB-backed integration tests for Grace Mode privacy + authorization.
//
// These require a MongoDB instance. They run when one is reachable at
// process.env.MONGODB_URI (or the local default) and SKIP cleanly otherwise,
// so `node --test` stays green in environments without a database.
//
//   MONGODB_URI=mongodb://127.0.0.1:27017/sajda_grace_test node --test test/gracePrivacy.integration.test.js
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';

import User from '../backend/models/User.js';
import Group from '../backend/models/Group.js';
import GroupMember from '../backend/models/GroupMember.js';
import GroupDailyProgress from '../backend/models/GroupDailyProgress.js';
import SoloStreak from '../backend/models/SoloStreak.js';
import SoloDailyProgress from '../backend/models/SoloDailyProgress.js';
import GraceProtectedDay from '../backend/models/GraceProtectedDay.js';
import { activePrayerDayKey } from '../backend/services/streakV2Logic.js';
import { previousDateKey } from '../backend/services/streakLogic.js';

const TZ = 'Asia/Karachi';
let db = null;

const mockRes = () => {
  const r = {
    statusCode: 200,
    body: null,
    status(c) { r.statusCode = c; return r; },
    json(b) { r.body = b; return r; },
  };
  return r;
};

const pastDate = '2000-01-01';

before(async () => {
  const uri = process.env.MONGODB_URI || 'mongodb://127.0.0.1:27017/sajda_grace_test';
  try {
    await mongoose.connect(uri, { serverSelectionTimeoutMS: 1500 });
    db = mongoose.connection;
  } catch {
    db = null;
  }
});

after(async () => {
  if (db) {
    await mongoose.connection.dropDatabase().catch(() => {});
    await mongoose.disconnect();
  }
});

test('group dashboard never exposes gender/grace to members', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const owner = await User.create({ displayName: 'Owner', deviceId: 'dev-owner' });
  const member = await User.create({
    displayName: 'Member', deviceId: 'dev-member',
    gender: 'female', graceMode: { enabled: true, activatedAt: new Date() },
  });
  const groupId = 'priv-group-1';
  await Group.create({
    groupId, name: 'Privacy Group', ownerId: owner._id, inviteCode: 'PRIV1',
    visibility: 'invite', status: 'active', timezone: TZ, memberCount: 2,
  });
  await GroupMember.create([
    { groupId, userId: owner._id, displayName: 'Owner', role: 'owner', status: 'active', effectiveFromDate: pastDate },
    { groupId, userId: member._id, displayName: 'Member', role: 'member', status: 'active', effectiveFromDate: pastDate },
  ]);
  // Give the member a recent completed day so they are NOT ghost-excluded —
  // this isolates the grace exclusion + privacy behaviour.
  await GroupDailyProgress.create({
    groupId, userId: member._id, dateKey: previousDateKey(activePrayerDayKey(TZ)),
    fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true,
    completedCount: 5, isDayComplete: true, eligible: true,
  });
  // Protect the member today.
  await GraceProtectedDay.create({ userId: member._id, dateKey: activePrayerDayKey(TZ), timezone: TZ });

  const res = mockRes();
  await ctrl.getGroupDashboard(
    { user: { id: String(owner._id) }, params: { groupId } },
    res,
    (e) => { throw e; },
  );

  assert.equal(res.statusCode, 200);
  const serialized = JSON.stringify(res.body);
  assert.ok(!/grace/i.test(serialized), 'payload must not contain "grace"');
  assert.ok(!/gender/i.test(serialized), 'payload must not contain "gender"');

  const memberDto = res.body.data.members.find((m) => String(m.userId) === String(member._id));
  assert.ok(memberDto, 'member is present in the dashboard');
  assert.ok(!('gender' in memberDto));
  assert.ok(!('grace' in memberDto) && !('graceMode' in memberDto));
  // Grace-protected member is not required today (reason not disclosed).
  assert.equal(memberDto.required, false);
});

test('group dashboard is authorization-gated (non-member denied)', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const owner = await User.create({ displayName: 'Owner2', deviceId: 'dev-owner-2' });
  const outsider = await User.create({ displayName: 'Outsider', deviceId: 'dev-outsider' });
  const groupId = 'priv-group-2';
  await Group.create({
    groupId, name: 'Private', ownerId: owner._id, inviteCode: 'PRIV2',
    visibility: 'invite', status: 'active', timezone: TZ, memberCount: 1,
  });
  await GroupMember.create({
    groupId, userId: owner._id, displayName: 'Owner2', role: 'owner', status: 'active', effectiveFromDate: pastDate,
  });

  const res = mockRes();
  await ctrl.getGroupDashboard(
    { user: { id: String(outsider._id) }, params: { groupId } },
    res,
    (e) => { throw e; },
  );

  assert.ok(res.statusCode === 403 || res.statusCode === 404, `expected 403/404, got ${res.statusCode}`);
  assert.ok(!res.body?.data?.members, 'no member data leaked to a non-member');
});

test('grace-protected day bridges the solo streak (neutral day)', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const u = await User.create({ displayName: 'Streaky', deviceId: 'dev-streaky', timezone: TZ });
  const today = activePrayerDayKey(TZ);
  const y1 = previousDateKey(today);
  const y2 = previousDateKey(y1);
  await SoloStreak.create({ userId: u._id });
  // Complete 2 days ago and today; yesterday is protected (neutral).
  await SoloDailyProgress.create([
    { userId: u._id, dateKey: y2, fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true, completedCount: 5, isDayComplete: true },
    { userId: u._id, dateKey: today, fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true, completedCount: 5, isDayComplete: true },
  ]);
  await GraceProtectedDay.create({ userId: u._id, dateKey: y1, timezone: TZ });

  const res = mockRes();
  await ctrl.getSolo({ user: { id: String(u._id) } }, res, (e) => { throw e; });
  assert.equal(res.statusCode, 200);
  // Without grace the run would be 1 (today only); the protected yesterday
  // bridges it to 2.
  assert.equal(res.body.data.currentStreak, 2);
});

test('setGraceOn is idempotent (one protected row per day)', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const u = await User.create({ displayName: 'Idem', deviceId: 'dev-idem', timezone: TZ });
  const req = { user: { id: String(u._id) } };
  await ctrl.setGraceOn(req, mockRes(), (e) => { throw e; });
  await ctrl.setGraceOn(req, mockRes(), (e) => { throw e; });
  await ctrl.setGraceOn(req, mockRes(), (e) => { throw e; });

  const count = await GraceProtectedDay.countDocuments({ userId: u._id });
  assert.equal(count, 1, 'repeated activation must not create duplicate rows');
});

test('an ACTIVE Grace Mode window protects every day after activation', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const today = activePrayerDayKey(TZ);
  const y1 = previousDateKey(today);
  const y2 = previousDateKey(y1);
  const y3 = previousDateKey(y2);

  // Activated 3 days ago. setGraceOn writes exactly ONE row (the activation
  // day) — nothing for y1, y2 or today. The window must cover them.
  const u = await User.create({
    displayName: 'Window', deviceId: 'dev-window', timezone: TZ,
    graceMode: { enabled: true, activatedAt: new Date(`${y3}T12:00:00+05:00`) },
  });
  await GraceProtectedDay.create({ userId: u._id, dateKey: y3, timezone: TZ });
  await SoloStreak.create({ userId: u._id });
  // The only completed day is the one BEFORE activation.
  await SoloDailyProgress.create({
    userId: u._id, dateKey: previousDateKey(y3),
    fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true,
    completedCount: 5, isDayComplete: true,
  });

  const res = mockRes();
  await ctrl.getSolo({ user: { id: String(u._id) } }, res, (e) => { throw e; });
  assert.equal(res.statusCode, 200);
  // With only the single stored row the walk would stop at y2 (no row for
  // it) and report 0. The window bridges all the way back to the last
  // completed day.
  assert.equal(res.body.data.currentStreak, 1);
});

test('completePrayer is refused while Grace Mode is active', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrl = await import('../backend/controllers/streakV2Controller.js');

  const u = await User.create({
    displayName: 'Locked', deviceId: 'dev-locked', timezone: TZ,
    graceMode: { enabled: true, activatedAt: new Date() },
  });
  const req = { user: { id: String(u._id) }, body: { prayer: 'fajr' } };

  const blocked = mockRes();
  await ctrl.completePrayer(req, blocked, (e) => { throw e; });
  assert.equal(blocked.statusCode, 409);
  assert.equal(blocked.body.code, 'GRACE_MODE_ACTIVE');
  // Never fabricated a completion.
  assert.equal(await SoloDailyProgress.countDocuments({ userId: u._id }), 0);
  assert.equal(await SoloStreak.countDocuments({ userId: u._id }), 0);

  // Disabling Grace Mode resumes normal tracking.
  await ctrl.setGraceOff({ user: { id: String(u._id) } }, mockRes(), (e) => { throw e; });
  const allowed = mockRes();
  await ctrl.completePrayer(req, allowed, (e) => { throw e; });
  assert.equal(allowed.statusCode, 200);
  assert.equal(await SoloDailyProgress.countDocuments({ userId: u._id }), 1);
});

test('deleteAccount purges grace data', async (t) => {
  if (!db) return t.skip('no MongoDB available');
  const ctrlAuth = await import('../backend/controllers/authController.js');

  const u = await User.create({ displayName: 'Doomed', deviceId: 'dev-doomed', timezone: TZ });
  await GraceProtectedDay.create({ userId: u._id, dateKey: activePrayerDayKey(TZ), timezone: TZ });
  assert.equal(await GraceProtectedDay.countDocuments({ userId: u._id }), 1);

  const res = mockRes();
  await ctrlAuth.deleteAccount({ user: { id: String(u._id) } }, res, (e) => { throw e; });
  assert.equal(res.statusCode, 200);
  assert.equal(await GraceProtectedDay.countDocuments({ userId: u._id }), 0);
  assert.equal(await User.countDocuments({ _id: u._id }), 0);
});