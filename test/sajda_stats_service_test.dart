import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/models/streak_v2.dart';
import 'package:sajda_dataplus/services/sajda_stats_service.dart';
import 'package:sajda_dataplus/services/streak_clock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final stats = SajdaStatsService.instance;

  /// The calendar date backing [stats.todayKey] — using DateTime.now() in
  /// assertions would break whenever the device zone differs from the streak
  /// zone (which is exactly what the timezone fixes are about).
  DateTime today() => DateTime.parse(stats.todayKey);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StreakClock.setTimezone('Asia/Karachi');
    await stats.reload();
  });

  tearDown(() => StreakClock.setTimezone('Asia/Karachi'));

  group('SajdaStatsService', () {
    test('day key is zero padded and locale independent', () {
      expect(SajdaStatsService.dayKeyOf(DateTime(2026, 1, 5)), '2026-01-05');
      expect(SajdaStatsService.dayKeyOf(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('syncToday tracks counts and only counts new prayers', () async {
      await stats.syncToday(
        const DayProgress(
          fajr: true,
          dhuhr: true,
          completedCount: 2,
        ),
      );
      expect(stats.totalPrayers, 2);
      expect(stats.fajrCount, 1);
      expect(stats.completeDays, 0);
      expect(stats.activeDays, 1);
      expect(stats.countOn(today()), 2);

      await stats.syncToday(
        const DayProgress(
          fajr: true,
          dhuhr: true,
          asr: true,
          maghrib: true,
          isha: true,
          completedCount: 5,
          isDayComplete: true,
        ),
      );
      expect(stats.totalPrayers, 5);
      expect(stats.fajrCount, 1);
      expect(stats.completeDays, 1);
      expect(stats.countOn(today()), 5);

      await stats.syncToday(
        const DayProgress(
          dhuhr: true,
          asr: true,
          maghrib: true,
          isha: true,
          completedCount: 4,
        ),
      );
      expect(stats.totalPrayers, 4);
      expect(stats.fajrCount, 0);
      expect(stats.completeDays, 0);
    });

    test('syncToday keys the day in the streak timezone (A6)', () async {
      // A zone far enough from the device that the calendar day can differ.
      StreakClock.setTimezone('Pacific/Auckland');
      await stats.syncToday(
        const DayProgress(fajr: true, completedCount: 1),
      );
      expect(stats.todayKey, StreakClock.todayKey);
      expect(stats.todayKey, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(stats.dayCounts.containsKey(stats.todayKey), isTrue);
      expect(stats.fajrCount, 1);
      expect(stats.countOn(today()), 1);
    });

    test('per-prayer counts accumulate across backfilled days (A1)', () async {
      // History the app never opened as "today" — the only signal is the
      // server marking the day complete.
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(dateKey: '2026-10-01', day: 1, state: 'complete'),
          MonthDay(dateKey: '2026-10-02', day: 2, state: 'complete'),
          MonthDay(dateKey: '2026-10-03', day: 3, state: 'complete'),
          // Partial day: counts only, no way to know WHICH prayers.
          MonthDay(
            dateKey: '2026-10-04',
            day: 4,
            state: 'none',
            completedCount: 3,
          ),
        ],
      ));
      expect(stats.totalPrayers, 3 * 5 + 3);
      expect(stats.completeDays, 3);
      expect(stats.activeDays, 4);
      expect(stats.fajrCount, 3, reason: 'complete days prove Fajr was done');
      expect(stats.ishaCount, 3, reason: 'complete days prove Isha was done');

      // Re-merging the same month must not double-count.
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(dateKey: '2026-10-01', day: 1, state: 'complete'),
          MonthDay(dateKey: '2026-10-02', day: 2, state: 'complete'),
          MonthDay(dateKey: '2026-10-03', day: 3, state: 'complete'),
        ],
      ));
      expect(stats.fajrCount, 3);
      expect(stats.ishaCount, 3);
      expect(stats.totalPrayers, 18);
    });

    test('per-prayer counts survive a reload from the cache', () async {
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(dateKey: '2026-10-01', day: 1, state: 'complete'),
        ],
      ));
      expect(stats.fajrCount, 1);

      await stats.reload();
      expect(stats.fajrCount, 1);
      expect(stats.ishaCount, 1);
      expect(stats.totalPrayers, 5);
      expect(stats.completeDays, 1);
    });

    test('mergeHistory backfills counts and completes full days', () async {
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-01',
            day: 1,
            state: 'complete',
            completedCount: 0,
          ),
          MonthDay(
            dateKey: '2026-10-02',
            day: 2,
            state: 'none',
            completedCount: 3,
          ),
          MonthDay(
            dateKey: '2026-10-03',
            day: 3,
            state: 'none',
            completedCount: 0,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 1)), 5);
      expect(stats.countOn(DateTime(2026, 10, 2)), 3);
      expect(stats.countOn(DateTime(2026, 10, 3)), 0);
      expect(stats.totalPrayers, 8);
      expect(stats.completeDays, 1);
      expect(stats.activeDays, 2);
    });

    test('mergeHistory is server-authoritative, not add-only', () async {
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-01',
            day: 1,
            state: 'complete',
            completedCount: 5,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 1)), 5);

      // The server's row is the truth: a later, lower value replaces the
      // local one instead of being out-voted by it forever.
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-01',
            day: 1,
            state: 'none',
            completedCount: 2,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 1)), 2);
      expect(stats.totalPrayers, 2);
    });

    test('mergeHistory drops a day the server reports empty', () async {
      // A leftover day — previous account's cache, or a stale write — that
      // the signed-in server account has no record of must disappear, or it
      // colors the heatmap forever ("namaz I never prayed").
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-07',
            day: 7,
            state: 'none',
            completedCount: 4,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 7)), 4);
      expect(stats.totalPrayers, 4);

      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-07',
            day: 7,
            state: 'missed',
            completedCount: 0,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 7)), 0);
      expect(stats.totalPrayers, 0);
      expect(stats.activeDays, 0);
      expect(stats.dayCounts.containsKey('2026-10-07'), isFalse);
    });

    test('mergeHistory never inflates a corrupt complete row', () async {
      // Legacy rows were flagged isDayComplete after a SINGLE tick — the
      // server still carries completedCount: 1. Inflating that to a full day
      // is what unlocked badges and painted heatmap boxes for prayers that
      // were never read.
      await stats.mergeHistory(HistoryData(
        year: 2026,
        month: 10,
        calendar: const [
          MonthDay(
            dateKey: '2026-10-11',
            day: 11,
            state: 'complete',
            completedCount: 1,
          ),
        ],
      ));
      expect(stats.countOn(DateTime(2026, 10, 11)), 1);
      expect(stats.completeDays, 0);
      expect(stats.totalPrayers, 1);
    });

    test('tasbeeh and quiz counters accumulate and persist', () async {
      await stats.addTasbeehSet();
      await stats.addTasbeehSet();
      await stats.addQuizResult(7);
      await stats.addQuizResult(3);
      expect(stats.tasbeehSets, 2);
      expect(stats.quizCorrect, 10);
      expect(stats.quizDays, 1);

      await stats.reload();
      expect(stats.tasbeehSets, 2);
      expect(stats.quizCorrect, 10);
      expect(stats.quizDays, 1);
    });

    test('snapshot prefers the higher of current and best streak', () async {
      await stats.syncToday(
        const DayProgress(fajr: true, completedCount: 1),
      );
      final snap = stats.snapshot(currentStreak: 4, bestStreak: 9);
      expect(snap.currentStreak, 4);
      expect(snap.bestStreak, 9);
      expect(snap.totalPrayers, 1);
      expect(snap.fajrCount, 1);
      expect(snap.ishaCount, 0);

      final lower = stats.snapshot(currentStreak: 10, bestStreak: 2);
      expect(lower.bestStreak, 10);
    });

    test('corrupt persisted stats start clean instead of crashing', () async {
      SharedPreferences.setMockInitialValues({
        'sajda_stats_v1': '{not json',
      });
      await stats.reload();
      expect(stats.totalPrayers, 0);
      expect(stats.tasbeehSets, 0);
      expect(stats.quizCorrect, 0);
    });
  });
}
