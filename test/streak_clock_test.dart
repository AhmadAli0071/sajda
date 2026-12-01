import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/services/streak_clock.dart';

void main() {
  tearDown(() => StreakClock.setTimezone('Asia/Karachi'));

  group('StreakClock', () {
    test('defaults to the app fallback zone', () {
      expect(StreakClock.timezone, 'Asia/Karachi');
    });

    test('setTimezone ignores empty values', () {
      StreakClock.setTimezone('Pacific/Auckland');
      expect(StreakClock.timezone, 'Pacific/Auckland');
      StreakClock.setTimezone('');
      expect(StreakClock.timezone, 'Pacific/Auckland');
    });

    test('keyOf maps an instant to the configured zone day', () {
      // 2026-09-06 18:59 UTC == 2026-09-06 23:59 Karachi, but already
      // 2026-09-07 06:59 in Auckland.
      final instant = DateTime.utc(2026, 9, 6, 18, 59);

      StreakClock.setTimezone('Asia/Karachi');
      expect(StreakClock.keyOf(instant), '2026-09-06');

      StreakClock.setTimezone('Pacific/Auckland');
      expect(StreakClock.keyOf(instant), '2026-09-07');
    });

    test('todayKey is a zero-padded YYYY-MM-DD in the streak zone', () {
      expect(StreakClock.todayKey, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });

    test('todayDate is a plain midnight DateTime matching todayKey', () {
      final date = StreakClock.todayDate;
      expect(date.hour, 0);
      expect(date.minute, 0);
      expect(date.second, 0);
      final rebuilt =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      expect(rebuilt, StreakClock.todayKey);
    });
  });
}