import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/garden.dart';
import '../../state/app_state.dart';
import 'garden_scene.dart';
import 'garden_share.dart';

/// One-time world completion celebration.
///
/// Callers must only invoke this after [GardenProgressionService.sync] has
/// persisted the completion record and queued celebration. The queue entry is
/// acknowledged by the caller after this dialog closes, so terminating the app
/// mid-celebration shows it exactly once on the next visit.
Future<bool?> showGardenCompletionDialog({
  required BuildContext context,
  required AppState app,
  required GardenWorld world,
  required GardenSceneData scene,
  required GardenCompletion? completion,
  required int activeDays,
  required int tasbeehSets,
  required int bestStreak,
  bool hasNextWorld = false,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _GardenCompletionDialog(
      app: app,
      world: world,
      scene: scene,
      completion: completion,
      activeDays: activeDays,
      tasbeehSets: tasbeehSets,
      bestStreak: bestStreak,
      hasNextWorld: hasNextWorld,
    ),
  );
}

class _GardenCompletionDialog extends StatelessWidget {
  final AppState app;
  final GardenWorld world;
  final GardenSceneData scene;
  final GardenCompletion? completion;
  final int activeDays;
  final int tasbeehSets;
  final int bestStreak;
  final bool hasNextWorld;

  const _GardenCompletionDialog({
    required this.app,
    required this.world,
    required this.scene,
    required this.completion,
    required this.activeDays,
    required this.tasbeehSets,
    required this.bestStreak,
    required this.hasNextWorld,
  });

  @override
  Widget build(BuildContext context) {
    final completedAt = completion?.completedAt;
    final dateLabel = completedAt == null
        ? null
        : DateFormat('d MMM yyyy').format(completedAt);
    return PopScope(
      canPop: false,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        backgroundColor: const Color(0xFF07140F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.86, end: 1),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutBack,
              builder: (context, value, child) => Transform.scale(
                scale: value,
                child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(
                      aspectRatio: 4 / 3,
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
                                  Colors.transparent,
                                  const Color(
                                    0xFF07140F,
                                  ).withValues(alpha: 0.92),
                                ],
                                stops: const [0.55, 1.0],
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  return Stack(
                                    children: List.generate(9, (i) {
                                      final x =
                                          0.08 +
                                          ((i * 0.1) % 0.84) *
                                              constraints.maxWidth;
                                      final y =
                                          0.12 +
                                          ((i * 0.23) % 0.5) *
                                              constraints.maxHeight;
                                      return Positioned(
                                        left: x,
                                        top: y,
                                        child: Icon(
                                          Icons.auto_awesome_rounded,
                                          size: i.isEven ? 12 : 8,
                                          color: const Color(
                                            0xFFFFE9A8,
                                          ).withValues(alpha: 0.55),
                                        ),
                                      );
                                    }),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Column(
                        children: [
                          Text(
                            app.t('MASHAALLAH', 'ماشاء اللہ'),
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 3,
                              fontWeight: FontWeight.w900,
                              color: const Color(
                                0xFFE9C46A,
                              ).withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            app.t(
                              'Your Garden Is Complete',
                              'آپ کا باغ مکمل ہو گیا',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            app.t(world.nameEn, world.nameUr),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (dateLabel != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              dateLabel,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    backgroundColor: const Color(0xFF00BFA5),
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                  ),
                                  onPressed: () => shareGardenImage(
                                    context: context,
                                    app: app,
                                    world: world,
                                    scene: scene,
                                    completed: true,
                                  ),
                                  icon: const Icon(
                                    Icons.image_outlined,
                                    size: 17,
                                  ),
                                  label: Text(
                                    app.t('Garden image', 'باغ کی تصویر'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    foregroundColor: Colors.white,
                                    side: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.24,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                  ),
                                  onPressed: () => shareGardenAchievement(
                                    context: context,
                                    app: app,
                                    world: world,
                                    scene: scene,
                                    completion: completion,
                                    activeDays: activeDays,
                                    tasbeehSets: tasbeehSets,
                                    bestStreak: bestStreak,
                                  ),
                                  icon: const Icon(
                                    Icons.workspace_premium_outlined,
                                    size: 17,
                                  ),
                                  label: Text(
                                    app.t('Achievement card', 'کامیابی کارڈ'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).pop(true),
                              child: Text(
                                hasNextWorld
                                    ? app.t(
                                        'Continue to the next world',
                                        'اگلی دنیا کی طرف بڑھیں',
                                      )
                                    : app.t('Continue', 'جاری رکھیں'),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
        ),
      ),
    );
  }
}
