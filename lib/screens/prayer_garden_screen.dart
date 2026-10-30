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

/// F7 — a six-world journey that reflects on-device worship stats.
///
/// Active prayer days grow each world through four stages. Every ten completed
/// tasbeeh sets earn ten flowers (up to 100), and flowers unlock new worlds.
/// Best streaks add fireflies, lighting and rare scenery.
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

  /// Best-effort backfill of streak state and month history. Never counts as
  /// new progress — it only mirrors authoritative server data already earned.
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
    } catch (_) {
      // Offline — local stats and saved Garden progress still render.
    }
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

  Future<void> _syncGarden() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      final stats = context.read<SajdaStatsService>();
      final streak = context.read<StreakState>();
      final result = await _garden.sync(
        activeDays: stats.activeDays,
        tasbeehSets: stats.tasbeehSets,
        bestStreak: streak.solo?.bestStreak ?? 0,
      );
      if (!mounted) return;
      if (result.save.pendingCelebrations.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_maybeShowCelebration());
        });
      }
    } catch (_) {
      // Keep the last persisted Garden state on transient read failures.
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
      // Persist acknowledgement only after the modal has actually closed.
      // App termination mid-modal leaves the queue intact for one retry.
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
      final flowers = gardenFlowerBalance(save.tasbeehSetsHighWater);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            app.t(
              'Earn ${world.unlockFlowers} flowers to unlock ${world.nameEn}. '
                  'You have $flowers of ${world.unlockFlowers}.',
              '${world.nameUr} کھولنے کے لیے ${world.unlockFlowers} پھول حاصل کریں۔ '
                  'آپ کے پاس ${world.unlockFlowers} میں سے $flowers پھول ہیں۔',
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
    final activeWorld = gardenWorldFor(save.activeWorldId) ?? firstGardenWorld;
    final viewedWorld = gardenWorldFor(_viewWorldId) ?? activeWorld;
    final viewingOther = viewedWorld.id != activeWorld.id;
    final scene = GardenSceneData.fromSave(save, viewedWorld);
    final days = save.activeDaysHighWater;
    final flowers = gardenFlowerBalance(save.tasbeehSetsHighWater);
    final todayPrayers = stats.countOn(DateTime.now()).clamp(0, 5);
    final completion = save.completions[viewedWorld.id];
    final completedCount = save.completions.length;
    GardenWorld? nextLockedWorld;
    for (final world in gardenWorlds) {
      if (!save.isUnlocked(world.id)) {
        nextLockedWorld = world;
        break;
      }
    }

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
              activeDays: days,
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
              save: save,
              viewingOther: viewingOther,
              onBackToCurrent: () => setState(() => _viewWorldId = null),
            ),
            const SizedBox(height: 14),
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
                    value: '$days',
                    label: app.t('Active prayer days', 'فعال نماز دن'),
                    color: const Color(0xFF1B7F5C),
                    isDark: isDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.local_florist_rounded,
                    value: '$flowers/100',
                    label: app.t('Flowers', 'پھول'),
                    color: const Color(0xFFC0392B),
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    icon: Icons.local_fire_department_rounded,
                    value: '${save.bestStreakHighWater}',
                    label: app.t('Best streak', 'بہترین سلسلہ'),
                    color: const Color(0xFFB9770E),
                    isDark: isDark,
                  ),
                ),
              ],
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
            _ProgressCard(
              app: app,
              world: viewedWorld,
              scene: scene,
              days: days,
              flowers: flowers,
              todayPrayers: todayPrayers,
              nextLockedWorld: nextLockedWorld,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            _BonusesCard(app: app, save: save, isDark: isDark),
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
                          color: const Color(
                            0xFF1B7F5C,
                          ).withValues(alpha: 0.14),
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
                                '$completedCount of 6 worlds preserved',
                                '6 میں سے $completedCount دنیائیں محفوظ',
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

class _GardenHero extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final GardenSave save;
  final bool viewingOther;
  final VoidCallback onBackToCurrent;

  const _GardenHero({
    required this.app,
    required this.world,
    required this.scene,
    required this.save,
    required this.viewingOther,
    required this.onBackToCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final isUrdu = app.language == 'ur';
    final complete = save.isCompleted(world.id);
    final stage = complete ? 3 : scene.stage;
    final days = save.activeDaysHighWater;
    final progress = complete ? 1.0 : world.progressAt(days);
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
                  Colors.black.withValues(alpha: 0.3),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.08),
                  Colors.black.withValues(alpha: 0.62),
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
                        gardenStageName(stage, isUrdu),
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
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        complete
                            ? Icons.check_circle_rounded
                            : Icons.mosque_rounded,
                        color: complete
                            ? const Color(0xFFE9C46A)
                            : Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          complete
                              ? app.t('Garden complete', 'باغ مکمل')
                              : app.t(
                                  '${days.clamp(0, world.completeActiveDays)}'
                                      ' of ${world.completeActiveDays} active prayer days',
                                  '${world.completeActiveDays} میں سے '
                                      '${days.clamp(0, world.completeActiveDays)} فعال نماز دن',
                                ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (viewingOther)
                        GestureDetector(
                          onTap: onBackToCurrent,
                          child: Text(
                            app.t('Back to current', 'موجودہ پر واپس'),
                            style: const TextStyle(
                              color: Color(0xFFE9C46A),
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        complete
                            ? const Color(0xFFE9C46A)
                            : const Color(0xFF7BE3D2),
                      ),
                    ),
                  ),
                ],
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
                  '${gardenWorlds.where((w) => save.isUnlocked(w.id)).length} of 6 unlocked',
                  '6 میں سے ${gardenWorlds.where((w) => save.isUnlocked(w.id)).length} کھلی',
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
                                  data: GardenSceneData.fromSave(save, world),
                                  animate: false,
                                ),
                                if (!unlocked)
                                  Container(
                                    color: Colors.black.withValues(alpha: 0.55),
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
                                      ? app.t(
                                          '${world.unlockFlowers} flowers',
                                          '${world.unlockFlowers} پھول',
                                        )
                                      : completed
                                      ? app.t('Complete', 'مکمل')
                                      : app.t(
                                          gardenStageName(
                                            world.stageIndexAt(
                                              save.activeDaysHighWater,
                                            ),
                                            app.language == 'ur',
                                          ),
                                          gardenStageName(
                                            world.stageIndexAt(
                                              save.activeDaysHighWater,
                                            ),
                                            true,
                                          ),
                                        ),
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

class _ProgressCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final int days;
  final int flowers;
  final int todayPrayers;
  final GardenWorld? nextLockedWorld;
  final bool isDark;

  const _ProgressCard({
    required this.app,
    required this.world,
    required this.scene,
    required this.days,
    required this.flowers,
    required this.todayPrayers,
    required this.nextLockedWorld,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isUrdu = app.language == 'ur';
    final complete = scene.complete;
    final next = world.nextThresholdAfter(days);
    final nextStage = next == null ? null : world.stageIndexAt(next);
    final nextDays = next ?? world.completeActiveDays;
    final lockedWorld = nextLockedWorld;
    final remainingFlowers = lockedWorld == null
        ? 0
        : (lockedWorld.unlockFlowers - flowers).clamp(
            0,
            lockedWorld.unlockFlowers,
          );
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
                  app.t('Prayer guidance', 'نماز کی رہنمائی'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                app.t('Namaz is the path', 'نماز ہی راستہ ہے'),
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _GuidanceMetric(
                  icon: Icons.today_rounded,
                  color: const Color(0xFF1B7F5C),
                  value: '$todayPrayers / 5',
                  label: app.t("Today's prayers", 'آج کی نمازیں'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _GuidanceMetric(
                  icon: Icons.local_florist_rounded,
                  color: const Color(0xFFC0392B),
                  value: '$flowers / 100',
                  label: app.t('Flower balance', 'پھولوں کا توازن'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            app.t(
              'Active prayer days grow this world. Flowers unlock new worlds.',
              'فعال نماز کے دن اس دنیا کو بڑھاتے ہیں۔ پھول نئی دنیائیں کھولتے ہیں۔',
            ),
            style: TextStyle(
              fontSize: 9.5,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 14),
                      color: days >= world.stageActiveDays[i]
                          ? const Color(0xFF1B7F5C)
                          : (isDark
                                ? AppColors.darkSurfaceAlt
                                : AppColors.lightBorder),
                    ),
                  ),
                Column(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: days >= world.stageActiveDays[i]
                            ? const Color(0xFF1B7F5C)
                            : Colors.transparent,
                        border: Border.all(
                          color: days >= world.stageActiveDays[i]
                              ? const Color(0xFF1B7F5C)
                              : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : AppColors.lightBorder),
                          width: 1.5,
                        ),
                      ),
                      child: days >= world.stageActiveDays[i]
                          ? const Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 62,
                      child: Text(
                        gardenStageName(i, isUrdu),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 7.5,
                          height: 1.15,
                          fontWeight: days >= world.stageActiveDays[i]
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: days >= world.stageActiveDays[i]
                              ? null
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 9),
          Text(
            complete
                ? app.t(
                    'MashaAllah — this garden is complete.',
                    'ماشاء اللہ — یہ باغ مکمل ہے۔',
                  )
                : app.t(
                    '${nextDays - days} more active prayer days to '
                        '${gardenStageName(nextStage ?? 3, false)} '
                        '($nextDays total).',
                    '${nextDays - days} مزید فعال نماز دن '
                        '${gardenStageName(nextStage ?? 3, true)} تک '
                        '($nextDays کل)۔',
                  ),
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (lockedWorld != null) ...[
            const SizedBox(height: 11),
            Divider(
              height: 1,
              color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: Color(0xFFB9770E),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    app.t(
                      'Next world · ${lockedWorld.nameEn}',
                      'اگلی دنیا · ${lockedWorld.nameUr}',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$flowers / ${lockedWorld.unlockFlowers}',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFB9770E),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: lockedWorld.unlockProgressAt(flowers),
                minHeight: 5,
                backgroundColor: isDark
                    ? AppColors.darkSurfaceAlt
                    : AppColors.lightBorder,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFFB9770E),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              app.t(
                '$remainingFlowers more flowers to unlock '
                    '${lockedWorld.nameEn}. Every 10 completed tasbeeh sets '
                    'adds 10 flowers.',
                '${lockedWorld.nameUr} کھولنے کے لیے $remainingFlowers مزید پھول۔ '
                    'ہر 10 مکمل تسبیح دور 10 پھول بڑھاتے ہیں۔',
              ),
              style: TextStyle(
                fontSize: 9,
                height: 1.4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              app.t(
                'All six worlds are unlocked. Keep growing your collection.',
                'چھوں دنیائیں کھل چکی ہیں۔ اپنا مجموعہ بڑھاتے رہیں۔',
              ),
              style: TextStyle(
                fontSize: 9,
                height: 1.4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GuidanceMetric extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const _GuidanceMetric({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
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

class _BonusesCard extends StatelessWidget {
  final AppState app;
  final GardenSave save;
  final bool isDark;

  const _BonusesCard({
    required this.app,
    required this.save,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final flowerBonus = gardenFlowerBalance(save.tasbeehSetsHighWater);
    final fireflies = gardenFireflies(save.bestStreakHighWater);
    final nextFlowerSet = ((save.tasbeehSetsHighWater ~/ 10) + 1) * 10;
    final flowerCapReached = flowerBonus >= gardenFlowerLimit;
    final nextStreak = _nextMilestone(
      save.bestStreakHighWater,
      gardenStreakMilestones,
    );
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
                app.t('Bonus blessings', 'اضافی برکتیں'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _BonusRow(
            color: const Color(0xFFC0392B),
            icon: Icons.local_florist_rounded,
            title: app.t(
              '$flowerBonus flowers from ${save.tasbeehSetsHighWater} tasbeeh sets',
              '${save.tasbeehSetsHighWater} تسبیح دور سے $flowerBonus پھول',
            ),
            subtitle: flowerCapReached
                ? app.t(
                    'Your flower balance is full at 100.',
                    'آپ کے پھولوں کا توازن 100 پر مکمل ہے۔',
                  )
                : app.t(
                    'Complete $nextFlowerSet total sets to earn the next 10 flowers.',
                    'اگلے 10 پھولوں کے لیے کل $nextFlowerSet دور مکمل کریں۔',
                  ),
          ),
          const SizedBox(height: 9),
          _BonusRow(
            color: const Color(0xFF7D3C98),
            icon: Icons.local_fire_department_rounded,
            title: app.t(
              '$fireflies fireflies from a ${save.bestStreakHighWater}-day best streak',
              '${save.bestStreakHighWater} دن کے بہترین سلسلے سے $fireflies جگنو',
            ),
            subtitle: nextStreak == null
                ? app.t(
                    'The garden glows with every earned light.',
                    'باغ ہر کمائی ہوئی روشنی سے چمکتا ہے۔',
                  )
                : app.t(
                    'A $nextStreak-day best streak brings the next glow.',
                    '$nextStreak دن کا بہترین سلسلہ اگلی روشنی لاتا ہے۔',
                  ),
          ),
          const SizedBox(height: 7),
          Text(
            app.t(
              'Tasbeeh earns flowers that unlock worlds — prayer days grow each garden.',
              'تسبیح پھول کماتی ہے جو دنیائیں کھولتے ہیں — نماز کے دن ہر باغ کو بڑھاتے ہیں۔',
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

  int? _nextMilestone(int value, List<int> milestones) {
    for (final milestone in milestones) {
      if (value < milestone) return milestone;
    }
    return null;
  }
}

class _BonusRow extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;

  const _BonusRow({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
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
    );
  }
}
