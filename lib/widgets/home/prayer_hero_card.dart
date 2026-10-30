import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'home_chrome.dart';
import 'home_models.dart';

class PrayerHeroCard extends StatelessWidget {
  final HomePrayerViewData data;
  final String hijriDate;
  final String gregorianDate;
  final String cityLabel;
  final VoidCallback onLocationTap;
  final VoidCallback onPrayerTimes;

  const PrayerHeroCard({
    super.key,
    required this.data,
    required this.hijriDate,
    required this.gregorianDate,
    required this.cityLabel,
    required this.onLocationTap,
    required this.onPrayerTimes,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sceneWidth = (constraints.maxWidth * 0.46).clamp(132.0, 224.0);
        final sceneHeight = sceneWidth * 235 / 240;
        final compact = constraints.maxWidth < 380;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(27),
            border: Border.all(
              color: AppColors.homeGold.withValues(alpha: 0.72),
              width: 1.15,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.homeGreenDeep.withValues(alpha: 0.28),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25.5),
            child: Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF0B6B58),
                          Color(0xFF055044),
                          Color(0xFF033C35),
                        ],
                        stops: [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: const HomePatternPainter(color: Colors.white),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 58,
                  width: sceneWidth,
                  height: sceneHeight,
                  child: Image.asset(
                    'assets/ui/illustrations/mosque_hero_scene.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.topRight,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 16 : 20,
                    compact ? 16 : 18,
                    compact ? 16 : 20,
                    compact ? 14 : 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.calendar_month_outlined,
                              color: Colors.white.withValues(alpha: 0.76),
                              size: 17,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hijriDate,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.94),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  gregorianDate,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.66),
                                    fontSize: 11.3,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HeroLocationPill(
                            label: cityLabel,
                            onTap: onLocationTap,
                          ),
                        ],
                      ),
                      SizedBox(height: compact ? 14 : 18),
                      Text(
                        data.heroLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.66),
                          fontSize: 10.5,
                          letterSpacing: 1.9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Padding(
                        padding: EdgeInsets.only(
                          right: compact ? sceneWidth * 0.18 : sceneWidth * 0.3,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  data.prayerName,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'serif',
                                    fontSize: 35,
                                    fontWeight: FontWeight.w700,
                                    height: 1.05,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _HeroTimePill(time: data.prayerTime),
                          ],
                        ),
                      ),
                      if (!data.waiting) ...[
                        const SizedBox(height: 13),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: SizedBox(
                            height: 7,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                  color: Colors.white.withValues(alpha: 0.17),
                                ),
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: data.progress.clamp(0.02, 1.0),
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFFB9F4E4),
                                          Color(0xFFF7FDF6),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ] else
                        const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            data.waiting
                                ? Icons.schedule_rounded
                                : Icons.hourglass_bottom_rounded,
                            color: Colors.white.withValues(alpha: 0.74),
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              data.countdown,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.93),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (data.nextLine != null) ...[
                        const SizedBox(height: 12),
                        _NextPrayerStrip(
                          label: data.nextLine!,
                          onTap: onPrayerTimes,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HeroLocationPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HeroLocationPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 116),
          padding: const EdgeInsets.fromLTRB(8, 6, 5, 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                color: Colors.white,
                size: 13,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white70,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTimePill extends StatelessWidget {
  final String time;

  const _HeroTimePill({required this.time});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 7, 11, 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule_rounded, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            time,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPrayerStrip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _NextPrayerStrip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 9, 9, 9),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.17),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.nightlight_round,
                color: AppColors.homeGold,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.8),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
