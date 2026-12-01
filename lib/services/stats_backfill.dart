import '../models/streak_v2.dart';

/// Walks a user's month history backwards and hands every month to [merge].
///
/// Replaces the old fixed 3-month window: volume badges (prayers_500,
/// prayers_1000, active_100) can only unlock once EVERY recorded month has
/// been merged into local stats, not just the most recent quarter.
///
/// Stops at whichever comes first:
///   • [maxMonths] months walked back, or
///   • [emptyMonthsBeforeStop] consecutive months with no recorded prayer —
///     so a returning user's multi-year gap doesn't cost dozens of requests.
///
/// Returns the number of months actually fetched (useful for diagnostics
/// and tests).
Future<int> backfillStatsHistory({
  required Future<HistoryData> Function(int year, int month) fetch,
  required Future<void> Function(HistoryData history) merge,
  DateTime? now,
  int maxMonths = 60,
  int emptyMonthsBeforeStop = 3,
}) async {
  final reference = now ?? DateTime.now();
  var empty = 0;
  var fetched = 0;
  for (var i = 0; i < maxMonths && empty < emptyMonthsBeforeStop; i++) {
    final month = DateTime(reference.year, reference.month - i);
    final history = await fetch(month.year, month.month);
    fetched++;
    await merge(history);
    final anyActive = history.calendar.any(
      (d) => d.completedCount > 0 || d.state == 'complete',
    );
    empty = anyActive ? 0 : empty + 1;
  }
  return fetched;
}
