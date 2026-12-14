import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'notification_router.dart';
import 'prayer_native_alarm.dart';

/// One in-app log row for a local (system-tray) notification.
class NotificationLogEntry {
  final String id;
  final String type;
  final String title;
  final String body;

  /// When the notification fires (schedule time) — the row becomes visible
  /// in the bell only once this instant has passed.
  final DateTime firesAt;

  /// System-tray id so swipe-dismiss / 24h prune can cancel the posted
  /// notification (plugin + native alarm space).
  final int? notifId;

  const NotificationLogEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.firesAt,
    this.notifId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'firesAt': firesAt.millisecondsSinceEpoch,
        if (notifId != null) 'notifId': notifId,
      };

  factory NotificationLogEntry.fromJson(Map<String, dynamic> j) =>
      NotificationLogEntry(
        id: j['id'] as String,
        type: j['type'] as String? ?? '',
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        firesAt: DateTime.fromMillisecondsSinceEpoch(
            (j['firesAt'] as num?)?.toInt() ?? 0),
        notifId: (j['notifId'] as num?)?.toInt(),
      );

  NotificationLogEntry copyWith({DateTime? firesAt}) => NotificationLogEntry(
        id: id,
        type: type,
        title: title,
        body: body,
        firesAt: firesAt ?? this.firesAt,
        notifId: notifId,
      );
}

/// Device-level log of every local notification the app posts, so the in-app
/// bell can show azan/dua/grace/etc. alongside the server group feed.
///
/// Entries are written at SCHEDULE time with a future [firesAt]; the bell
/// only surfaces them once [firesAt] has passed (and for at most 24h after).
class NotificationLogService {
  NotificationLogService._();
  static final NotificationLogService instance = NotificationLogService._();

  static const _kEntries = 'sajda_notification_log_v1';
  static const _kSeenAt = 'sajda_notification_log_seen_v1';
  static const _kDismissed = 'sajda_notification_log_dismissed_v1';
  static const _maxEntries = 200;
  static const _maxDismissed = 300;
  static const _ttl = Duration(hours: 24);

