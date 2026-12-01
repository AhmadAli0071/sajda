import 'date_service.dart';

/// Which calendar day the STREAK system is on.
///
/// The backend keys every streak day by `getTodayDateString(user.timezone)` —
/// the SELECTED LOCATION's timezone, not the device's (see
/// `test/streak_day_test.dart`). Anything that writes or compares a "today"
/// (stats sync, heatmap today cell, day-rollover watch) must go through this
/// clock, otherwise a device whose zone differs from the location rolls over
/// at the wrong instant and the heatmap's today cell is off by one.
///
/// [AppState.locationTimezone] keeps this in sync; the default matches the
/// app's own fallback zone so nothing breaks before location loads.
class StreakClock {
  StreakClock._();

  static String _timezone = 'Asia/Karachi';

  static String get timezone => _timezone;

  /// Called by AppState whenever the selected location (and its timezone)
  /// is known or changes. Empty values are ignored so a transient empty
  /// location can't silently fall back to UTC/device time.
  static void setTimezone(String timezone) {
    if (timezone.isNotEmpty) _timezone = timezone;
  }

  /// Today's date key (YYYY-MM-DD) in the streak timezone.
  static String get todayKey => keyOf(DateTime.now());

  /// Date key of [at] expressed in the streak timezone.
  static String keyOf(DateTime at) =>
      dateService.formatDateAsYYYYMMDD(date: at, timezone: _timezone);

  /// Calendar date of "today" in the streak timezone, as a plain
  /// (timezone-less) DateTime so it can be compared against grid cells.
  static DateTime get todayDate {
    final key = todayKey;
    return DateTime(
      int.parse(key.substring(0, 4)),
      int.parse(key.substring(5, 7)),
      int.parse(key.substring(8, 10)),
    );
  }
}
