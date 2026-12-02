import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/reminder_history_store.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Permanent history of every daily zikr/du'a reminder this device has
/// scheduled, delivered or opened. Reached from Settings → Notifications and
/// by tapping a reminder notification (deep link via [initialDateKey]).
class ReminderHistoryScreen extends StatefulWidget {
  final String? initialDateKey;
  const ReminderHistoryScreen({super.key, this.initialDateKey});

  @override
  State<ReminderHistoryScreen> createState() => _ReminderHistoryScreenState();
}

class _ReminderHistoryScreenState extends State<ReminderHistoryScreen> {
  bool _openingInitial = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaitedRefresh();
      _openInitialIfAny();
    });
  }

  Future<void> unawaitedRefresh() async {
    await ReminderHistoryStore.instance.reconcile();
    if (mounted) setState(() {});
  }

  /// Deep link: jump straight to the reminder the user tapped.
  Future<void> _openInitialIfAny() async {
    final key = widget.initialDateKey;
    if (key == null || _openingInitial) return;
    _openingInitial = true;
    await ReminderHistoryStore.instance.load();
    if (!mounted) return;
    final entry = ReminderHistoryStore.instance.entries
        .where((e) => e.dateKey == key)
        .firstOrNull;
    if (entry != null) {
      final app = context.read<AppState>();
      _showEntry(context, app, entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final entries = ReminderHistoryStore.instance.entries;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        title: Text(app.t('Reminder history', 'یاد دہانیوں کی تاریخ')),
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              tooltip: app.t('Clear', 'صاف کریں'),
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _confirmClear(app),
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 44,
                      color: isDark ? AppColors.darkMuted : AppColors.lightMutedText,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      app.t('No reminders yet', 'ابھی کوئی یاد دہانی نہیں'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      app.t(
                        'Reminders you receive will be kept here permanently.',
                        'آپ کو ملنے والی یاد دہانیں یہاں مستقل محفوظ ہوں گی۔',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: unawaitedRefresh,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                itemCount: entries.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        app.t('All received reminders', 'تمام ملنے والی یاد دہانیاں'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    );
                  }
                  final e = entries[i - 1];
                  return _HistoryRow(
                    entry: e,
                    isDark: isDark,
                    onTap: () => _showEntry(context, app, e),
                  );
                },
              ),
            ),
    );
  }

  Future<void> _confirmClear(AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.t('Clear reminder history?', 'یاد دہانیوں کی تاریخ صاف کریں؟')),
        content: Text(
          app.t(
            'This only clears the local history on this device. Future reminders are unaffected.',
            'یہ صرف اس ڈیوائس پر مقامی تاریخ صاف کرتی ہے۔ آنے والی یاد دہانیاں متاثر نہیں ہوتیں۔',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(app.t('Cancel', 'منسوخ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(app.t('Clear', 'صاف کریں')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ReminderHistoryStore.instance.clear();
    if (mounted) setState(() {});
  }

  void _showEntry(BuildContext context, AppState app, ReminderHistoryEntry e) {
    final isUrdu = app.isUrdu;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isUrdu ? e.titleUr : e.titleEn,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                _statusLabel(app, e.status),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: e.status == 'opened'
                      ? AppColors.primary
                      : Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                e.body,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
              if (e.source.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  e.source,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () {
                  final text = '${e.body}\n\n— ${e.source}\n\n'
                      'Shared from the Sajda app\n'
                      'https://play.google.com/store/apps/details?id=com.sajda.dataplus';
                  SharePlus.instance.share(ShareParams(text: text));
                },
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(app.t('Share this reminder', 'یہ یاد دہانی شیئر کریں')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel(AppState app, String status) => switch (status) {
        'opened' => app.t('Opened', 'کھولا گیا'),
        'delivered' => app.t('Delivered', 'موصول ہوا'),
        'cancelled' => app.t('Cancelled', 'منسوخ'),
        _ => app.t('Scheduled', 'scheduled'),
      };
}

class _HistoryRow extends StatelessWidget {
  final ReminderHistoryEntry entry;
  final bool isDark;
  final VoidCallback onTap;

  const _HistoryRow({
    required this.entry,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final kind = entry.kind == 'zikr'
        ? app.t('Zikr', 'ذکر')
        : app.t('Du\'a', 'دعا');
    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.lightCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _dayLabel(entry.dateKey),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.isUrdu ? entry.titleUr : entry.titleEn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$kind · ${_monthDay(entry.dateKey)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                entry.status == 'opened'
                    ? Icons.mark_email_read_rounded
                    : entry.status == 'delivered'
                        ? Icons.notifications_active_rounded
                        : entry.status == 'cancelled'
                            ? Icons.notifications_off_outlined
                            : Icons.schedule_rounded,
                size: 17,
                color: entry.status == 'opened'
                    ? AppColors.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _dayLabel(String dateKey) {
    final parts = dateKey.split('-');
    return parts.length == 3 ? parts[2] : '--';
  }

  static String _monthDay(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return dateKey;
    final m = int.tryParse(parts[1]) ?? 1;
    final d = int.tryParse(parts[2]) ?? 0;
    return '${_months[m - 1]} $d';
  }
}
