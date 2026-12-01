import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/garden_worlds.dart';
import '../models/garden.dart';
import '../services/garden_progression_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/garden/garden_scene.dart';
import '../widgets/garden/garden_share.dart';

class GardenCollectionScreen extends StatelessWidget {
  const GardenCollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final garden = context.watch<GardenProgressionService>();
    final save = garden.save;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final completed = save.completions.length;
    final activeWorld = gardenWorldFor(save.activeWorldId) ?? firstGardenWorld;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(title: Text(app.t('Garden Collection', 'باغ کا مجموعہ'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF071E2B),
                  Color(0xFF0F4C5C),
                  Color(0xFF1B7F6B),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_stories_rounded,
                  color: Colors.white,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.t(
                          '$completed of ${gardenWorlds.length} gardens complete',
                          '${gardenWorlds.length} میں سے $completed باغات مکمل',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        app.t(
                          'Every completed garden is kept here forever.',
                          'ہر مکمل باغ ہمیشہ کے لیے یہاں محفوظ رہتا ہے۔',
                        ),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.68),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFFE9C46A),
                      size: 18,
                    ),
                    Text(
                      '${save.currentStreak}',
                      style: const TextStyle(
                        color: Color(0xFFE9C46A),
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      app.t('streak', 'سلسلہ'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.68),
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 206,
            ),
            itemCount: gardenWorlds.length,
            itemBuilder: (context, index) {
              final world = gardenWorlds[index];
              return _CollectionTile(
                app: app,
                world: world,
                save: save,
                isActive: world.id == activeWorld.id,
                isDark: isDark,
                onTap: () => _openWorld(context, world, save),
              );
            },
          ),
        ],
      ),
    );
  }

  void _openWorld(BuildContext context, GardenWorld world, GardenSave save) {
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
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GardenWorldViewScreen(worldId: world.id),
      ),
    );
  }
}

