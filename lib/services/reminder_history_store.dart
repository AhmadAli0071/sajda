import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_router.dart';

/// One row of the permanent daily-reminder history.
///
/// A reminder is written when it is scheduled, promoted to `delivered` once
/// the alarm has actually fired (reconciled against the OS pending list) and
/// to `opened` when the user taps the notification. Entries survive app
/// restarts, reboots and reinstalls-with-backup because they live in
/// SharedPreferences, not in memory.
class ReminderHistoryEntry {
  final String dateKey; // yyyy-MM-dd — the day the reminder belongs to
  final String reminderId;
  final String kind; // zikr | dua
  final String titleEn;
  final String titleUr;
  final String body;
  final String source;
  final String status; // scheduled | delivered | opened | cancelled
  final int notifId;
  final DateTime scheduledFor;
  final DateTime updatedAt;

  const ReminderHistoryEntry({
    required this.dateKey,
    required this.reminderId,
    required this.kind,
    required this.titleEn,
    required this.titleUr,
    required this.body,
    required this.source,
    required this.status,
    required this.notifId,
    required this.scheduledFor,
    required this.updatedAt,
  });

  bool get isSeen => status == 'delivered' || status == 'opened';

  ReminderHistoryEntry copyWith({String? status, DateTime? updatedAt}) =>
      ReminderHistoryEntry(
        dateKey: dateKey,
        reminderId: reminderId,
        kind: kind,
        titleEn: titleEn,
        titleUr: titleUr,
        body: body,
        source: source,
        status: status ?? this.status,
        notifId: notifId,
        scheduledFor: scheduledFor,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'reminderId': reminderId,
        'kind': kind,
        'titleEn': titleEn,
        'titleUr': titleUr,
        'body': body,
        'source': source,
        'status': status,
        'notifId': notifId,
        'scheduledFor': scheduledFor.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ReminderHistoryEntry.fromJson(Map<String, dynamic> j) =>
      ReminderHistoryEntry(
        dateKey: j['dateKey'] as String,
        reminderId: j['reminderId'] as String? ?? '',
        kind: j['kind'] as String? ?? 'zikr',
        titleEn: j['titleEn'] as String? ?? '',
        titleUr: j['titleUr'] as String? ?? '',
        body: j['body'] as String? ?? '',
        source: j['source'] as String? ?? '',
        status: j['status'] as String? ?? 'scheduled',
        notifId: (j['notifId'] as num?)?.toInt() ?? 0,
        scheduledFor:
            DateTime.tryParse(j['scheduledFor'] as String? ?? '') ??
                DateTime.now(),
        updatedAt:
            DateTime.tryParse(j['updatedAt'] as String? ?? '') ??
                DateTime.now(),
      );
}

class ReminderHistoryStore {
  ReminderHistoryStore._();
  static final ReminderHistoryStore instance = ReminderHistoryStore._();

  static const _prefKey = 'sajda_reminder_history_v1';
  static const _maxEntries = 90;

  static String dateKeyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  List<ReminderHistoryEntry> _entries = [];
  bool _loaded = false;

  /// Serialises every write so overlapping schedules/taps can't lose rows.
  Future<void> _chain = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _chain.then((_) => action());
    _chain = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Newest first.
  List<ReminderHistoryEntry> get entries => List.unmodifiable(_entries);

