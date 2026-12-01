import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/grace_reflections.dart';
import 'notification_router.dart';

/// Grace Mode — private daily Islamic reflection notification.
///
/// The notification uses a NEUTRAL title and the reflection text only; it
/// NEVER mentions menstruation or Grace Mode on the lock screen. Mirrors
/// [DailyReminderService] scheduling (next 7 days, user timezone).
class GraceNotificationService {
  GraceNotificationService._();
  static final GraceNotificationService instance = GraceNotificationService._();

  static const _channelId = 'grace_reflection';
  static const _channelName = 'Daily Reflection';
  static const _baseId = 9700;
  static const _slots = 8;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    await NotificationRouter.instance.ensureInitialized();
    await NotificationRouter.instance.plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'A short daily Islamic reflection',
          importance: Importance.high,
        ));
    _initialized = true;
  }

  /// Schedule the next 7 daily reflections at [hour]:[minute] in [timezone].
  Future<void> scheduleNext7Days({
    required String timezone,
    int hour = 8,
    int minute = 0,
    bool isUrdu = false,
  }) async {
    await init();
    await cancelAll();
    final tz.Location location;
    try {
      location = tz.getLocation(timezone);
    } catch (_) {
      return;
    }
    final now = tz.TZDateTime.now(location);
    for (var i = 0; i < 7; i++) {
      final date = tz.TZDateTime(location, now.year, now.month, now.day + i);
      final reflection =
          graceReflectionForDay(DateTime(date.year, date.month, date.day));
      final when = tz.TZDateTime(
          location, date.year, date.month, date.day, hour, minute);
      if (!when.isAfter(now)) continue;
      // Neutral title — no reference to Grace Mode / menstruation.
      final title = isUrdu ? 'آج کا تذکرہ' : 'Daily Reflection';
      final body = (isUrdu ? reflection.textUr : reflection.textEn);
      await NotificationRouter.instance.plugin.zonedSchedule(
        id: _baseId + i,
        title: title,
        body: body.length > 180 ? '${body.substring(0, 180)}…' : body,
        scheduledDate: when,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'A short daily Islamic reflection',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({
          'type': 'grace_reflection',
          'id': reflection.id,
        }),
      );
    }
  }

  Future<void> cancelAll() async {
    for (var id = _baseId; id < _baseId + _slots; id++) {
      try {
        await NotificationRouter.instance.plugin.cancel(id: id);
      } catch (_) {}
    }
  }
}