import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:quran/quran.dart' as q;

import '../config.dart';
import '../data/static_data.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/date_service.dart';
import '../services/quran_service.dart';
import '../services/ramadan_service.dart';
import '../state/app_state.dart';
import '../state/streak_state.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';
import '../utils/prayer_window.dart';
import '../widgets/home/home_cards.dart';
import '../widgets/home/home_chrome.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/home_models.dart';
import '../widgets/home/prayer_hero_card.dart';
import 'adhkar_screen.dart';
import 'main_shell.dart';
import 'map_location_picker_screen.dart';
import 'prayer_screen.dart';
import 'qibla_screen.dart';
import 'quran_screen.dart';
import 'ramadan_screen.dart';
import 'streak_home_screen.dart';
import 'surah_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _PrayerClock? _clock;
  SearchResult? _ayah;
  Map<String, String>? _ayahTr;
  List<IslamicEvent> _events = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  int _nameIndex = -1;

  @override
  void initState() {
    super.initState();
    _load();
    unawaited(_pickName());
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _load(quiet: true),
    );
  }

  Future<void> _pickName() async {
    final idx = await AllahNames.pickFreshIndex();
    if (mounted) setState(() => _nameIndex = idx);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final state = context.read<AppState>();
    try {
      final times = await ApiClient.instance.getPrayerTimesFor(state);
      if (!mounted) return;
      if (quiet) {
        // Cheap tick: prayer times are served from the client cache, the
        // event/ayah fetches are skipped, and we only rebuild when the
        // countdown minute or the hero prayer actually changed.
        final next = _computeClock(times);
        if (next == null) return;
        final heroChanged =
            next.current?.name != _clock?.current?.name ||
            next.next.name != _clock?.next.name ||
            next.nextIsTomorrow != _clock?.nextIsTomorrow;
        final minuteChanged =
            next.endsInSec ~/ 60 != (_clock?.endsInSec ?? 0) ~/ 60;
        if (heroChanged || minuteChanged) {
          setState(() => _clock = next);
        }
        return;
      }
      List<IslamicEvent> events = const [];
      try {
        events = await ApiClient.instance.getTodayEvents();
      } catch (_) {}
      setState(() {
        _clock = _computeClock(times);
        _events = events;
        _loading = false;
        _error = null;
      });
      QuranService.instance.dailyAyah().then((ayah) {
        if (!mounted) return;
        setState(() => _ayah = ayah);
        if (ayah == null) return;
        // Translations load separately (backend + day cache) so the Arabic
        // text is never blocked by a network round-trip.
        QuranService.instance.dailyAyahTranslations(ayah.surah, ayah.ayah).then(
          (tr) {
            if (!mounted || tr == null) return;
            setState(() => _ayahTr = tr);
          },
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _gregorianDate(String lang) {
    final now = DateTime.now();
    try {
      return DateFormat('EEEE, d MMMM y', lang).format(now);
    } catch (_) {
      return DateFormat('EEEE, d MMMM y').format(now);
    }
  }

  String _fmtCountdown(AppState state, int seconds) {
    if (seconds <= 0) return '--';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return state.isUrdu ? '$h:$m' : '${h}h ${m}m';
  }

  /// Builds the hero card state from the shared per-prayer window rules:
  /// Fajr ends at SUNRISE, Zuhr at Asr, Asr at Maghrib, Maghrib at Isha,
  /// Isha at tomorrow's Fajr. While a window is open that prayer is the
  /// hero with "Ends in"; in the gaps (e.g. after sunrise) the hero flips
  /// to the NEXT prayer with a "Starts in" countdown.
  _PrayerClock? _computeClock(PrayerTimesResponse times) {
    // "now" must be the location's wall-clock, matching the prayer times —
    // DateTime.now() is the device clock and highlights the wrong prayer
    // whenever the device timezone differs from the selected location.
    final now = dateService.nowInTimezone(
      context.read<AppState>().locationTimezone,
    );
    final w = computePrayerWindow(times.prayers, now);
    if (w == null) return null;

    if (w.current != null && w.currentStart != null && w.currentEnd != null) {
      final total = w.currentEnd!.difference(w.currentStart!).inSeconds;
      final elapsed = now.difference(w.currentStart!).inSeconds;
      return _PrayerClock(
        current: w.current,
        next: w.next,
        nextIsTomorrow: w.nextIsTomorrow,
        endsInSec: w.currentEnd!.difference(now).inSeconds,
        progress: total > 0 ? (elapsed / total).clamp(0.0, 1.0) : 0.0,
      );
    }
    return _PrayerClock(
      current: null,
      next: w.next,
      nextIsTomorrow: w.nextIsTomorrow,
      endsInSec: w.nextStart.difference(now).inSeconds,
      progress: 0,
    );
  }

  HomePrayerViewData _heroData(AppState state) {
    final clock = _clock;
    if (clock == null) {
      return HomePrayerViewData(
        heroLabel: state.t('CURRENT PRAYER', 'موجودہ نماز'),
        prayerName: state.t('Loading...', 'لوڈ ہو رہا ہے...'),
        prayerTime: '--:--',
        waiting: true,
        progress: 0,
        countdown: state.t(
          'Preparing prayer times...',
          'نماز کے اوقات تیار ہو رہے ہیں...',
        ),
        loading: true,
      );
    }
    final hero = clock.current ?? clock.next;
    final waiting = clock.current == null;
    final tomorrow = state.t('Tomorrow', 'کل');
    final nextName = AppStrings.prayerDisplayName(
      clock.next.name,
      isUrdu: state.isUrdu,
    );
    final countdown = waiting
        ? '${state.t('Starts in', 'شروع ہونے میں')} ${_fmtCountdown(state, clock.endsInSec)}'
              '${clock.nextIsTomorrow ? ' \u2022 $tomorrow' : ''}'
        : '${state.t('Ends in', 'باقی')} ${_fmtCountdown(state, clock.endsInSec)}';
    final nextLine = waiting
        ? null
        : '${state.t('Next', 'اگلی')}: $nextName \u2022 ${formatTime12(clock.next.time)}'
              '${clock.nextIsTomorrow ? ' \u2022 $tomorrow' : ''}';
    return HomePrayerViewData(
      heroLabel: waiting
          ? state.t('NEXT PRAYER', 'اگلی نماز')
          : state.t('CURRENT PRAYER', 'موجودہ نماز'),
      prayerName: AppStrings.prayerDisplayName(hero.name, isUrdu: state.isUrdu),
      prayerTime: formatTime12(hero.time),
      waiting: waiting,
      progress: clock.progress,
      countdown: countdown,
      nextLine: nextLine,
    );
  }

  void _openPrayerTimes() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PrayerScreen()));
  }

  void _openLocationPicker() {
    final state = context.read<AppState>();
    final loc = state.location;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MapLocationPickerScreen(
          initialPosition:
              (loc != null && (loc.latitude != 0 || loc.longitude != 0))
              ? LatLng(loc.latitude, loc.longitude)
              : null,
        ),
      ),
    );
  }

  void _openAyah() {
    final ayah = _ayah;
    if (ayah == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurahScreen(
          surah: QuranService.instance.surah(ayah.surah),
          initialVerse: ayah.ayah,
        ),
      ),
    );
  }

  Future<void> _showQibla() async {
    final state = context.read<AppState>();
    final city = state.city;
    if (city == null) {
      showAppSnack(
        context,
        state.t('Select a city first', 'پہلے شہر منتخب کریں'),
        error: true,
      );
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const QiblaScreen()));
  }

  Future<void> _showAllFeatures() async {
    final state = context.read<AppState>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = moreItems(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.4,
        maxChildSize: 0.96,
        expand: false,
        builder: (sheetCtx, scrollController) => Container(
          decoration: BoxDecoration(
            color: dark ? AppColors.darkSurface : AppColors.lightCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: AppColors.gradientTeal,
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.grid_view_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.t('All Features', 'تمام خصوصیات'),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.titleLarge?.color,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        state.t(
                          'Explore everything in one place',
                          'ایک جگہ سب کچھ دریافت کریں',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodySmall?.color,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: GridView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 144,
                  ),
                  itemCount: items.length,
                  itemBuilder: (ctx, i) {
                    final item = items[i];
                    return PastelCard(
                      title: state.isUrdu ? item.titleUr : item.title,
                      subtitle: '',
                      icon: item.icon,
                      color: item.color,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (_) => item.screen));
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lang = state.language;
    final contentLang = state.contentLang;
    final unread = context.select<StreakState, int>((s) => s.unreadCount);
    final name = _nameIndex >= 0 ? allahNames[_nameIndex] : null;
    final headerTitle = name?.arabic ?? state.t('Good Morning', 'صبح بخیر');
    final headerSubtitle = name == null
        ? '${state.displayCityName}, ${state.displayCountryName}'
        : '${state.isUrdu ? name.meaningUr : name.meaning} \u2022 '
              '${state.isUrdu ? name.ur : name.en}';
    final cityLabel = '${state.displayCityName}, ${state.displayCountryName}';
    final heroData = _heroData(state);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final ayah = _ayah;
    final translation = ayah == null || contentLang == 'ar'
        ? null
        : _ayahTr?[contentLang];
    final surahLabel = ayah == null
        ? ''
        : (state.isUrdu
              ? q.getSurahNameArabic(ayah.surah)
              : q.getSurahNameEnglish(ayah.surah));

    return Scaffold(
      backgroundColor: AppColors.homePage(dark),
      body: Stack(
        children: [
          Positioned.fill(child: HomeBackdrop(isDark: dark)),
          RefreshIndicator(
            onRefresh: _load,
            color: AppColors.homeGreen,
            backgroundColor: AppColors.homeCard(dark),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: PremiumHomeHeader(
                    arabicName: headerTitle,
                    subtitle: headerSubtitle,
                    cityLabel: cityLabel,
                    unread: unread,
                    onNotifications: () => showNotificationsSheet(context),
                    onPrayerTimes: _openPrayerTimes,
                    onLocationTap: _openLocationPicker,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: PrayerHeroCard(
                      data: heroData,
                      hijriDate: state.isUrdu
                          ? state.todayHijriDate.fullAr
                          : state.todayHijriDate.full,
                      gregorianDate: _gregorianDate(lang),
                      cityLabel: state.displayCityName,
                      onLocationTap: _openLocationPicker,
                      onPrayerTimes: _openPrayerTimes,
                    ),
                  ),
                ),
                if (RamadanService.isRamadan())
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: _HomeRamadanBanner(
                        app: state,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RamadanScreen(),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: StreakSummaryCard(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: HomeSectionHeader(
                      title: state.t('Quick Access', 'فوری رسائی'),
                      trailing: HomeTextLink(
                        label: state.t(
                          'View All Features',
                          'تمام خصوصیات دیکھیں',
                        ),
                        onTap: _showAllFeatures,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: wide ? 4 : 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 178,
                    ),
                    delegate: SliverChildListDelegate([
                      QuickAccessCard(
                        title: state.t('Al-Quran', 'قرآن مجید'),
                        subtitle: state.t(
                          'Read the Holy Quran',
                          'قرآن پاک پڑھیں',
                        ),
                        icon: Icons.menu_book_rounded,
                        accent: AppColors.homeQuranInk,
                        background: AppColors.homeMint,
                        backgroundStrong: AppColors.homeMintStrong,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const QuranScreen(),
                          ),
                        ),
                      ),
                      QuickAccessCard(
                        title: state.t('Prayer Times', 'نماز کے اوقات'),
                        subtitle: state.t('Timings & Qibla', 'اوقات اور قبلہ'),
                        icon: Icons.schedule_rounded,
                        accent: AppColors.homePrayerInk,
                        background: AppColors.homeBlue,
                        backgroundStrong: AppColors.homeBlueStrong,
                        onTap: _openPrayerTimes,
                      ),
                      QuickAccessCard(
                        title: state.t('Azkar', 'اذکار'),
                        subtitle: state.t(
                          'Morning & Evening Azkar',
                          'صبح و شام کے اذکار',
                        ),
                        icon: Icons.volunteer_activism_rounded,
                        accent: AppColors.homeAzkarInk,
                        background: AppColors.homeLavender,
                        backgroundStrong: AppColors.homeLavenderStrong,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AdhkarScreen(),
                          ),
                        ),
                      ),
                      QuickAccessCard(
                        title: state.t('Qibla', 'قبلہ'),
                        subtitle: state.t('Direction of Kaaba', 'کعبہ کی سمت'),
                        icon: Icons.explore_rounded,
                        accent: AppColors.homeQiblaInk,
                        background: AppColors.homePeach,
                        backgroundStrong: AppColors.homePeachStrong,
                        onTap: _showQibla,
                      ),
                    ]),
                  ),
                ),
                if (ayah != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                      child: PremiumAyahCard(
                        title: state.t('Ayah of the Day', 'آج کی آیت'),
                        arabic: ayah.arabic,
                        translation: translation,
                        contentLang: contentLang,
                        onLanguageChanged: (code) =>
                            context.read<AppState>().setContentLanguage(code),
                        reference:
                            '$surahLabel \u2022 ${ayah.surah}:${ayah.ayah}',
                        readMoreLabel: state.t('Read More', 'مزید پڑھیں'),
                        onReadMore: _openAyah,
                      ),
                    ),
                  ),
                if (_events.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: HomeSectionHeader(
                        title: state.t(
                          "Today's Islamic Events",
                          'آج کے اسلامی واقعات',
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    sliver: SliverList.separated(
                      itemCount: _events.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, i) {
                        final event = _events[i];
                        return GlassCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryPill(dark),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.event_available_rounded,
                                  color: AppColors.primary,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      event.title(lang),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).textTheme.titleMedium?.color,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (event.description(lang).isNotEmpty)
                                      Text(
                                        event.description(lang),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).textTheme.bodySmall?.color,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (_loading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.homeGreen,
                          strokeWidth: 2.5,
                        ),
                      ),
                    ),
                  )
                else if (_error != null && _events.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: ErrorView(message: _error!, onRetry: _load),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeRamadanBanner extends StatelessWidget {
  final AppState app;
  final VoidCallback onTap;

  const _HomeRamadanBanner({required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final day = RamadanService.ramadanDay();
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFF1A1A3E), Color(0xFF5B2C6F)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5B2C6F).withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.nightlight_round,
                color: Color(0xFFFFE082),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.t(
                      'Ramadan Mubarak • Day $day',
                      'رمضان مبارک • دن $day',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    app.t(
                      'Suhoor & Iftar countdown, 30-day calendar',
                      'سحری و افطار کا وقت، 30 دن کا کیلنڈر',
                    ),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white70),
          ],
        ),
      ),
    );
  }
}

/// Hero-card state: [current] is the prayer whose own window is still open
/// (Fajr → sunrise, Zuhr → Asr, …) — null in the gaps, when [next] becomes
/// the hero with a starts-in countdown. [endsInSec] is the time to the
/// current window's end (or to the next prayer's start) and [progress] the
/// elapsed fraction of the open window.
class _PrayerClock {
  final PrayerTime? current;
  final PrayerTime next;
  final bool nextIsTomorrow;
  final int endsInSec;
  final double progress;

  const _PrayerClock({
    required this.current,
    required this.next,
    required this.nextIsTomorrow,
    required this.endsInSec,
    required this.progress,
  });
}