  /// Reads from disk at most once. MUST be called from inside an enqueued
  /// action (it does not chain itself — chaining here would deadlock against
  /// the caller).
  Future<void> _loadUnlocked() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    _entries = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _entries = list
            .whereType<Map<String, dynamic>>()
            .map(ReminderHistoryEntry.fromJson)
            .toList();
      } catch (_) {
        _entries = [];
      }
    }
    _loaded = true;
  }

  Future<void> load() => _enqueue(_loadUnlocked);

  Future<void> _persist() async {
    _entries.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    if (_entries.length > _maxEntries) {
      _entries = _entries.sublist(0, _maxEntries);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefKey,
      jsonEncode(_entries.map((e) => e.toJson()).toList()),
    );
  }

  ReminderHistoryEntry? _byDate(String dateKey) {
    for (final e in _entries) {
      if (e.dateKey == dateKey) return e;
    }
    return null;
  }

  /// Upserts today's (or [dateKey]'s) reminder. Re-scheduling the SAME day
  /// never creates a duplicate row; a reused notification id is handed over
  /// cleanly to the new date instead of leaving the old row dangling.
  Future<void> recordScheduled({
    required String dateKey,
    required String reminderId,
    required String kind,
    required String titleEn,
    required String titleUr,
    required String body,
    required String source,
    required int notifId,
    required DateTime scheduledFor,
  }) =>
      _enqueue(() async {
        await _loadUnlocked();
        final now = DateTime.now();
        for (var i = 0; i < _entries.length; i++) {
          final e = _entries[i];
          if (e.notifId == notifId && e.dateKey != dateKey) {
            // This id was reassigned: the old alarm is gone.
            final status = e.scheduledFor.isAfter(now) ? 'cancelled' : 'delivered';
            _entries[i] = e.copyWith(status: status, updatedAt: now);
          }
        }
        final existing = _byDate(dateKey);
        final entry = ReminderHistoryEntry(
          dateKey: dateKey,
          reminderId: reminderId,
          kind: kind,
          titleEn: titleEn,
          titleUr: titleUr,
          body: body,
          source: source,
          status: 'scheduled',
          notifId: notifId,
          scheduledFor: scheduledFor,
          updatedAt: now,
        );
        if (existing != null) {
          _entries[_entries.indexOf(existing)] = entry;
        } else {
          _entries.add(entry);
        }
        await _persist();
      });

  /// The user tapped the notification for [dateKey].
  Future<void> markOpened(String dateKey) => _enqueue(() async {
        await _loadUnlocked();
        final e = _byDate(dateKey);
        if (e == null || e.status == 'opened') return;
        _entries[_entries.indexOf(e)] =
            e.copyWith(status: 'opened', updatedAt: DateTime.now());
        await _persist();
      });

  /// Reminders were cancelled before firing (toggle off / Grace Mode).
  Future<void> cancelScheduled() => _enqueue(() async {
        await _loadUnlocked();
        final now = DateTime.now();
        var changed = false;
        for (var i = 0; i < _entries.length; i++) {
          if (_entries[i].status == 'scheduled') {
            _entries[i] =
                _entries[i].copyWith(status: 'cancelled', updatedAt: now);
            changed = true;
          }
        }
        if (changed) await _persist();
      });

  /// Promotes `scheduled` rows to `delivered` (or `cancelled`) by comparing
  /// them with the OS pending-notification list: anything overdue that is no
  /// longer queued has already fired. Safe when the plugin is unavailable
  /// (tests / unsupported platforms) — it simply does nothing.
  Future<void> reconcile() async {
    final Set<int> pending = {};
    try {
      final List<PendingNotificationRequest> reqs =
          await NotificationRouter.instance.plugin.pendingNotificationRequests();
      for (final r in reqs) {
        pending.add(r.id);
      }
    } catch (_) {
      return;
    }
    await reconcileWith(pending);
  }

  /// Pure status reconciliation against a known set of still-queued ids.
  Future<void> reconcileWith(Set<int> pendingIds) => _enqueue(() async {
        await _loadUnlocked();
        if (_entries.every((e) => e.status != 'scheduled')) return;
        final now = DateTime.now();
        var changed = false;
        for (var i = 0; i < _entries.length; i++) {
          final e = _entries[i];
          if (e.status != 'scheduled') continue;
          if (pendingIds.contains(e.notifId)) continue;
          final status = e.scheduledFor.isAfter(now) ? 'cancelled' : 'delivered';
          _entries[i] = e.copyWith(status: status, updatedAt: now);
          changed = true;
        }
        if (changed) await _persist();
      });

  /// Test / account-switch helper: drops every row.
  Future<void> clear() => _enqueue(() async {
        _entries = [];
        _loaded = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefKey);
      });

  /// Test-only: forget the in-memory copy and re-read whatever is currently
  /// on disk (used to prove rows survive a reload, and that corrupt JSON is
  /// discarded instead of crashing).
  @visibleForTesting
  Future<void> reloadFromDisk() => _enqueue(() async {
        _entries = [];
        _loaded = false;
        await _loadUnlocked();
      });
}
