import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/services/reminder_history_store.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ReminderHistoryStore.instance.clear();
  });

  test('recordScheduled keeps exactly one row per day', () async {
    final store = ReminderHistoryStore.instance;
    await store.recordScheduled(
      dateKey: '2026-12-04',
      reminderId: 'subhanallah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'Glory be to Allah.',
      source: 'Sahih Muslim 2691',
      notifId: 9500,
      scheduledFor: DateTime.now().add(const Duration(hours: 1)),
    );
    await store.recordScheduled(
      dateKey: '2026-12-04',
      reminderId: 'alhamdulillah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'All praise is for Allah.',
      source: 'Sahih Muslim 2691',
      notifId: 9501,
      scheduledFor: DateTime.now().add(const Duration(hours: 2)),
    );

    expect(store.entries, hasLength(1));
    expect(store.entries.single.reminderId, 'alhamdulillah');
    expect(store.entries.single.notifId, 9501);
    expect(store.entries.single.status, 'scheduled');
  });

  test('a reassigned notification id hands the old row over cleanly', () async {
    final store = ReminderHistoryStore.instance;
    // Yesterday already fired (its scheduled moment is in the past).
    await store.recordScheduled(
      dateKey: '2026-12-03',
      reminderId: 'istighfar',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9503,
      scheduledFor: DateTime.now().subtract(const Duration(hours: 2)),
    );
    // Tomorrow reuses the same OS id.
    await store.recordScheduled(
      dateKey: '2026-12-05',
      reminderId: 'hawqala',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9503,
      scheduledFor: DateTime.now().add(const Duration(days: 1)),
    );

    final old = store.entries.firstWhere((e) => e.dateKey == '2026-12-03');
    expect(old.status, 'delivered');
    expect(store.entries.firstWhere((e) => e.dateKey == '2026-12-05').status,
        'scheduled');
    expect(store.entries, hasLength(2));
  });

  test('reconcile promotes overdue rows that are no longer queued', () async {
    final store = ReminderHistoryStore.instance;
    await store.recordScheduled(
      dateKey: '2026-12-01',
      reminderId: 'subhanallah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9500,
      scheduledFor: DateTime.now().subtract(const Duration(hours: 3)),
    );
    await store.recordScheduled(
      dateKey: '2026-12-08',
      reminderId: 'alhamdulillah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9501,
      scheduledFor: DateTime.now().add(const Duration(days: 4)),
    );

    // 9500 already fired; 9501 is still queued for next week.
    await store.reconcileWith({9501});

    expect(
      store.entries.firstWhere((e) => e.notifId == 9500).status,
      'delivered',
    );
    expect(
      store.entries.firstWhere((e) => e.notifId == 9501).status,
      'scheduled',
    );
  });

  test('reconcile cancels a row that was dropped before it was due', () async {
    final store = ReminderHistoryStore.instance;
    await store.recordScheduled(
      dateKey: '2026-12-20',
      reminderId: 'subhanallah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9506,
      scheduledFor: DateTime.now().add(const Duration(days: 10)),
    );
    await store.reconcileWith(<int>{});
    expect(store.entries.single.status, 'cancelled');
  });

  test('tapping a notification marks the row opened', () async {
    final store = ReminderHistoryStore.instance;
    await store.recordScheduled(
      dateKey: '2026-12-02',
      reminderId: 'lailaha',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9502,
      scheduledFor: DateTime.now().subtract(const Duration(hours: 1)),
    );
    await store.markOpened('2026-12-02');
    expect(store.entries.single.status, 'opened');
    expect(store.entries.single.isSeen, isTrue);
    // Re-opening is a no-op, never a duplicate row.
    await store.markOpened('2026-12-02');
    expect(store.entries, hasLength(1));
  });

  test('turning reminders off cancels everything still queued', () async {
    final store = ReminderHistoryStore.instance;
    for (var i = 0; i < 3; i++) {
      await store.recordScheduled(
        dateKey: '2026-12-0${i + 1}',
        reminderId: 'subhanallah',
        kind: 'zikr',
        titleEn: 'Zikr of the Day',
        titleUr: 'آج کا ذکر',
        body: 'x',
        source: 'y',
        notifId: 9500 + i,
        scheduledFor: DateTime.now().add(Duration(days: i + 1)),
      );
    }
    await store.cancelScheduled();
    expect(store.entries.every((e) => e.status == 'cancelled'), isTrue);
  });

  test('history survives a reload from SharedPreferences', () async {
    final store = ReminderHistoryStore.instance;
    await store.recordScheduled(
      dateKey: '2026-11-30',
      reminderId: 'rabbishrah',
      kind: 'dua',
      titleEn: "Du'a of the Day",
      titleUr: 'آج کی دعا',
      body: 'x',
      source: 'Quran 20:25-26',
      notifId: 9504,
      scheduledFor: DateTime.now().subtract(const Duration(days: 2)),
    );
    await store.markOpened('2026-11-30');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sajda_reminder_history_v1'), isNotNull);

    // Drop the in-memory copy and read straight back off disk.
    await store.reloadFromDisk();
    expect(store.entries, hasLength(1));
    expect(store.entries.single.dateKey, '2026-11-30');
    expect(store.entries.single.status, 'opened');
    expect(store.entries.single.titleUr, 'آج کی دعا');
  });

  test('entries are ordered newest first and capped', () async {
    final store = ReminderHistoryStore.instance;
    for (var i = 1; i <= 95; i++) {
      final day = i.toString().padLeft(2, '0');
      await store.recordScheduled(
        dateKey: '2026-03-$day',
        reminderId: 'subhanallah',
        kind: 'zikr',
        titleEn: 'Zikr of the Day',
        titleUr: 'آج کا ذکر',
        body: 'x',
        source: 'y',
        notifId: 9500 + (i % 8),
        scheduledFor: DateTime.now(),
      );
    }
    expect(store.entries, hasLength(90));
    final keys = store.entries.map((e) => e.dateKey).toList();
    final sorted = [...keys]..sort((a, b) => b.compareTo(a));
    expect(keys, sorted);
  });

  test('dateKeyOf zero-pads month and day', () {
    expect(ReminderHistoryStore.dateKeyOf(DateTime(2026, 1, 5)), '2026-01-05');
    expect(ReminderHistoryStore.dateKeyOf(DateTime(2026, 12, 24)), '2026-12-24');
  });

  test('malformed stored JSON is discarded instead of crashing', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sajda_reminder_history_v1', '{not json');
    await ReminderHistoryStore.instance.reloadFromDisk();
    expect(ReminderHistoryStore.instance.entries, isEmpty);
    // The store is still usable afterwards.
    await ReminderHistoryStore.instance.recordScheduled(
      dateKey: '2026-12-06',
      reminderId: 'subhanallah',
      kind: 'zikr',
      titleEn: 'Zikr of the Day',
      titleUr: 'آج کا ذکر',
      body: 'x',
      source: 'y',
      notifId: 9510,
      scheduledFor: DateTime.now(),
    );
    expect(ReminderHistoryStore.instance.entries, hasLength(1));
  });
}
