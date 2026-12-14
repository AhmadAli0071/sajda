import 'package:flutter/foundation.dart';

import '../state/app_state.dart';
import '../state/streak_state.dart';
import 'api_client.dart';
import 'ayah_notification_service.dart';
import 'daily_reminder_service.dart';
import 'notification_log_service.dart';
import 'prayer_checkin_service.dart';
import 'prayer_notification_service.dart';
import 'ramadan_service.dart';

/// The ONE place every recurring local notification is (re)scheduled.
///
/// Boot, app-resume, Settings toggles and Grace Mode on/off all funnel
/// through [rescheduleAll] so a preference change can never leave stale
/// notifications alive (or cancel ones the user still wants).
class NotificationScheduler {
  NotificationScheduler._();

  /// Grace Mode protects the streak, so the "Did you pray?" check-ins that
  /// nag toward marking prayers are suppressed for as long as it is on.
  /// Azan (prayer time) alerts are NOT affected — they are a clock, not a
  /// streak prompt. Pure so the rule is unit-testable.
  static bool shouldScheduleCheckIns({
    required bool graceEnabled,
    required bool userEnabled,
  }) =>
      userEnabled && !graceEnabled;

  /// Schedules (or suppresses) every recurring notification for the current
  /// preferences. Never throws — each family is isolated so one failure
  /// cannot cancel the rest.
  static Future<void> rescheduleAll(AppState app, StreakState streak) async {
    final tz = app.locationTimezone;
    final grace = streak.graceEnabled;

    var zuhr = 13;
    var zuhrMin = 30;
    try {
      final times = await ApiClient.instance.getPrayerTimesFor(app);
      for (final p in times.prayers) {
        final parts = p.time.split(':');
        if (parts.length != 2) continue;
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h == null || m == null) continue;
        if (p.name == 'Dhuhr') {
          zuhr = h;
          zuhrMin = m;
        }
      }
      if (app.notificationsEnabled) {
        await PrayerNotificationService.instance.scheduleAll(
          times.prayers,
          isUrdu: app.isUrdu,
          timezone: tz,
          prayerModes: app.prayerNotificationModes,
          city: app.displayCityName,
          gender: app.gender,
        );
      } else {
        // Master toggle off — drop queued alarms AND their bell rows.
        await PrayerNotificationService.instance.cancelAll();
      }
      if (shouldScheduleCheckIns(
        graceEnabled: grace,
        userEnabled: app.prayerCheckinEnabled,
      )) {
        await PrayerCheckinService.instance.scheduleCheckIns(
          times.prayers,
          timezone: tz,
          gender: app.gender,
        );
      } else {
        // Grace Mode on (or the toggle is off): drop anything already
        // queued so a previously scheduled check-in cannot fire.
        await PrayerCheckinService.instance.cancelAll();
      }
    } catch (e) {
      debugPrint('NotificationScheduler: prayer scheduling failed: $e');
    }

    if (app.ayahNotificationsEnabled) {
      try {
        await AyahNotificationService.instance.scheduleNext7Days(
          hour: zuhr,
          minute: zuhrMin + 15,
          timezone: tz,
        );
      } catch (_) {}
    } else {
      await AyahNotificationService.instance.cancelAll();
    }
    if (app.dailyReminderEnabled) {
      try {
        await DailyReminderService.instance.scheduleNext7Days(
          timezone: tz,
          category: app.dailyReminderCategory,
          isUrdu: app.isUrdu,
          gender: app.gender,
        );
      } catch (_) {}
    } else {
      await DailyReminderService.instance.cancelAll();
    }
    if (app.ramadanRemindersEnabled && RamadanService.isRamadan()) {
      try {
        await RamadanService.scheduleIftarReminders(
          lat: app.lat ?? 0,
          lng: app.lng ?? 0,
          timezone: tz,
          method: app.prayerMethod,
          school: app.asrSchool,
          city: app.displayCityName,
          isUrdu: app.isUrdu,
        );
      } catch (_) {}
    }
    // Prune anything that aged out while the app was closed.
    try {
      await NotificationLogService.instance.pruneExpired();
    } catch (_) {}
  }
}