class _CollectionTile extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSave save;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  const _CollectionTile({
    required this.app,
    required this.world,
    required this.save,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final unlocked = save.isUnlocked(world.id);
    final completed = save.isCompleted(world.id);
    final scene = GardenSceneData.fromSave(save, world);
    final completion = save.completions[world.id];
    final date = completion?.completedAt;
    final progress = completed ? 1.0 : world.progressOf(scene.progress);
    final index = gardenWorlds.indexWhere((w) => w.id == world.id);
    final previous = index > 0 ? gardenWorlds[index - 1] : null;
    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.lightCard,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GardenScene(world: world, data: scene, animate: false),
                  if (!unlocked)
                    Container(
                      color: Colors.black.withValues(alpha: 0.58),
                      child: Center(
                        child: Semantics(
                          label: previous == null
                              ? app.t('Locked', 'بند')
                              : app.t(
                                  'Locked. Complete ${previous.nameEn} first.',
                                  'بند۔ پہلے ${previous.nameUr} مکمل کریں۔',
                                ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                color: Colors.white.withValues(alpha: 0.9),
                                size: 22,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                previous == null
                                    ? app.t('Locked', 'بند')
                                    : app.t(
                                        'Complete ${previous.nameEn}',
                                        '${previous.nameUr} مکمل کریں',
                                      ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (completed)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE9C46A),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: Color(0xFF3D2E00),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              Icons.emoji_events_rounded,
                              size: 10,
                              color: Color(0xFF3D2E00),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (isActive && unlocked)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          app.t('CURRENT', 'موجودہ'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 7.5,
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
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.t(world.nameEn, world.nameUr),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    !unlocked
                        ? app.t('Locked', 'بند')
                        : completed
                        ? date == null
                              ? app.t('Completed', 'مکمل')
                              : DateFormat('d MMM yyyy').format(date)
                        : '${(progress * 100).round()}% · '
                              '${scene.trees}/${world.requiredTrees} '
                              '${app.t('trees', 'درخت')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      color: completed
                          ? const Color(0xFFB9770E)
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: completed ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GardenWorldViewScreen extends StatelessWidget {
  final String worldId;

  const GardenWorldViewScreen({super.key, required this.worldId});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final garden = context.watch<GardenProgressionService>();
    final save = garden.save;
    final world = gardenWorldFor(worldId) ?? firstGardenWorld;
    final scene = GardenSceneData.fromSave(save, world);
    final completion = save.completions[world.id];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = scene.progress;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        title: Text(app.t(world.nameEn, world.nameUr)),
        actions: [
          IconButton(
            tooltip: app.t('Share', 'شیئر کریں'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => showGardenShareSheet(
              context: context,
              app: app,
              world: world,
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            height: 400,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              color: const Color(0xFF071E2B),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                GardenScene(world: world, data: scene, animate: true),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.38),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          scene.complete
                              ? Icons.emoji_events_rounded
                              : Icons.eco_rounded,
                          color: scene.complete
                              ? const Color(0xFFE9C46A)
                              : Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            scene.complete
                                ? app.t('Garden complete', 'باغ مکمل')
                                : app.t(
                                    '${gardenPhaseName(world.phase, app.language == 'ur')} garden',
                                    '${gardenPhaseName(world.phase, true)} باغ',
                                  ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${scene.trees + scene.flowers + scene.birds + scene.animals}'
                          ' / ${world.totalRequiredElements}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            app.t(world.descriptionEn, world.descriptionUr),
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          _ElementsCard(app: app, world: world, progress: progress, isDark: isDark),
          const SizedBox(height: 10),
          if (completion != null)
            _InfoCard(
              isDark: isDark,
              icon: Icons.emoji_events_rounded,
              color: const Color(0xFFB9770E),
              title: app.t('Completed', 'مکمل'),
              body: completion.completedAt == null
                  ? app.t(
                      'Legacy progress carried over from your existing garden.',
                      'آپ کے موجودہ باغ سے منتقل شدہ پرانی پیش رفت۔',
                    )
                  : DateFormat('d MMMM yyyy').format(completion.completedAt!),
            )
          else
            _InfoCard(
              isDark: isDark,
              icon: Icons.spa_rounded,
              color: const Color(0xFF1B7F5C),
              title: app.t('Still growing', 'ابھی بڑھ رہا ہے'),
              body: app.t(
                'Complete all targets to unlock the next garden.',
                'اگلا باغ کھولنے کے لیے تمام اہداف پورے کریں۔',
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => shareGardenImage(
                    context: context,
                    app: app,
                    world: world,
                    scene: scene,
                    completed: scene.complete,
                  ),
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: Text(
                    app.t('Garden image', 'باغ کی تصویر'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: completion == null
                      ? null
                      : () => shareGardenAchievement(
                          context: context,
                          app: app,
                          world: world,
                          scene: scene,
                          completion: completion,
                          activeDays: save.activeDaysHighWater,
                          tasbeehSets: save.tasbeehSetsHighWater,
                          bestStreak: save.bestStreakHighWater,
                        ),
                  icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                  label: Text(
                    app.t('Achievement card', 'کامیابی کارڈ'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ElementsCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenProgress progress;
  final bool isDark;

  const _ElementsCard({
    required this.app,
    required this.world,
    required this.progress,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      _ElementLine(
        icon: Icons.park_rounded,
        color: const Color(0xFF2E7D32),
        label: app.t('Trees', 'درخت'),
        value: progress.trees.clamp(0, world.requiredTrees).toInt(),
        target: world.requiredTrees,
      ),
      _ElementLine(
        icon: Icons.local_florist_rounded,
        color: const Color(0xFFC0392B),
        label: app.t('Flowers', 'پھول'),
        value: progress.flowers.clamp(0, world.requiredFlowers).toInt(),
        target: world.requiredFlowers,
      ),
      if (world.requiresBirds)
        _ElementLine(
          icon: Icons.flutter_dash_rounded,
          color: const Color(0xFF1F6FB2),
          label: app.t('Birds', 'پرندے'),
          value: progress.birds.clamp(0, world.requiredBirds).toInt(),
          target: world.requiredBirds,
        ),
      if (world.requiresAnimals)
        _ElementLine(
          icon: Icons.pets_rounded,
          color: const Color(0xFF8E5A2B),
          label: app.t('Animals', 'جانور'),
          value: progress.animals.clamp(0, world.requiredAnimals).toInt(),
          target: world.requiredAnimals,
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco_rounded, size: 17, color: Color(0xFF1B7F5C)),
              const SizedBox(width: 7),
              Text(
                app.t('Garden elements', 'باغ کے عناصر'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }
}

class _ElementLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final int value;
  final int target;

  const _ElementLine({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.target,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = target <= 0 ? 1.0 : (value / target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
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
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '$value / $target',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 4,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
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

class _InfoCard extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _InfoCard({
    required this.isDark,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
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
