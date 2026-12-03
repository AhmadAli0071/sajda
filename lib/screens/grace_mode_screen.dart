import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/grace_notification_service.dart';
import '../services/notification_scheduler.dart';
import '../services/prayer_notification_service.dart';
import '../state/app_state.dart';
import '../state/streak_state.dart';
import '../theme/app_theme.dart';

/// Grace Mode — private streak protection during menstruation, plus an
/// optional daily Islamic reflection. Everything here is PRIVATE and is never
/// shared with group members.
class GraceModeScreen extends StatefulWidget {
  const GraceModeScreen({super.key});

  @override
  State<GraceModeScreen> createState() => _GraceModeScreenState();
}

class _GraceModeScreenState extends State<GraceModeScreen> {
  static const _kReflectionEnabled = 'sajda_grace_reflection_enabled';
  static const _kReflectionHour = 'sajda_grace_reflection_hour';
  static const _kReflectionMinute = 'sajda_grace_reflection_minute';

  bool _reflectionEnabled = false;
  TimeOfDay _reflectionTime = const TimeOfDay(hour: 8, minute: 0);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    // Ensure the latest private grace state is available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StreakState>().refreshGrace();
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _reflectionEnabled = prefs.getBool(_kReflectionEnabled) ?? false;
      final h = prefs.getInt(_kReflectionHour) ?? 8;
      final m = prefs.getInt(_kReflectionMinute) ?? 0;
      _reflectionTime = TimeOfDay(hour: h, minute: m);
    });
  }

  Future<void> _setReflectionEnabled(bool value, AppState app) async {
    // Grace reflections are written for women — never schedule them for a
    // user who identified as male.
    if (value && app.gender == 'male') return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kReflectionEnabled, value);
    if (!mounted) return;
    setState(() => _reflectionEnabled = value);
    if (value) {
      final granted = await PrayerNotificationService.instance
          .requestNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        showAppSnack(
          context,
          app.t(
            'Notification permission is off — enable it in system settings for the daily reflection',
            'اطلاعات کی اجازت بند ہے — روزانہ تذکرے کے لیے سسٹم ترتیبات میں اجازت دیں',
          ),
          error: true,
        );
        await prefs.setBool(_kReflectionEnabled, false);
        if (mounted) setState(() => _reflectionEnabled = false);
        return;
      }
      await GraceNotificationService.instance.scheduleNext7Days(
        timezone: app.locationTimezone,
        hour: _reflectionTime.hour,
        minute: _reflectionTime.minute,
        isUrdu: app.isUrdu,
      );
    } else {
      await GraceNotificationService.instance.cancelAll();
    }
  }

  Future<void> _pickTime(AppState app) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reflectionTime,
      helpText: app.t('Reflection time', 'تذکرے کا وقت'),
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kReflectionHour, picked.hour);
    await prefs.setInt(_kReflectionMinute, picked.minute);
    if (!mounted) return;
    setState(() => _reflectionTime = picked);
    if (_reflectionEnabled) {
      await GraceNotificationService.instance.scheduleNext7Days(
        timezone: app.locationTimezone,
        hour: picked.hour,
        minute: picked.minute,
        isUrdu: app.isUrdu,
      );
    }
  }

  Future<void> _confirmEnable(AppState app) async {
    final streak = context.read<StreakState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.t('Turn on Grace Mode?', 'رحمت موڈ آن کریں؟')),
        content: Text(
          app.t(
            'Your personal streak will be protected while Grace Mode is on — you do not need to complete prayers to keep it. This information is completely private and is never shared with your group.',
            'رحمت موڈ آن ہونے تک آپ کا ذاتی سلسلہ محفوظ رہے گا — اسے برقرار رکھنے کے لیے نماز مکمل کرنا ضروری نہیں۔ یہ معلومات مکمل طور پر نجی ہیں اور آپ کے گروپ کے ساتھ کبھی شیئر نہیں ہوتیں۔',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(app.t('Cancel', 'منسوخ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(app.t('Turn on', 'آن کریں')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final err = await streak.enableGrace();
    // Grace Mode suppresses the "Did you pray?" check-ins — apply it now so
    // an already-queued nudge cannot fire after activation.
    if (err == null) {
      await NotificationScheduler.rescheduleAll(app, streak);
      // Private motivational notification — appears in the tray like the
      // daily reflections (same channel). Request permission first so it
      // actually shows; failures are non-fatal.
      try {
        final granted = await PrayerNotificationService.instance
            .requestNotificationPermission();
        if (granted) {
          await GraceNotificationService.instance
              .showMotivation(isUrdu: app.isUrdu);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(
      context,
      err == null
          ? app.t('Grace Mode is on. Your streak is protected.',
              'رحمت موڈ آن ہے۔ آپ کا سلسلہ محفوظ ہے۔')
          : app.t('Could not turn on Grace Mode. Please try again.',
              'رحمت موڈ آن نہیں ہو سکا۔ دوبارہ کوشش کریں۔'),
      error: err != null,
    );
  }

  Future<void> _confirmDisable(AppState app) async {
    final streak = context.read<StreakState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.t('Turn off Grace Mode?', 'رحمت موڈ آف کریں؟')),
        content: Text(
          app.t(
            'This ends the protected period. Normal prayer tracking resumes from the next applicable prayer/day. Your streak so far stays intact.',
            'اس سے محفوظ مدت ختم ہو جائے گی۔ معمول کی نماز ٹریکنگ اگلی نماز/دن سے دوبارہ شروع ہو گی۔ آپ کا اب تک کا سلسلہ محفوظ رہے گا۔',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(app.t('Cancel', 'منسوخ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(app.t('Turn off', 'آف کریں')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final err = await streak.disableGrace();
    // Tracking resumes — re-run the whole scheduler so check-ins come back.
    if (err == null) {
      await NotificationScheduler.rescheduleAll(app, streak);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(
      context,
      err == null
          ? app.t('Grace Mode is off. Normal tracking resumed.',
              'رحمت موڈ آف ہے۔ معمول کی ٹریکنگ دوبارہ شروع۔')
          : app.t('Could not turn off Grace Mode. Please try again.',
              'رحمت موڈ آف نہیں ہو سکا۔ دوبارہ کوشش کریں۔'),
      error: err != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final streak = context.watch<StreakState>();
    final active = streak.graceEnabled;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(app.t('Grace Mode', 'رحمت موڈ')),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Calm hero
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primary.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.self_improvement_rounded, color: primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        app.t('Grace Mode', 'رحمت موڈ'),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  app.t(
                    'A private, respectful way to keep your personal streak during your period — no need to complete prayers, and nothing is shared with your group.',
                    'ماہواری کے دوران اپنا ذاتی سلسلہ برقرار رکھنے کا نجی اور باوقار طریقہ — نماز مکمل کرنے کی ضرورت نہیں، اور آپ کے گروپ کے ساتھ کچھ شیئر نہیں ہوتا۔',
                  ),
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Status
          Row(
            children: [
              Icon(
                active ? Icons.verified_rounded : Icons.shield_outlined,
                color: active ? primary : AppColors.textSub(isDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  active
                      ? app.t('Status: Active', 'حالت: فعال')
                      : app.t('Status: Off', 'حالت: بند'),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Turn on / off
          if (_busy)
            const Center(child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(),
            ))
          else if (!active)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _confirmEnable(app),
                icon: const Icon(Icons.favorite_rounded),
                label: Text(app.t('Turn ON', 'آن کریں')),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmDisable(app),
                icon: const Icon(Icons.favorite_border_rounded),
                label: Text(app.t('Turn OFF', 'آف کریں')),
              ),
            ),
          const SizedBox(height: 20),

          // Daily reflection (female-specific content — never offered to
          // users who identified as male).
          if (app.gender != 'male')
            _Card(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _reflectionEnabled,
                    onChanged: (v) => _setReflectionEnabled(v, app),
                    title: Text(app.t('Daily Islamic reflection',
                        'روزانہ اسلامی تذکرہ')),
                    subtitle: Text(app.t(
                        'One gentle reminder a day',
                        'روزانہ ایک نرم یاد دہانی')),
                    secondary: Icon(Icons.auto_awesome_rounded, color: primary),
                  ),
                  if (_reflectionEnabled) ...[
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.schedule_rounded, color: primary),
                      title: Text(app.t('Time', 'وقت')),
                      trailing: Text(_reflectionTime.format(context)),
                      onTap: () => _pickTime(app),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),

          // Privacy note
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_rounded,
                  size: 18, color: AppColors.textSub(isDark)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  app.t(
                    'Your Grace Mode status and dates are private. Group members never see them, and no period-related notification is ever sent to your group.',
                    'آپ کی رحمت موڈ کی حالت اور تاریخیں نجی ہیں۔ گروپ والوں کو کبھی نظر نہیں آتیں، اور گروپ کو ماہواری سے متعلق کوئی اطلاع نہیں بھیجی جاتی۔',
                  ),
                  style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: AppColors.textSub(isDark)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Material (not a DecoratedBox) so ListTile ink/background paint correctly.
    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.lightCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
            color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: child,
      ),
    );
  }
}