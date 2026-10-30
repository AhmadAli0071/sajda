import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/garden.dart';
import '../../state/app_state.dart';
import '../../utils/share_image.dart';
import 'garden_scene.dart';

const String _storeUrl =
    'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

enum GardenShareKind { gardenImage, achievementCard }

/// Clean, high-resolution full-Garden export: environment, world name and
/// tasteful branding only — no controls, app bars or loading indicators.
class GardenImageCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final bool completed;

  const GardenImageCard({
    super.key,
    required this.app,
    required this.world,
    required this.scene,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GardenScene(
              world: world,
              data: scene,
              animate: false,
              staticPhase: 0.42,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x66000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xCC06140F),
                  ],
                  stops: [0.0, 0.22, 0.55, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 18,
              top: 18,
              right: 18,
              child: Row(
                children: [
                  const Icon(
                    Icons.mosque_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'SAJDA',
                    style: TextStyle(
                      letterSpacing: 3,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const Spacer(),
                  if (completed)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9C46A).withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 11,
                            color: Color(0xFF3D2E00),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            app.t('COMPLETE', 'مکمل'),
                            style: const TextStyle(
                              fontSize: 8,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF3D2E00),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.t('MY PRAYER GARDEN', 'میرا نماز کا باغ'),
                    style: TextStyle(
                      fontSize: 8.5,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.64),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    app.t(world.nameEn, world.nameUr),
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    app.t(world.descriptionEn, world.descriptionUr),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.35,
                      color: Colors.white.withValues(alpha: 0.78),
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

/// Designed achievement card with artwork, completion badge, date and the
/// optional active-day / tasbeeh / streak statistics.
class GardenAchievementCard extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final GardenCompletion? completion;
  final int activeDays;
  final int tasbeehSets;
  final int bestStreak;
  final bool showStats;

  const GardenAchievementCard({
    super.key,
    required this.app,
    required this.world,
    required this.scene,
    required this.completion,
    required this.activeDays,
    required this.tasbeehSets,
    required this.bestStreak,
    this.showStats = true,
  });

  @override
  Widget build(BuildContext context) {
    final completedAt = completion?.completedAt;
    final dateLabel = completedAt == null
        ? null
        : DateFormat('d MMM yyyy').format(completedAt);
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: const Color(0xFF07140F),
          child: Column(
            children: [
              Expanded(
                flex: 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GardenScene(
                      world: world,
                      data: scene,
                      animate: false,
                      staticPhase: 0.42,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            const Color(0xFF07140F).withValues(alpha: 0.85),
                          ],
                          stops: const [0.58, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      top: 18,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.mosque_rounded,
                            color: Colors.white70,
                            size: 15,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'SAJDA',
                            style: TextStyle(
                              letterSpacing: 3,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFE9C46A), Color(0xFFF6E3A1)],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.emoji_events_rounded,
                                  size: 11,
                                  color: Color(0xFF3D2E00),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  app.t('GARDEN COMPLETE', 'باغ مکمل'),
                                  style: const TextStyle(
                                    fontSize: 8,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF3D2E00),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (dateLabel != null)
                            Text(
                              dateLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        app.t(world.nameEn, world.nameUr),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        app.t(
                          'A garden grown through prayer and remembrance.',
                          'نماز اور ذکر سے اگایا گیا باغ۔',
                        ),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                      const Spacer(),
                      if (showStats)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _stat('$activeDays', app.t('DAYS', 'دن')),
                              _stat('$tasbeehSets', app.t('TASBEEH', 'تسبیح')),
                              _stat('$bestStreak', app.t('STREAK', 'سلسلہ')),
                            ],
                          ),
                        ),
                      const SizedBox(height: 9),
                      Text(
                        'play.google.com/store/apps/details?id=com.sajda.dataplus',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.28),
                          fontSize: 7,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.5),
            fontSize: 7,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

Future<void> shareGardenImage({
  required BuildContext context,
  required AppState app,
  required GardenWorld world,
  required GardenSceneData scene,
  required bool completed,
}) {
  return shareWidgetAsImage(
    context: context,
    widget: MediaQuery.withNoTextScaling(
      child: GardenImageCard(
        app: app,
        world: world,
        scene: scene,
        completed: completed,
      ),
    ),
    fileName: 'sajda_garden_${world.id}',
    caption:
        '${app.t('My Prayer Garden', 'میرا نماز کا باغ')} — '
        '${app.t(world.nameEn, world.nameUr)}\n$_storeUrl',
  );
}

Future<void> shareGardenAchievement({
  required BuildContext context,
  required AppState app,
  required GardenWorld world,
  required GardenSceneData scene,
  required GardenCompletion? completion,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  bool showStats = true,
}) {
  return shareWidgetAsImage(
    context: context,
    widget: MediaQuery.withNoTextScaling(
      child: GardenAchievementCard(
        app: app,
        world: world,
        scene: scene,
        completion: completion,
        activeDays: activeDays,
        tasbeehSets: tasbeehSets,
        bestStreak: bestStreak,
        showStats: showStats,
      ),
    ),
    fileName: 'sajda_garden_achievement_${world.id}',
    caption:
        '${app.t('Alhamdulillah! My garden is complete:', 'الحمدللہ! میرا باغ مکمل ہوا:')} '
        '${app.t(world.nameEn, world.nameUr)}\n$_storeUrl',
  );
}

/// Share chooser with both formats and an optional statistics toggle for the
/// achievement card. Each option opens the existing preview dialog, which
/// also handles cancellation and capture failures without crashing.
Future<void> showGardenShareSheet({
  required BuildContext context,
  required AppState app,
  required GardenWorld world,
  required GardenSceneData scene,
  required GardenCompletion? completion,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  GardenShareKind initialKind = GardenShareKind.gardenImage,
}) {
  var kind = initialKind;
  var showStats = true;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (builderContext, setState) {
          final dark = Theme.of(builderContext).brightness == Brightness.dark;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.t('Share your garden', 'اپنا باغ شیئر کریں'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    app.t(world.nameEn, world.nameUr),
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(
                        builderContext,
                      ).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ShareOptionTile(
                    selected: kind == GardenShareKind.gardenImage,
                    icon: Icons.image_outlined,
                    title: app.t('Full garden image', 'باغ کی مکمل تصویر'),
                    subtitle: app.t(
                      'A clean, high-resolution scene.',
                      'صاف اور اعلیٰ ریزولوشن منظر۔',
                    ),
                    onTap: () =>
                        setState(() => kind = GardenShareKind.gardenImage),
                  ),
                  const SizedBox(height: 8),
                  _ShareOptionTile(
                    selected: kind == GardenShareKind.achievementCard,
                    icon: Icons.workspace_premium_outlined,
                    title: app.t('Achievement card', 'کامیابی کارڈ'),
                    subtitle: app.t(
                      'World badge, date and optional stats.',
                      'دنیا کا بیج، تاریخ اور اختیاری اعداد و شمار۔',
                    ),
                    onTap: () =>
                        setState(() => kind = GardenShareKind.achievementCard),
                  ),
                  if (kind == GardenShareKind.achievementCard)
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        app.t('Include my statistics', 'میرے اعداد شامل کریں'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: showStats,
                      onChanged: (value) => setState(() => showStats = value),
                    ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: dark
                            ? const Color(0xFF00BFA5)
                            : const Color(0xFF0D5C46),
                      ),
                      onPressed: () async {
                        Navigator.pop(sheetContext);
                        await Future<void>.delayed(Duration.zero);
                        if (!context.mounted) return;
                        if (kind == GardenShareKind.gardenImage) {
                          shareGardenImage(
                            context: context,
                            app: app,
                            world: world,
                            scene: scene,
                            completed: scene.complete,
                          );
                        } else {
                          shareGardenAchievement(
                            context: context,
                            app: app,
                            world: world,
                            scene: scene,
                            completion: completion,
                            activeDays: activeDays,
                            tasbeehSets: tasbeehSets,
                            bestStreak: bestStreak,
                            showStats: showStats,
                          );
                        }
                      },
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: Text(
                        app.t('Preview & share', 'پیش نظارہ اور شیئر'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: dark ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _ShareOptionTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShareOptionTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected
              ? scheme.primary.withValues(alpha: 0.1)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
          border: Border.all(
            color: selected
                ? scheme.primary.withValues(alpha: 0.6)
                : scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 20, color: scheme.primary),
          ],
        ),
      ),
    );
  }
}
