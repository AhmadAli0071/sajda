import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/models/streak_v2.dart';
import 'package:sajda_dataplus/services/stats_backfill.dart';

void main() {
  HistoryData active(int year, int month) => HistoryData(
        year: year,
        month: month,
        calendar: [
          MonthDay(
            dateKey: '$year-${month.toString().padLeft(2, '0')}-01',
            day: 1,
            state: 'complete',
          ),
        ],
      );

  HistoryData empty(int year, int month) =>
      HistoryData(year: year, month: month, calendar: const []);

  test('stops after N consecutive empty months', () async {
    // Reference June 2026: June + May active, then Apr/Mar/Feb empty.
    final activeMonths = {6, 5};
    final fetchedMonths = <String>[];
    final merged = <String>[];

    final count = await backfillStatsHistory(
      now: DateTime(2026, 6, 15),
      fetch: (year, month) async {
        fetchedMonths.add('$year-$month');
        return activeMonths.contains(month)
            ? active(year, month)
            : empty(year, month);
      },
      merge: (history) async => merged.add('${history.year}-${history.month}'),
    );

    // 2 active + 3 empty = 5 walked before the empty-streak guard trips.
    expect(count, 5);
    expect(fetchedMonths, hasLength(5));
    expect(merged, fetchedMonths, reason: 'every fetched month is merged');
    expect(fetchedMonths.first, '2026-6');
    expect(fetchedMonths.last, '2026-2');
  });

  test('walks back to maxMonths when every month is active', () async {
    final fetched = <String>[];

    final count = await backfillStatsHistory(
      now: DateTime(2026, 6, 15),
      maxMonths: 60,
      fetch: (year, month) async {
        fetched.add('$year-$month');
        return active(year, month);
      },
      merge: (_) async {},
    );

    expect(count, 60);
    expect(fetched, hasLength(60));
    expect(fetched.first, '2026-6');
    // 60 months back from June 2026 lands on July 2021.
    expect(fetched.last, '2021-7');
  });

  test('an active month resets the empty counter', () async {
    // Empty, empty, active, empty, empty -> the run never reaches 3 in a row
    // until the tail, so the walk continues past the first gap.
    final activeMonths = {4}; // April 2026 (i == 2 from June)
    final fetched = <String>[];

    final count = await backfillStatsHistory(
      now: DateTime(2026, 6, 15),
      fetch: (year, month) async {
        fetched.add('$year-$month');
        return activeMonths.contains(month)
            ? active(year, month)
            : empty(year, month);
      },
      merge: (_) async {},
    );

    // i0 Jun empty(1), i1 May empty(2), i2 Apr active(reset 0),
    // i3 Mar empty(1), i4 Feb empty(2), i5 Jan empty(3) -> stop.
    expect(count, 6);
    expect(fetched, hasLength(6));
  });

  test('respects a custom emptyMonthsBeforeStop', () async {
    final count = await backfillStatsHistory(
      now: DateTime(2026, 6, 15),
      emptyMonthsBeforeStop: 1,
      fetch: (_, _) async => empty(2026, 1),
      merge: (_) async {},
    );

    // First month is empty and the threshold is 1 -> stop immediately.
    expect(count, 1);
  });
}