  List<NotificationLogEntry> _entries = [];
  final Set<String> _dismissed = {};
  DateTime? _seenAt;
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(_kEntries);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        _entries = list
            .map((e) => NotificationLogEntry.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {
      _entries = [];
    }
    try {
      final raw = prefs.getString(_kDismissed);
      if (raw != null && raw.isNotEmpty) {
        _dismissed
            .addAll((jsonDecode(raw) as List).map((e) => e.toString()));
      }
    } catch (_) {}
    final seenMs = prefs.getInt(_kSeenAt);
    _seenAt =
        seenMs == null ? null : DateTime.fromMillisecondsSinceEpoch(seenMs);
    _loaded = true;
    // Drop anything already past its 24h window on first load.
    await _pruneExpired(silent: true);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kEntries, jsonEncode(_entries.map((e) => e.toJson()).toList()));
    await prefs.setString(
        _kDismissed, jsonEncode(_dismissed.toList(growable: false)));
    if (_seenAt != null) {
      await prefs.setInt(_kSeenAt, _seenAt!.millisecondsSinceEpoch);
    }
  }

  /// Append (or replace by id) a log row. [firesAt] is the moment the
  /// notification will/did fire — future times hide the row until then.
  Future<void> log({
    required String id,
    required String type,
    required String title,
    required String body,
    required DateTime firesAt,
    int? notifId,
  }) async {
    await _ensureLoaded();
    final entry = NotificationLogEntry(
      id: id,
      type: type,
      title: title,
      body: body,
      firesAt: firesAt,
      notifId: notifId,
    );
    _entries.removeWhere((e) => e.id == id);
    _entries.add(entry);
    _entries.sort((a, b) => b.firesAt.compareTo(a.firesAt));
    if (_entries.length > _maxEntries) {
      _entries = _entries.sublist(0, _maxEntries);
    }
    await _persist();
  }

  /// Remove not-yet-fired rows whose id starts with any of [prefixes] —
  /// called when a notification family is cancelled/disabled so stale
  /// future rows never appear in the bell.
  Future<void> cancelPending(Iterable<String> prefixes) async {
    await _ensureLoaded();
    final before = _entries.length;
    _entries.removeWhere((e) =>
        e.firesAt.isAfter(DateTime.now()) &&
        prefixes.any((p) => e.id.startsWith(p)));
    if (_entries.length != before) await _persist();
  }

  /// Rows the bell should show: fired, within 24h, not swipe-dismissed.
  Future<List<NotificationLogEntry>> visible() async {
    await _ensureLoaded();
    final now = DateTime.now();
    final cutoff = now.subtract(_ttl);
    return _entries
        .where((e) =>
            !e.firesAt.isAfter(now) &&
            e.firesAt.isAfter(cutoff) &&
            !_dismissed.contains(e.id))
        .toList()
      ..sort((a, b) => b.firesAt.compareTo(a.firesAt));
  }

  /// Unread count for the badge: visible rows newer than the local marker.
  Future<int> unreadCount() async {
    await _ensureLoaded();
    final now = DateTime.now();
    final cutoff = now.subtract(_ttl);
    final seen = _seenAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return _entries
        .where((e) =>
            !e.firesAt.isAfter(now) &&
            e.firesAt.isAfter(cutoff) &&
            e.firesAt.isAfter(seen) &&
            !_dismissed.contains(e.id))
        .length;
  }

  Future<DateTime?> get seenAt async {
    await _ensureLoaded();
    return _seenAt;
  }

  /// Mark every local row read (paired with the server's mark-all-read).
  Future<void> markSeen() async {
    await _ensureLoaded();
    _seenAt = DateTime.now();
    await _persist();
  }

  /// Swipe-dismiss: drop the row AND cancel the posted tray notification.
  Future<void> dismiss(String id) async {
    await _ensureLoaded();
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    _entries.removeWhere((e) => e.id == id);
    _dismissed.add(id);
    if (_dismissed.length > _maxDismissed) {
      final excess = _dismissed.length - _maxDismissed;
      _dismissed.removeAll(_dismissed.take(excess).toSet());
    }
    await _persist();
    if (entry?.notifId != null) {
      await _cancelTray(entry!.notifId!);
    }
  }

  /// Server-feed row swipe-dismissed locally (no server delete API).
  Future<void> dismissServerId(String serverId) async {
    await _ensureLoaded();
    _dismissed.add('srv_$serverId');
    if (_dismissed.length > _maxDismissed) {
      final excess = _dismissed.length - _maxDismissed;
      _dismissed.removeAll(_dismissed.take(excess).toSet());
    }
    await _persist();
  }

  bool isServerDismissed(String serverId) {
    // _dismissed may not be loaded yet in sync getters used by UI after an
    // async refresh — callers go through [visibleServerFilter] instead.
    return _dismissed.contains('srv_$serverId');
  }

  /// Filter server feed items through the local dismiss set.
  Future<List<T>> filterDismissed<T>(
      List<T> items, String Function(T) idOf) async {
    await _ensureLoaded();
    return items.where((i) => !_dismissed.contains('srv_${idOf(i)}')).toList();
  }

  /// Drop rows older than 24h and cancel their tray notifications so the
  /// system tray mirrors the bell. Called on app resume and bell open.
  Future<void> pruneExpired() async {
    await _ensureLoaded();
    await _pruneExpired(silent: false);
  }

  Future<void> _pruneExpired({required bool silent}) async {
    final now = DateTime.now();
    final cutoff = now.subtract(_ttl);
    final stale = _entries.where((e) => e.firesAt.isBefore(cutoff)).toList();
    if (stale.isEmpty) return;
    _entries.removeWhere((e) => e.firesAt.isBefore(cutoff));
    await _persist();
    if (!silent) {
      for (final e in stale) {
        if (e.notifId != null) await _cancelTray(e.notifId!);
      }
    }
  }

  Future<void> _cancelTray(int notifId) async {
    try {
      await NotificationRouter.instance.plugin.cancel(id: notifId);
    } catch (_) {}
    try {
      await PrayerNativeAlarm.cancelAlarm(notifId);
    } catch (_) {}
  }
}
