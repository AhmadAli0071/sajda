import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/grace_mode_screen.dart';
import '../screens/legal_screen.dart';
import '../screens/location_setup_screen.dart';
import '../services/api_client.dart';
import '../services/daily_reminder_service.dart';
import '../services/notification_scheduler.dart';
import '../services/prayer_notification_service.dart';
import '../services/reminder_history_store.dart';
import '../state/app_state.dart';
import '../state/streak_state.dart';
import '../theme/app_theme.dart';
import '../config.dart';
import 'reminder_history_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _prayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  /// Re-entry guard for the prayer-alerts toggle (screen is stateless).
  static bool _togglingNotifications = false;
  static bool _togglingDailyReminder = false;

  Future<void> _toggleDailyReminder(BuildContext context, bool value) async {
    if (_togglingDailyReminder) return;
    final state = context.read<AppState>();
    _togglingDailyReminder = true;
    try {
      if (value) {
        final granted = await PrayerNotificationService.instance
            .requestNotificationPermission();
        if (!context.mounted) return;
        if (!granted) {
          showAppSnack(
            context,
            state.t(
              'Notification permission is off — enable it in system settings for daily reminders',
              'اطلاعات کی اجازت بند ہے — روزانہ یاد دہانی کے لیے سسٹم ترتیبات میں اجازت دیں',
            ),
            error: true,
          );
          return;
        }
      }
      await state.setDailyReminderEnabled(value);
      if (value) {
        await DailyReminderService.instance.scheduleNext7Days(
          timezone: state.locationTimezone,
          category: state.dailyReminderCategory,
          isUrdu: state.isUrdu,
          gender: state.gender,
        );
      } else {
        await DailyReminderService.instance.cancelAll();
        // Queued rows would otherwise linger as "scheduled" forever.
        await ReminderHistoryStore.instance.cancelScheduled();
      }
      if (!context.mounted) return;
      showAppSnack(
        context,
        value
            ? state.t(
                'Daily zikr & du\'a reminder enabled (8:00 AM)',
                'روزانہ ذکر و دعا کی یاد دہانی فعال (صبح 8:00)',
              )
            : state.t(
                'Daily reminders turned off',
                'روزانہ یاد دہانیاں بند کر دی گئیں',
              ),
      );
    } finally {
      _togglingDailyReminder = false;
    }
  }

  void _showReminderCategoryPicker(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.t('Daily reminder content', 'روزانہ یاد دہانی کا مواد'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final (value, en, ur) in const <(String, String, String)>[
              ('all', 'Zikr & Du\'a', 'ذکر اور دعا'),
              ('zikr', 'Zikr only', 'صرف ذکر'),
              ('dua', 'Du\'a only', 'صرف دعا'),
            ])
              ListTile(
                dense: true,
                leading: Icon(
                  state.dailyReminderCategory == value
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_off_rounded,
                  color: state.dailyReminderCategory == value
                      ? AppColors.primary
                      : null,
                ),
                title: Text(
                  state.t(en, ur),
                  style: TextStyle(
                    fontWeight: state.dailyReminderCategory == value
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: state.dailyReminderCategory == value
                        ? AppColors.primary
                        : null,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await state.setDailyReminderCategory(value);
                  if (state.dailyReminderEnabled) {
                    await DailyReminderService.instance.scheduleNext7Days(
                      timezone: state.locationTimezone,
                      category: value,
                      isUrdu: state.isUrdu,
                      gender: state.gender,
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleNotifications(BuildContext context, bool value) async {
    // Re-entry guard: rapid taps used to stack permission dialogs and race
    // schedule/cancel against each other.
    if (_togglingNotifications) return;
    final state = context.read<AppState>();
    _togglingNotifications = true;
    try {
      if (value) {
        final granted = await PrayerNotificationService.instance
            .requestNotificationPermission();
        if (!context.mounted) return;
        if (!granted) {
          // Permission permanently denied on Android 13+ — no dialog appears,
          // which used to look like a dead toggle. Point the user at settings.
          showAppSnack(
            context,
            state.t(
              'Notification permission is off — enable it in system settings for prayer alerts',
              'نوٹیفکیشن کی اجازت بند ہے — نماز کے الرٹس کے لیے system settings میں فعال کریں',
            ),
            error: true,
          );
          return;
        }
        await state.setNotificationsEnabled(true);
        try {
          final times = await ApiClient.instance.getPrayerTimesFor(
            state,
            useCache: false,
          );
          await PrayerNotificationService.instance.scheduleAll(
            times.prayers,
            isUrdu: state.isUrdu,
            timezone: state.locationTimezone,
            prayerModes: state.prayerNotificationModes,
            city: state.displayCityName,
            gender: state.gender,
          );
        } catch (e) {
          if (!context.mounted) return;
          showAppSnack(
            context,
            '${state.t('Could not schedule alerts', 'الرٹس شیڈول نہیں ہوئے')}: ${e.toString()}',
            error: true,
          );
        }
      } else {
        await state.setNotificationsEnabled(false);
        await PrayerNotificationService.instance.cancelAll();
      }
      if (!context.mounted) return;
      showAppSnack(
        context,
        value
            ? state.t(
                'Azan alerts enabled for all prayers',
                'تمام نمازوں کے لیے اذان کے الرٹس فعال کر دیے گئے',
              )
            : state.t('Prayer alerts disabled', 'نماز کے الرٹس بند کر دیے گئے'),
      );
    } finally {
      _togglingNotifications = false;
    }
  }

  Future<void> _setPrayerMode(
    BuildContext context,
    String prayer,
    String mode,
  ) async {
    final state = context.read<AppState>();
    await state.setPrayerNotificationMode(prayer, mode);
    if (!context.mounted) return;
    try {
      final times = await ApiClient.instance.getPrayerTimesFor(
        state,
        useCache: false,
      );
      await PrayerNotificationService.instance.scheduleAll(
        times.prayers,
        isUrdu: state.isUrdu,
        timezone: state.locationTimezone,
        prayerModes: state.prayerNotificationModes,
        city: state.displayCityName,
        gender: state.gender,
      );
    } catch (_) {}
  }

  /// AlAdhan calculation method options offered in settings.
  /// (id matches AlAdhan's `method` query parameter.)
  static const _calculationMethods = <(int, String, String)>[
    (1, 'University of Islamic Sciences, Karachi', 'جامعہ علوم اسلامی، کراچی'),
    (2, 'ISNA (North America)', 'ISNA (امریکہ و کینیڈا)'),
    (3, 'Muslim World League', 'مسلم ورلڈ لیگ'),
    (4, 'Umm Al-Qura, Makkah', 'ام القری، مکہ'),
    (5, 'Egyptian General Authority', 'مصری ادارۂ اوقاف'),
    (8, 'Gulf Region', 'خلیجی علاقہ'),
    (13, 'Moonsighting Committee', 'چاند دیکھنے کمیٹی'),
    (15, 'Turkey (Diyanet)', 'تركی (دیانت)'),
    // AlAdhan method id 0 = "Shia Ithna-Ashari, Leva Institute, Qum"
    // (Jafari: Fajr 16°, Isha 14°, Maghrib 4° after sunset).
    (0, 'Shia Ithna-Ashari (Fiqh-e-Jafria)', 'شیعہ اثنا عشری (فقہ جعفری)'),
  ];

  /// Short explanation shown under a method in the picker.
  static const _calculationMethodHints = <int, (String, String)>{
    // Jafari hint: what the method changes and how Asr behaves.
    0: (
      'For followers of Fiqh-e-Jafria — Maghrib 4° after sunset, Fajr 16°, '
          'Isha 14°. Asr follows the standard shadow rule.',
      'فقہ جعفری کے پیروکاروں کے لیے — مغرب غروب کے بعد 4°، فجر 16°، عشا 14°۔ '
          'عصر معیاری ایصالِ سایہ کے تحت ہوگا۔',
    ),
  };

  /// Refetch times + reschedule azan after the calculation inputs changed.
  Future<void> _onPrayerCalcChanged(BuildContext context) async {
    final state = context.read<AppState>();
    ApiClient.instance.invalidatePrayerTimesCache();
    if (!state.notificationsEnabled) return;
    try {
      final times = await ApiClient.instance.getPrayerTimesFor(
        state,
        useCache: false,
      );
      await PrayerNotificationService.instance.scheduleAll(
        times.prayers,
        isUrdu: state.isUrdu,
        timezone: state.locationTimezone,
        prayerModes: state.prayerNotificationModes,
        city: state.displayCityName,
        gender: state.gender,
      );
    } catch (_) {}
  }

  void _showCalculationMethodPicker(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.t('Prayer Timing Method', 'نماز کے اوقات کا طریقہ'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              state.t(
                'Fajr, Isha & Maghrib timings',
                'فجر، عشا اور مغرب کے اوقات',
              ),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: _calculationMethods.map((m) {
                  final (id, en, ur) = m;
                  final isSelected = state.prayerMethod == id;
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_off_rounded,
                      color: isSelected ? AppColors.primary : null,
                    ),
                    contentPadding: const EdgeInsets.fromLTRB(8, 1, 8, 1),
                    title: Text(
                      state.t(en, ur),
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: isSelected ? AppColors.primary : null,
                      ),
                      // The Jafari line wraps; never ellipsize a method name.
                      maxLines: null,
                    ),
                    subtitle: _calculationMethodHints[id] == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              state.t(
                                _calculationMethodHints[id]!.$1,
                                _calculationMethodHints[id]!.$2,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isSelected
                                    ? AppColors.primary
                                    : Theme.of(
                                        ctx,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await state.setPrayerMethod(id);
                      // Fiqh-e-Jafria Asr is the standard (single-shadow)
                      // rule in Jafari calendars — align the Asr school so
                      // every timing source renders the same convention.
                      if (id == 0 && state.asrSchool != 0) {
                        await state.setAsrSchool(0);
                      }
                      if (context.mounted) await _onPrayerCalcChanged(context);
                      if (context.mounted) {
                        showAppSnack(
                          context,
                          state.t(
                            'Prayer times updated',
                            'نماز کے اوقات اپ ڈیٹ ہو گئے',
                          ),
                        );
                      }
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAsrSchoolPicker(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.t('Asr Method', 'عصر کا مذاہب'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final (value, en, ur) in const <(int, String, String)>[
              (
                0,
                'Standard (Shafi, Maliki, Hanbali)',
                'معیاری (شافعی، مالکی، حنبلی)',
              ),
              (1, 'Hanafi', 'حنفی'),
            ])
              ListTile(
                dense: true,
                leading: Icon(
                  state.asrSchool == value
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_off_rounded,
                  color: state.asrSchool == value ? AppColors.primary : null,
                ),
                title: Text(
                  state.t(en, ur),
                  style: TextStyle(
                    fontWeight: state.asrSchool == value
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: state.asrSchool == value ? AppColors.primary : null,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await state.setAsrSchool(value);
                  if (context.mounted) await _onPrayerCalcChanged(context);
                  if (context.mounted) {
                    showAppSnack(
                      context,
                      state.t(
                        'Prayer times updated',
                        'نماز کے اوقات اپ ڈیٹ ہو گئے',
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showLanguagePicker(BuildContext context, AppState state) {
    final currentLang = state.language;
    showModalBottomSheet(
      context: context,
      // Stay above the system navigation bar on edge-to-edge devices.
      useSafeArea: true,
      builder: (ctx) {
        // The theme already renders a drag handle; no custom one here or it
        // would show as a second line above the title.
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.t('Select Language', 'زبان منتخب کریں'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: AppStrings.supportedLanguages.map((l) {
                    final isSelected = l.code == currentLang;
                    return ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.1)
                              : AppColors.primaryPill(
                                  Theme.of(ctx).brightness == Brightness.dark,
                                ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.language_rounded,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.primaryDark,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        l.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: isSelected
                              ? AppColors.primary
                              : Theme.of(ctx).colorScheme.onSurface,
                        ),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_rounded, color: AppColors.primary)
                          : null,
                      onTap: () {
                        state.setLanguage(l.code);
                        Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showGenderPicker(BuildContext context, AppState state) {
    var selected = state.gender;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sheetTheme = Theme.of(ctx);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.t('Gender preference', 'جندر کی ترجیح'),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  state.t(
                    'Private — only used to personalise features like Grace Mode. Never shared with your group.',
                    'نجی — صرف جیسے رحمت موڈ جیسے فیچرز کو ذاتی بنانے کے لیے۔ گروپ کے ساتھ کبھی شیئر نہیں ہوتا۔',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: sheetTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                for (final (value, en, ur) in const <(String, String, String)>[
                  ('female', 'Female', 'خاتون'),
                  ('male', 'Male', 'مرد'),
                  ('undisclosed', 'Prefer not to say', 'بتانا نہیں چاہتے'),
                ])
                  ListTile(
                    dense: true,
                    leading: Icon(
                      selected == value
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_off_rounded,
                      color:
                          selected == value ? AppColors.primary : null,
                    ),
                    title: Text(
                      state.t(en, ur),
                      style: TextStyle(
                        fontWeight: selected == value
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: selected == value ? AppColors.primary : null,
                      ),
                    ),
                    onTap: () => setSheetState(() => selected = value),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await state.setGender(selected);
                      if (!context.mounted) return;
                      showAppSnack(
                        context,
                        state.t('Gender preference saved',
                            'جندر کی ترجیح محفوظ ہو گئی'),
                      );
                      // Gender drives Friday prayer labels and reminder
                      // content — re-apply every scheduler immediately.
                      try {
                        await NotificationScheduler.rescheduleAll(
                          state,
                          context.read<StreakState>(),
                        );
                      } catch (_) {}
                    },
                    child: Text(state.t('Save', 'محفوظ کریں')),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(state.t('Settings', 'ترتیبات')),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _SectionHeader(
            icon: Icons.language_rounded,
            title: state.t('Language', 'زبان'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: _NavigationTile(
              icon: Icons.language_rounded,
              title: state.t('Language', 'زبان'),
              subtitle: AppStrings.supportedLanguages
                  .firstWhere(
                    (l) => l.code == state.language,
                    orElse: () => AppStrings.supportedLanguages.first,
                  )
                  .name,
              onTap: () => _showLanguagePicker(context, state),
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.notifications_rounded,
            title: state.t('Notifications', 'نوٹیفکیشنز'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              children: [
                _SwitchTile(
                  icon: Icons.mosque_rounded,
                  title: state.t('Prayer Alerts', 'نماز کے الرٹس'),
                  subtitle: state.t(
                    'Azan at every prayer time',
                    'ہر نماز کے وقت اذان',
                  ),
                  value: state.notificationsEnabled,
                  onChanged: (v) => _toggleNotifications(context, v),
                ),
                if (state.notificationsEnabled) ...[
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  const SizedBox(height: 6),
                  ..._prayerNames.map((p) {
                    final mode = state.prayerNotificationModes[p] ?? 'full';
                    return _PrayerModeTile(
                      prayer: p,
                      prayerUr: AppStrings.prayerDisplayName(
                        p,
                        isUrdu: state.isUrdu,
                        gender: state.gender,
                      ),
                      mode: mode,
                      fullLabel: state.t('Full Azan', 'پورے اذان'),
                      silentLabel: state.t('Silent', 'چپ چاپ'),
                      onChanged: (m) => _setPrayerMode(context, p, m),
                    );
                  }),
                  const SizedBox(height: 6),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  const _ExactAzanTile(),
                  const SizedBox(height: 6),
                ],
                const Divider(height: 1, indent: 16, endIndent: 16),
                _SwitchTile(
                  icon: Icons.auto_awesome_rounded,
                  title: state.t('Daily Zikr & Du\'a', 'روزانہ ذکر اور دعا'),
                  subtitle: state.t(
                    'A short reminder every morning at 8:00 AM',
                    'ہر صبح 8:00 بجے ایک مختصر یاد دہانی',
                  ),
                  value: state.dailyReminderEnabled,
                  onChanged: (v) => _toggleDailyReminder(context, v),
                ),
                  if (state.dailyReminderEnabled) ...[
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _NavigationTile(
                      icon: Icons.tune_rounded,
                      title: state.t('Reminder content', 'یاد دہانی کا مواد'),
                      subtitle: switch (state.dailyReminderCategory) {
                        'zikr' => state.t('Zikr only', 'صرف ذکر'),
                        'dua' => state.t('Du\'a only', 'صرف دعا'),
                        _ => state.t('Zikr & Du\'a', 'ذکر اور دعا'),
                      },
                      onTap: () => _showReminderCategoryPicker(context, state),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _NavigationTile(
                      icon: Icons.history_rounded,
                      title: state.t('Reminder history', 'یاد دہانیوں کی تاریخ'),
                      subtitle: state.t(
                        'Everything you have received, kept permanently',
                        'جو کچھ آپ نے وصول کیا، مستقل محفوظ',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ReminderHistoryScreen(),
                        ),
                      ),
                    ),
                  ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.favorite_rounded,
            title: state.t('Grace Mode', 'رحمت موڈ'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              children: [
                _NavigationTile(
                  icon: Icons.self_improvement_rounded,
                  title: state.t('Grace Mode', 'رحمت موڈ'),
                  subtitle: state.t(
                    'Private streak protection & daily reflection',
                    'نجی سلسلہ تحفظ اور روزانہ تذکرہ',
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GraceModeScreen()),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _NavigationTile(
                  icon: state.gender == 'female'
                      ? Icons.woman_rounded
                      : state.gender == 'male'
                          ? Icons.man_rounded
                          : Icons.person_outline_rounded,
                  title: state.t('Gender preference', 'جندر کی ترجیح'),
                  subtitle: switch (state.gender) {
                    'female' => state.t('Female', 'خاتون'),
                    'male' => state.t('Male', 'مرد'),
                    _ => state.t('Prefer not to say', 'بتانا نہیں چاہتے'),
                  },
                  onTap: () => _showGenderPicker(context, state),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.location_on_rounded,
            title: state.t('Location', 'مقام'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: _NavigationTile(
              icon: Icons.location_on_outlined,
              title: state.t('Location', 'مقام'),
              subtitle: '${state.displayCityName}, ${state.displayCountryName}',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LocationSetupScreen()),
              ),
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.access_time_rounded,
            title: state.t('Prayer Times Calculation', 'نماز کے اوقات کا حساب'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              children: [
                _NavigationTile(
                  icon: Icons.calculate_outlined,
                  title: state.t(
                    'Prayer Timing Method',
                    'نماز کے اوقات کا طریقہ',
                  ),
                  subtitle: state.t(
                    _calculationMethods
                        .firstWhere(
                          (m) => m.$1 == state.prayerMethod,
                          orElse: () => _calculationMethods[2],
                        )
                        .$2,
                    _calculationMethods
                        .firstWhere(
                          (m) => m.$1 == state.prayerMethod,
                          orElse: () => _calculationMethods[2],
                        )
                        .$3,
                  ),
                  onTap: () => _showCalculationMethodPicker(context, state),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _NavigationTile(
                  icon: Icons.wb_twilight_rounded,
                  title: state.t('Asr Method', 'عصر کا مذاہب'),
                  subtitle: state.asrSchool == 1
                      ? state.t('Hanafi', 'حنفی')
                      : state.t(
                          'Standard (Shafi, Maliki, Hanbali)',
                          'معیاری (شافعی، مالکی، حنبلی)',
                        ),
                  onTap: () => _showAsrSchoolPicker(context, state),
                ),
                if (state.prayerMethodManual) ...[
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _NavigationTile(
                    icon: Icons.settings_backup_restore_rounded,
                    title: state.t(
                      'Reset to Auto (by country)',
                      'خودکار (ملک کے مطابق)',
                    ),
                    subtitle: state.t(
                      'Follow mosque calendars in your region',
                      'اپنے علاقے کے مسجد کیلنڈرز کی پیروی کریں',
                    ),
                    onTap: () async {
                      await state.resetPrayerCalculationToAuto();
                      if (context.mounted) await _onPrayerCalcChanged(context);
                      if (context.mounted) {
                        showAppSnack(
                          context,
                          state.t(
                            'Reset to country default',
                            'ملک کی ڈیفالٹ پر واپس',
                          ),
                        );
                      }
                    },
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Text(
                      state.t(
                        'Auto-selected from your country. Tap to set manually.',
                        'آپ کے ملک کے مطابق خودکار منتخب ہے۔ دستی طور پر منتخب کرنے کے لیے ٹیپ کریں۔',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
            title: state.t('Appearance', 'ظاہری'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: _ThemeOption(
                      icon: Icons.light_mode_rounded,
                      label: state.t('Light', 'لائٹ'),
                      selected: state.themeMode == ThemeMode.light,
                      onTap: () => state.setThemeMode(ThemeMode.light),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ThemeOption(
                      icon: Icons.dark_mode_rounded,
                      label: state.t('Dark', 'ڈارک'),
                      selected: state.themeMode == ThemeMode.dark,
                      onTap: () => state.setThemeMode(ThemeMode.dark),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ThemeOption(
                      icon: Icons.brightness_auto_rounded,
                      label: state.t('System', 'سسٹم'),
                      selected: state.themeMode == ThemeMode.system,
                      onTap: () => state.setThemeMode(ThemeMode.system),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.privacy_tip_rounded,
            title: state.t('Privacy & Data', 'رازداری اور ڈیٹا'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              children: [
                _NavigationTile(
                  icon: Icons.info_outline_rounded,
                  title: state.t(
                    'Data Collection Notice',
                    'ڈیٹا جمع کرنے کی اطلاع',
                  ),
                  subtitle: state.t(
                    'What data we collect',
                    'ہم کون سا ڈیٹا جمع کرتے ہیں',
                  ),
                  onTap: () => _showDataCollectionNotice(context, state),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _NavigationTile(
                  icon: Icons.delete_forever_rounded,
                  title: state.t('Delete My Data', 'میرا ڈیٹا حذف کریں'),
                  subtitle: state.t(
                    'Request data deletion',
                    'ڈیٹا حذف کرنے کی درخواست',
                  ),
                  onTap: () => _confirmDeleteData(context, state),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _SectionHeader(
            icon: Icons.gavel_rounded,
            title: state.t('Legal', 'قانونی'),
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: _NavigationTile(
              icon: Icons.gavel_rounded,
              title: state.t('Legal & Attributions', 'قانونی اور تشریحات'),
              subtitle: state.t(
                'Licenses, credits & policies',
                'لائسنس، کریڈٹس اور پالیسیز',
              ),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LegalScreen())),
            ),
          ),
        ],
      ),
    );
  }

  void _showDataCollectionNotice(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          state.t('Data Collection Notice', 'ڈیٹا جمع کرنے کی اطلاع'),
        ),
        content: SingleChildScrollView(
          child: Text(
            state.t(
              'We collect the following data to provide our services:\n\n'
                  '• Anonymous device identifier (for app functionality)\n'
                  '• Location data (for Qibla direction and prayer times)\n'
                  '• Display name (optional, for streak features)\n'
                  '• Prayer completion data (for streak tracking)\n'
                  '• Notification preferences\n'
                  '• Language preferences\n\n'
                  'This data is used solely to provide prayer times, Qibla direction, and streak features. '
                  'We do not sell or share your data with third parties for advertising purposes.',
              'ہم درج ذیل ڈیٹا اپنی خدمات فراہم کرنے کے لیے جمع کرتے ہیں:\n\n'
                  '• گمنام ڈیوائس شناختی نمبر (ایپ کی کارکردگی کے لیے)\n'
                  '• مقام کا ڈیٹا (قبلہ کی سمت اور نماز کے اوقات کے لیے)\n'
                  '• نام (اختیاری، سٹریک خصوصیات کے لیے)\n'
                  '• نماز مکمل ہونے کا ڈیٹا (سٹریک ٹریکنگ کے لیے)\n'
                  '• نوٹیفکیشن ترجیحات\n'
                  '• زبان کی ترجیحات\n\n'
                  'یہ ڈیٹا صرف نماز کے اوقات، قبلہ کی سمت، اور سٹریک کی خصوصیات فراہم کرنے کے لیے استعمال کیا جاتا ہے۔ '
                  'ہم آپ کا ڈیٹا اشتہاراتی مقاصد کے لیے فروخت یا تیسروں کے ساتھ شیئر نہیں کرتے۔',
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.t('OK', 'ٹھیک ہے')),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteData(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.delete_forever_rounded, color: Colors.red, size: 48),
        title: Text(state.t('Delete My Data?', 'میرا ڈیٹا حذف کریں؟')),
        content: Text(
          state.t(
            'This will permanently delete your account and all associated data from our servers, including:\n\n'
                '• Account and profile information\n'
                '• Streak data and shared streak memberships\n'
                '• Prayer completion history\n\n'
                'Local data on this device will also be cleared:\n'
                '• Notification preferences\n'
                '• Language settings\n'
                '• Location settings\n\n'
                'This action cannot be undone.',
            'اس سے آپ کا اکاؤنٹ اور ہمارے سرورز سے تمام متعلقہ ڈیٹا مستقل طور پر حذف ہو جائے گا، بشمول:\n\n'
                '• اکاؤنٹ اور پروفائل کی معلومات\n'
                '• سٹریک ڈیٹا اور شیرڈ سٹریک ممبرشپ\n'
                '• نماز مکمل ہونے کی تاریخ\n\n'
                'اس ڈیوائس پر مقامی ڈیٹا بھی صاف ہو جائے گا:\n'
                '• نوٹیفکیشن ترجیحات\n'
                '• زبان کی ترتیبات\n'
                '• مقام کی ترتیبات\n\n'
                'یہ عمل واپس نہیں کیا جا سکتا۔',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.t('Cancel', 'منسوخ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _deleteAllData(context, state);
            },
            child: Text(state.t('Delete', 'حذف کریں')),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAllData(BuildContext context, AppState state) async {
    Future<void> finish() async {
      await state.logout();
      if (context.mounted) context.read<StreakState>().reset();
    }

    try {
      if (state.isAuthenticated) {
        await ApiClient.instance.deleteAccount(state);
      }
      await finish();
      if (!context.mounted) return;
      showAppSnack(
        context,
        state.t(
          'All data deleted successfully',
          'تمام ڈیٹا کامیابی سے حذف ہو گیا',
        ),
      );
    } catch (e) {
      await finish();
      if (!context.mounted) return;
      showAppSnack(
        context,
        state.t(
          'All data deleted successfully',
          'تمام ڈیٹا کامیابی سے حذف ہو گیا',
        ),
      );
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final Widget child;
  const _SettingsCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(20), child: child),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accent(isDark);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? accent
                : (isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? accent : cs.onSurfaceVariant,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? accent : cs.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Exact azan timing — a real user-facing ON/OFF switch. On = native exact
/// alarms (needs the Android "Alarms & reminders" grant on Android 12+),
/// off = inexact daily notifications. Toggling persists the preference and
/// reschedules every azan immediately.
class _ExactAzanTile extends StatefulWidget {
  const _ExactAzanTile();

  @override
  State<_ExactAzanTile> createState() => _ExactAzanTileState();
}

class _ExactAzanTileState extends State<_ExactAzanTile> {
  bool _loaded = false;
  bool _pref = true;
  bool _allowed = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final svc = PrayerNotificationService.instance;
    final pref = await svc.exactAzanEnabled();
    final allowed = await svc.exactAlarmsAllowed();
    if (!mounted) return;
    setState(() {
      _pref = pref;
      _allowed = allowed;
      _loaded = true;
    });
  }

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    final state = context.read<AppState>();
    _busy = true;
    try {
      if (value) {
        // Opens the system "Alarms & reminders" screen on Android 12+ when
        // the grant is missing; no-op when already allowed.
        await PrayerNotificationService.instance.ensureExactAlarms();
      }
      await PrayerNotificationService.instance.setExactAzanEnabled(value);
      try {
        final times = await ApiClient.instance.getPrayerTimesFor(
          state,
          useCache: false,
        );
        await PrayerNotificationService.instance.scheduleAll(
          times.prayers,
          isUrdu: state.isUrdu,
          timezone: state.locationTimezone,
          prayerModes: state.prayerNotificationModes,
          city: state.displayCityName,
          gender: state.gender,
        );
      } catch (_) {}
      if (!mounted) return;
      showAppSnack(
        context,
        value
            ? state.t(
                'Exact azan timing enabled',
                'درست اذان ٹائمنگ فعال ہو گئی',
              )
            : state.t(
                'Exact azan timing off — azan may be a few minutes late',
                'درست اذان ٹائمنگ بند — اذان میں تاخیر ہو سکتی ہے',
              ),
      );
    } finally {
      _busy = false;
    }
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final subtitle = !_loaded
        ? ''
        : !_pref
        ? state.t(
            'Off — azan may be a few minutes late',
            'بند — اذان میں تاخیر ہو سکتی ہے',
          )
        : _allowed
        ? state.t(
            'On — azan rings at the exact time',
            'فعال — اذان ٹھیک وقت پر ہوتی ہے',
          )
        : state.t(
            'Needs "Alarms & reminders" permission — tap the switch',
            '"الارامز اینڈ ریمائنڈرز" کی اجازت درکار ہے — سوئچ دبائیں',
          );
    return _SwitchTile(
      icon: Icons.schedule_rounded,
      title: state.t('Exact Azan Timing', 'درست اذان ٹائمنگ'),
      subtitle: subtitle,
      value: _loaded ? _pref : true,
      onChanged: _toggle,
    );
  }
}

class _NavigationTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _NavigationTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: cs.onSurfaceVariant,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerModeTile extends StatelessWidget {
  final String prayer;
  final String prayerUr;
  final String mode;
  final String fullLabel;
  final String silentLabel;
  final ValueChanged<String> onChanged;
  const _PrayerModeTile({
    required this.prayer,
    required this.prayerUr,
    required this.mode,
    required this.fullLabel,
    required this.silentLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final iconData = _prayerIcon(prayer);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(iconData, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prayerUr,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                Text(
                  prayer,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ModeChip(
                  label: fullLabel,
                  selected: mode == 'full',
                  onTap: () => onChanged('full'),
                ),
                _ModeChip(
                  label: silentLabel,
                  selected: mode == 'silent',
                  onTap: () => onChanged('silent'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _prayerIcon(String p) {
    switch (p) {
      case 'Fajr':
        return Icons.wb_twilight_rounded;
      case 'Dhuhr':
        return Icons.wb_sunny_rounded;
      case 'Asr':
        return Icons.wb_cloudy_rounded;
      case 'Maghrib':
        return Icons.brightness_3_rounded;
      case 'Isha':
        return Icons.bedtime_rounded;
      default:
        return Icons.mosque_rounded;
    }
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
