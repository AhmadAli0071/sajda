import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/garden_worlds.dart';
import '../models/garden.dart';
import '../services/auth_service.dart';
import '../services/garden_progression_service.dart';
import '../services/sajda_stats_service.dart';
import '../services/streak_v2_api.dart';
import '../state/app_state.dart';
import '../state/streak_state.dart';
import '../theme/app_theme.dart';
import '../widgets/garden/garden_completion_dialog.dart';
import '../widgets/garden/garden_scene.dart';
import '../widgets/garden/garden_share.dart';
import 'garden_collection_screen.dart';

class PrayerGardenScreen extends StatefulWidget {
  const PrayerGardenScreen({super.key});

  @override
  State<PrayerGardenScreen> createState() => _PrayerGardenScreenState();
}

class _PrayerGardenScreenState extends State<PrayerGardenScreen>
    with WidgetsBindingObserver {
  final GardenProgressionService _garden = GardenProgressionService.instance;

  SajdaStatsService? _stats;
  StreakState? _streak;
  bool _listenersAttached = false;
  bool _initializing = true;
  bool _syncing = false;
  bool _syncAgain = false;
  bool _syncScheduled = false;
  bool _celebrationOpen = false;
  String? _error;
  String? _viewWorldId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listenersAttached) return;
    _listenersAttached = true;
    _stats = context.read<SajdaStatsService>()..addListener(_onStatsChanged);
    _streak = context.read<StreakState>()..addListener(_onStatsChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stats?.removeListener(_onStatsChanged);
    _streak?.removeListener(_onStatsChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncGarden());
    }
  }

  Future<void> _initialize() async {
    try {
      final stats = context.read<SajdaStatsService>();
      final streak = context.read<StreakState>();
      await stats.load();
      await _garden.load();
      if (!mounted) return;
      setState(() => _initializing = false);
      unawaited(_refreshRemoteStats(stats, streak));
      await _syncGarden();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'error';
      });
    }
  }

  Future<void> _refreshRemoteStats(
    SajdaStatsService stats,
    StreakState streak,
  ) async {
    if (!AuthService.instance.isAuthenticated) return;
    try {
      if (streak.soloPhase == StreakLoadPhase.idle) {
        await streak.refreshSolo(silent: true);
      }
      final now = DateTime.now();
      for (var i = 0; i < 3; i++) {
        final month = DateTime(now.year, now.month - i);
        final history = await StreakV2Api.instance.getSoloHistory(
          year: month.year,
          month: month.month,
        );
        await stats.mergeHistory(history);
      }
      await _syncGarden();
    } catch (_) {}
  }

  void _onStatsChanged() {
    if (!mounted || _syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      unawaited(_syncGarden());
    });
  }

  Future<void> _startGarden() async {
    final stats = context.read<SajdaStatsService>();
    final streak = context.read<StreakState>();
    await _garden.startGarden(
      activeDays: stats.completeDays,
      tasbeehSets: stats.tasbeehSets,
      bestStreak: streak.solo?.bestStreak ?? 0,
    );
    if (!mounted) return;
    await _syncGarden();
  }

  Future<void> _syncGarden() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      final stats = context.read<SajdaStatsService>();
      final streak = context.read<StreakState>();
      // The stored streak drives the firefly count — never sync the stale
      // fallback while the solo streak is still unloaded: fetch it first.
      // (A null solo used to silently persist the OLD streak forever.)
      if (streak.solo == null && AuthService.instance.isAuthenticated) {
        await streak.refreshSolo(silent: true);
      }
      final result = await _garden.sync(
        activeDays: stats.completeDays,
        tasbeehSets: stats.tasbeehSets,
        bestStreak: streak.solo?.bestStreak ?? 0,
        currentStreak:
            streak.solo?.currentStreak ?? _garden.save.currentStreak,
      );
      if (!mounted) return;
      if (result.save.pendingCelebrations.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_maybeShowCelebration());
        });
      }
    } catch (_) {
    } finally {
      _syncing = false;
      if (_syncAgain) {
        _syncAgain = false;
        unawaited(_syncGarden());
      }
    }
  }

  Future<void> _maybeShowCelebration() async {
    if (!mounted || _celebrationOpen) return;
    final pending = _garden.save.pendingCelebrations;
    if (pending.isEmpty) return;
    final world = gardenWorldFor(pending.first);
    if (world == null) {
      await _garden.acknowledgeCelebration(pending.first);
      return;
    }
    final app = context.read<AppState>();
    final save = _garden.save;
    final scene = GardenSceneData.fromSave(save, world);
    final worldIndex = gardenWorlds.indexWhere((w) => w.id == world.id);
    final hasNextWorld =
        worldIndex >= 0 && worldIndex < gardenWorlds.length - 1;
    _celebrationOpen = true;
    try {
      await showGardenCompletionDialog(
        context: context,
        app: app,
        world: world,
        scene: scene,
        completion: save.completions[world.id],
        activeDays: save.activeDaysHighWater,
        tasbeehSets: save.tasbeehSetsHighWater,
        bestStreak: save.bestStreakHighWater,
        hasNextWorld: hasNextWorld,
      );
    } finally {
      await _garden.acknowledgeCelebration(world.id);
      _celebrationOpen = false;
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_maybeShowCelebration());
    });
  }

  void _openWorld(GardenWorld world, GardenSave save) {
    final app = context.read<AppState>();
    if (!save.isUnlocked(world.id)) {
      final index = gardenWorlds.indexWhere((w) => w.id == world.id);
      final previous = index > 0 ? gardenWorlds[index - 1] : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            previous == null
                ? app.t('This garden is locked.', 'یہ باغ بند ہے۔')
                : app.t(
                    'Complete ${previous.nameEn} to unlock ${world.nameEn}.',
                    '${world.nameUr} کھولنے کے لیے ${previous.nameUr} مکمل کریں۔',
                  ),
          ),
        ),
      );
      return;
    }
    setState(() {
      _viewWorldId = world.id == save.activeWorldId ? null : world.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final garden = context.watch<GardenProgressionService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_initializing) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        appBar: AppBar(title: Text(app.t('Prayer Garden', 'نماز کا باغ'))),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text(
                app.t('Growing your garden…', 'آپ کا باغ اگ رہا ہے…'),
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null && !garden.loaded) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        appBar: AppBar(title: Text(app.t('Prayer Garden', 'نماز کا باغ'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 40),
                const SizedBox(height: 12),
                Text(
                  app.t(
                    'Your garden could not be loaded. Your saved progress is safe.',
                    'آپ کا باغ لوڈ نہیں ہو سکا۔ آپ کی محفوظ پیش رفت محفوظ ہے۔',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _initializing = true;
                      _error = null;
                    });
                    unawaited(_initialize());
                  },
                  child: Text(app.t('Try again', 'دوبارہ کوشش کریں')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final save = garden.save;
    final stats = context.watch<SajdaStatsService>();

    if (!save.started) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        appBar: AppBar(title: Text(app.t('Prayer Garden', 'نماز کا باغ'))),
        body: _StartGardenGate(
          app: app,
          isDark: isDark,
          onStart: _startGarden,
        ),
      );
    }

    final activeWorld = gardenWorldFor(save.activeWorldId) ?? firstGardenWorld;
    final viewedWorld = gardenWorldFor(_viewWorldId) ?? activeWorld;
    final viewingOther = viewedWorld.id != activeWorld.id;
    // Live solo streak wins over the stored copy: even if a sync was missed
    // the scene/card must show the CURRENT streak (fireflies read this).
    final liveStreak =
        context.watch<StreakState>().solo?.currentStreak ?? save.currentStreak;
    final scene = GardenSceneData.fromSave(
      save,
      viewedWorld,
      streakOverride: liveStreak,
    );
    final progress = scene.progress;
    final todayPrayers = stats.countOn(DateTime.now()).clamp(0, 5);
    final completion = save.completions[viewedWorld.id];
    final completedCount = save.completions.length;
    final fireflies = gardenFireflies(liveStreak);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        title: Text(app.t('Prayer Garden', 'نماز کا باغ')),
        actions: [
          IconButton(
            tooltip: app.t('Garden collection', 'باغ کا مجموعہ'),
            icon: const Icon(Icons.auto_stories_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const GardenCollectionScreen()),
            ),
          ),
          IconButton(
            tooltip: app.t('Share', 'شیئر کریں'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => showGardenShareSheet(
              context: context,
              app: app,
              world: viewedWorld,
              scene: scene,
              completion: completion,
              activeDays: save.activeDaysHighWater,
              tasbeehSets: save.tasbeehSetsHighWater,
              bestStreak: save.bestStreakHighWater,
              initialKind: scene.complete
                  ? GardenShareKind.achievementCard
                  : GardenShareKind.gardenImage,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _syncGarden,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _GardenHero(
              app: app,
              world: viewedWorld,
              scene: scene,
              viewingOther: viewingOther,
            ),
            const SizedBox(height: 10),
            _GardenProgressCard(
              app: app,
              world: viewedWorld,
              scene: scene,
              viewingOther: viewingOther,
              isDark: isDark,
              onBackToCurrent: () => setState(() => _viewWorldId = null),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.today_rounded,
                    value: '$todayPrayers/5',
                    label: app.t("Today's prayers", 'آج کی نمازیں'),
                    color: const Color(0xFF1B7F5C),
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    icon: Icons.mosque_rounded,
                    value: '${save.activeDaysHighWater}',
                    label: app.t('Garden days', 'باغ کے دن'),
                    color: const Color(0xFF1B7F5C),
                    isDark: isDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ElementStatsRow(
              app: app,
              world: viewedWorld,
              progress: progress,
              isDark: isDark,
            ),
            const SizedBox(height: 16),
            _WorldJourney(
              app: app,
              save: save,
              activeWorld: activeWorld,
              viewedWorld: viewedWorld,
              onWorldTap: (world) => _openWorld(world, save),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _RequirementsCard(
              app: app,
              world: viewedWorld,
              progress: progress,
              isComplete: scene.complete,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            _FirefliesCard(
              app: app,
              currentStreak: liveStreak,
              bestStreak: save.bestStreakHighWater,
              fireflies: fireflies,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            Material(
              color: isDark ? AppColors.darkSurface : AppColors.lightCard,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const GardenCollectionScreen(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B7F5C).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          color: Color(0xFF1B7F5C),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              app.t('Garden Collection', 'باغ کا مجموعہ'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              app.t(
                                '$completedCount of ${gardenWorlds.length} gardens preserved',
                                '${gardenWorlds.length} میں سے $completedCount باغات محفوظ',
                              ),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartGardenGate extends StatelessWidget {
  final AppState app;
  final bool isDark;
  final Future<void> Function() onStart;

  const _StartGardenGate({
    required this.app,
    required this.isDark,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final green = const Color(0xFF1B7F5C);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Container(
          width: double.maxFinite,
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 26),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : green.withValues(alpha: 0.22),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_florist_rounded,
                  color: green,
                  size: 38,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                app.t('Your garden is waiting', 'آپ کا باغ انتظار کر رہا ہے'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                app.t(
                  'Trees, flowers and birds grow only from the days you complete after starting. '
                  'Nothing from before today is counted.',
                  'درخت، پھول اور پرچھی صرف اس دن سے بڑھتے ہیں جو آپ آج سے پہلے مکمل کریں گے۔ '
                  'آج سے پہلے کا کوئی حصہ شمار نہیں ہوگا۔',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.6,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => onStart(),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(app.t('Start My Garden', 'میرا باغ شروع کریں')),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                app.t(
                  'Finish all 5 prayers in a day = 1 tree · 10 tasbeeh sets = 1 flower',
                  'دن میں 5 نمازیں مکمل = 1 درخت · 10 تسبیح = 1 پھول',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GardenHero extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final bool viewingOther;

  const _GardenHero({
    required this.app,
    required this.world,
    required this.scene,
    required this.viewingOther,
  });

  @override
  Widget build(BuildContext context) {
    final isUrdu = app.language == 'ur';
    final complete = scene.complete;
    return Container(
      height: 420,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: const Color(0xFF071E2B),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GardenScene(world: world, data: scene, animate: true),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.28),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.12),
                ],
                stops: const [0, 0.24, 0.6, 1],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            top: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (viewingOther)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                app.t('VIEWING', 'دیکھ رہے ہیں'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 6.5,
                                  letterSpacing: 0.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          Flexible(
                            child: Text(
                              app.t(world.nameEn, world.nameUr),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                shadows: [
                                  Shadow(color: Colors.black38, blurRadius: 8),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        app.t(world.descriptionEn, world.descriptionUr),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 10,
                          height: 1.35,
                          shadows: const [
                            Shadow(color: Colors.black38, blurRadius: 6),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: complete
                        ? const Color(0xFFE9C46A)
                        : Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        complete
                            ? Icons.emoji_events_rounded
                            : Icons.spa_rounded,
                        size: 11,
                        color: complete
                            ? const Color(0xFF3D2E00)
                            : Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        gardenPhaseName(world.phase, isUrdu),
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          color: complete
                              ? const Color(0xFF3D2E00)
                              : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GardenProgressCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final bool viewingOther;
  final bool isDark;
  final VoidCallback onBackToCurrent;

  const _GardenProgressCard({
    required this.app,
    required this.world,
    required this.scene,
    required this.viewingOther,
    required this.isDark,
    required this.onBackToCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final complete = scene.complete;
    final progress = complete ? 1.0 : world.progressOf(scene.progress);
    final earned = scene.trees + scene.flowers + scene.birds + scene.animals;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                complete ? Icons.check_circle_rounded : Icons.park_rounded,
                color: complete
                    ? const Color(0xFFB9770E)
                    : const Color(0xFF1B7F5C),
                size: 17,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  complete
                      ? app.t('Garden complete', 'باغ مکمل')
                      : app.t(
                          '$earned of ${world.totalRequiredElements} elements grown',
                          '${world.totalRequiredElements} میں سے $earned عناصر اُگے',
                        ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (viewingOther)
                TextButton(
                  onPressed: onBackToCurrent,
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    app.t('Back to current', 'موجودہ پر واپس'),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: const Color(0xFF1B7F5C).withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(
                complete ? const Color(0xFFB9770E) : const Color(0xFF1B7F5C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final bool isDark;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ElementStatsRow extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenProgress progress;
  final bool isDark;

  const _ElementStatsRow({
    required this.app,
    required this.world,
    required this.progress,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      _ElementStat(
        icon: Icons.park_rounded,
        value: '${progress.trees.clamp(0, world.requiredTrees)}/${world.requiredTrees}',
        label: app.t('Trees', 'درخت'),
        color: const Color(0xFF2E7D32),
        isDark: isDark,
      ),
      _ElementStat(
        icon: Icons.local_florist_rounded,
        value:
            '${progress.flowers.clamp(0, world.requiredFlowers)}/${world.requiredFlowers}',
        label: app.t('Flowers', 'پھول'),
        color: const Color(0xFFC0392B),
        isDark: isDark,
      ),
      if (world.requiresBirds)
        _ElementStat(
          icon: Icons.flutter_dash_rounded,
          value:
              '${progress.birds.clamp(0, world.requiredBirds)}/${world.requiredBirds}',
          label: app.t('Birds', 'پرندے'),
          color: const Color(0xFF1F6FB2),
          isDark: isDark,
        ),
      if (world.requiresAnimals)
        _ElementStat(
          icon: Icons.pets_rounded,
          value:
              '${progress.animals.clamp(0, world.requiredAnimals)}/${world.requiredAnimals}',
          label: app.t('Animals', 'جانور'),
          color: const Color(0xFF8E5A2B),
          isDark: isDark,
        ),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: items[i]),
        ],
      ],
    );
  }
}

class _ElementStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final bool isDark;

  const _ElementStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 8,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorldJourney extends StatelessWidget {
  final AppState app;
  final GardenSave save;
  final GardenWorld activeWorld;
  final GardenWorld viewedWorld;
  final ValueChanged<GardenWorld> onWorldTap;
  final bool isDark;

  const _WorldJourney({
    required this.app,
    required this.save,
    required this.activeWorld,
    required this.viewedWorld,
    required this.onWorldTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                app.t('Your journey', 'آپ کا سفر'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                app.t(
                  '${gardenWorlds.where((w) => save.isUnlocked(w.id)).length} of ${gardenWorlds.length} unlocked',
                  '${gardenWorlds.length} میں سے ${gardenWorlds.where((w) => save.isUnlocked(w.id)).length} کھلے',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 9.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 126,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: gardenWorlds.length,
            separatorBuilder: (_, _) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final world = gardenWorlds[index];
              final unlocked = save.isUnlocked(world.id);
              final completed = save.isCompleted(world.id);
              final selected = world.id == viewedWorld.id;
              final scene = GardenSceneData.fromSave(save, world);
              final progress = world.progressOf(scene.progress);
              return SizedBox(
                width: 128,
                child: Material(
                  color: isDark ? AppColors.darkSurface : AppColors.lightCard,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onWorldTap(world),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF1B7F5C)
                              : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : AppColors.lightBorder),
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                GardenScene(
                                  world: world,
                                  data: scene,
                                  animate: false,
                                ),
                                if (!unlocked)
                                  Container(
                                    color: Colors.black.withValues(alpha: 0.58),
                                    child: Center(
                                      child: Icon(
                                        Icons.lock_outline_rounded,
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                if (completed)
                                  const Positioned(
                                    right: 5,
                                    top: 5,
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 15,
                                      color: Color(0xFFE9C46A),
                                    ),
                                  ),
                                if (world.id == activeWorld.id)
                                  Positioned(
                                    left: 5,
                                    top: 5,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.45,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        app.t('NOW', 'اب'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 6.5,
                                          letterSpacing: 0.8,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.t(world.nameEn, world.nameUr),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  !unlocked
                                      ? app.t('Locked', 'بند')
                                      : completed
                                      ? app.t('Complete', 'مکمل')
                                      : '${(progress * 100).round()}%',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 8,
                                    color: completed
                                        ? const Color(0xFFB9770E)
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RequirementsCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenProgress progress;
  final bool isComplete;
  final bool isDark;

  const _RequirementsCard({
    required this.app,
    required this.world,
    required this.progress,
    required this.isComplete,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final index = gardenWorlds.indexWhere((w) => w.id == world.id);
    final next = index >= 0 && index + 1 < gardenWorlds.length
        ? gardenWorlds[index + 1]
        : null;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.spa_rounded, size: 17, color: Color(0xFF1B7F5C)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  app.t('Garden growth', 'باغ کی نشوونما'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                gardenPhaseName(world.phase, app.language == 'ur'),
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _RequirementRow(
            icon: Icons.park_rounded,
            color: const Color(0xFF2E7D32),
            label: app.t('Trees', 'درخت'),
            value: progress.trees.clamp(0, world.requiredTrees),
            target: world.requiredTrees,
            hint: app.t('1 tree per 5/5 prayer day', 'ہر 5/5 نماز دن پر 1 درخت'),
          ),
          _RequirementRow(
            icon: Icons.local_florist_rounded,
            color: const Color(0xFFC0392B),
            label: app.t('Flowers', 'پھول'),
            value: progress.flowers.clamp(0, world.requiredFlowers),
            target: world.requiredFlowers,
            hint: app.t('1 flower per 10 tasbeeh sets', 'ہر 10 تسبیح دور پر 1 پھول'),
          ),
          if (world.requiresBirds)
            _RequirementRow(
              icon: Icons.flutter_dash_rounded,
              color: const Color(0xFF1F6FB2),
              label: app.t('Birds', 'پرندے'),
              value: progress.birds.clamp(0, world.requiredBirds),
              target: world.requiredBirds,
              hint: app.t('1 bird per 12 tasbeeh sets', 'ہر 12 تسبیح دور پر 1 پرندہ'),
            ),
          if (world.requiresAnimals)
            _RequirementRow(
              icon: Icons.pets_rounded,
              color: const Color(0xFF8E5A2B),
              label: app.t('Animals', 'جانور'),
              value: progress.animals.clamp(0, world.requiredAnimals),
              target: world.requiredAnimals,
              hint: app.t(
                '1 animal per 15 tasbeeh sets',
                'ہر 15 تسبیح دور پر 1 جانور',
              ),
            ),
          const SizedBox(height: 3),
          Text(
            isComplete
                ? app.t(
                    'MashaAllah — this garden is complete.',
                    'ماشاء اللہ — یہ باغ مکمل ہے۔',
                  )
                : next == null
                ? app.t(
                    'Complete every target to finish the journey.',
                    'سفر مکمل کرنے کے لیے تمام اہداف پورے کریں۔',
                  )
                : app.t(
                    '${next.nameEn} unlocks when this garden is complete.',
                    'یہ باغ مکمل ہونے پر ${next.nameUr} کھل جائے گا۔',
                  ),
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final int value;
  final int target;
  final String hint;

  const _RequirementRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.target,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = target <= 0 ? 1.0 : (value / target).clamp(0.0, 1.0);
    final complete = value >= target;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '$value / $target',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: complete
                            ? const Color(0xFF1B7F5C)
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 4,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 8,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FirefliesCard extends StatelessWidget {
  final AppState app;
  final int currentStreak;
  final int bestStreak;
  final int fireflies;
  final bool isDark;

  const _FirefliesCard({
    required this.app,
    required this.currentStreak,
    required this.bestStreak,
    required this.fireflies,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final active = currentStreak >= gardenFireflyStreak;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 17,
                color: Color(0xFF7D3C98),
              ),
              const SizedBox(width: 7),
              Text(
                app.t('Fireflies bonus', 'جگنو انعام'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: active
                    ? const Color(0xFFB9770E)
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active
                          ? app.t(
                              '$fireflies fireflies glowing',
                              '$fireflies جگنو چمک رہے ہیں',
                            )
                          : app.t('No fireflies yet', 'ابھی کوئی جگنو نہیں'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active
                          ? app.t(
                              'Your $currentStreak-day continuous streak keeps them glowing.',
                              'آپ کا $currentStreak دن کا مسلسل سلسلہ انہیں چمکا رہا ہے۔',
                            )
                          : app.t(
                              '$currentStreak of $gardenFireflyStreak days — keep a continuous 7-day streak to light them.',
                              '$gardenFireflyStreak میں سے $currentStreak دن — مسلسل 7 دن کا سلسلہ بنائیں تو جگنو آئیں گے۔',
                            ),
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.35,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            app.t(
              'Best streak: $bestStreak days. Fireflies disappear when a 7-day streak breaks.',
              'بہترین سلسلہ: $bestStreak دن۔ 7 دن کا سلسلہ ٹوٹنے پر جگنو غائب ہو جاتے ہیں۔',
            ),
            style: TextStyle(
              fontSize: 9,
              height: 1.4,
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
