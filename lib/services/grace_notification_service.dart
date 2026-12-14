import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/grace_reflections.dart';
import 'notification_log_service.dart';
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
  static const _motivationId = 9799;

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
      await NotificationLogService.instance.log(
        id: 'grace_${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}_$_baseId$i',
        type: 'grace_reflection',
        title: title,
        body: body.length > 180 ? '${body.substring(0, 180)}…' : body,
        firesAt:
            DateTime.fromMillisecondsSinceEpoch(when.millisecondsSinceEpoch),
        notifId: _baseId + i,
      );
    }
  }

  Future<void> cancelAll() async {
    for (var id = _baseId; id < _baseId + _slots; id++) {
      try {
        await NotificationRouter.instance.plugin.cancel(id: id);
      } catch (_) {}
    }
    await NotificationLogService.instance.cancelPending(const ['grace_']);
  }

  /// Show an immediate, PRIVATE Islamic + motivational notification when Grace
  /// Mode is turned on. Uses the same neutral channel as the daily reflections
  /// so it appears in the notification tray exactly like them. The title/body
  /// never mention menstruation or Grace Mode on the lock screen.
  Future<void> showMotivation({bool isUrdu = false}) async {
    await init();
    final title = isUrdu ? 'آپ کا سلسلہ محفوظ ہے' : 'Your streak is protected';
    // Islamic + motivational: a short Qur'anic reminder plus gentle
    // encouragement. Private — no reference to the protected period.
    final verse = _motivationVerses(isUrdu)[
        DateTime.now().day % _motivationVerses(isUrdu).length];
    final body = isUrdu
        ? '$verse آرام کریں اور اپنا خیال رکھیں — آپ بہت اچھا کر رہی ہیں۔'
        : '$verse Rest and take care of yourself — you are doing great.';
    try {
      await NotificationRouter.instance.plugin.show(
        id: _motivationId,
        title: title,
        body: body,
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
      );
    } catch (_) {
      // Notification permission may be off — never crash the enable flow.
    }
    await NotificationLogService.instance.log(
      id: 'grace_motivation_${DateTime.now().millisecondsSinceEpoch}',
      type: 'grace_motivation',
      title: title,
      body: body,
      firesAt: DateTime.now(),
      notifId: _motivationId,
    );
  }

  static List<String> _motivationVerses(bool isUrdu) => isUrdu
      ? const [
          '«اللہ کسی جان پر اس کی طاقت سے زیادہ بوجھ نہیں ڈالتا» (قرآن ۲:۲۸۶)۔',
          '«بے شک اللہ صابرین کے ساتھ ہے» (قرآن ۲:۱۵۳)۔',
          '«ہر تنگی کے ساتھ آسانی ہے» (قرآن ۹۴:۵)۔',
        ]
      : const [
          'Allah does not burden a soul beyond its capacity (Quran 2:286).',
          'Indeed, Allah is with the patient (Quran 2:153).',
          'Indeed, with hardship comes ease (Quran 94:5).',
        ];
}