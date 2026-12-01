import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/streak_v2.dart';
import '../../screens/solo_dashboard_screen.dart';
import '../../screens/streak_home_screen.dart';
import '../../state/app_state.dart';
import '../../state/streak_state.dart';
import '../../theme/app_theme.dart';
import '../language_switcher.dart';

class StreakSummaryCard extends StatelessWidget {
  const StreakSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final streak = context.watch<StreakState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final solo = streak.solo;
    final active = solo?.started ?? false;
    final todayDone = solo?.today.completedCount ?? 0;
    final loading =
        app.isAuthenticated &&
        solo == null &&
        streak.soloPhase == StreakLoadPhase.loading;

    if (loading) {
      return Container(
        height: 118,
        decoration: BoxDecoration(
          color: AppColors.homeCard(isDark),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: AppColors.homeHairline(isDark)),
        ),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppColors.homeGreen,
          ),
        ),
      );
    }

    void open() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              active ? const SoloDashboardScreen() : const StreakHomeScreen(),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(23),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [AppColors.darkSurface, AppColors.darkSurfaceAlt]
                  : [AppColors.homePaper, const Color(0xFFF9F5E9)],
            ),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: AppColors.homeGold.withValues(alpha: isDark ? 0.35 : 0.5),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.055),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Full-height leaf so no blank bands sit above/below it.
              Positioned(
                right: 50,
                top: 0,
                bottom: 0,
                child: Opacity(
                  opacity: isDark ? 0.13 : 0.32,
                  child: Image.asset(
                    'assets/ui/decorations/streak_leaves.png',
                    fit: BoxFit.fitHeight,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                child: Row(
                  children: [
                    _ShieldBadge(isDark: isDark),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  app.t('Your Streak', 'آپ کا سلسلہ'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.homeText(isDark),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              _InfoDot(isDark: isDark, app: app),
                              if (active && (solo?.currentStreak ?? 0) > 0) ...[
                                const SizedBox(width: 6),
                                _StreakCountBadge(
                                  count: solo!.currentStreak,
                                  isDark: isDark,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '$todayDone',
                                style: TextStyle(
                                  color: isDark
                                      ? AppColors.primary
                                      : AppColors.homeGreen,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  '/5 ${app.t('today', 'آج')}',
                                  style: TextStyle(
                                    color: AppColors.homeSubText(isDark),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _PrayerDots(
                            today: solo?.today,
                            isDark: isDark,
                            app: app,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ViewPill(
                      label: active
                          ? app.t('View', 'دیکھیں')
                          : app.t('Start', 'شروع'),
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShieldBadge extends StatelessWidget {
  final bool isDark;

  const _ShieldBadge({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 54,
      child: Image.asset(
        'assets/ui/illustrations/streak_shield.png',
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [AppColors.homeGreen, AppColors.homeGreenDeep],
            ),
            border: Border.all(color: AppColors.homeGold, width: 2),
          ),
          child: const Icon(
            Icons.local_fire_department_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
      ),
    );
  }
}

class _InfoDot extends StatelessWidget {
  final bool isDark;
  final AppState app;

  const _InfoDot({required this.isDark, required this.app});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: app.t('About streaks', 'سٹریک کے بارے میں'),
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(app.t('Your Salah Streak', 'آپ کا نماز سلسلہ')),
            content: Text(
              app.t(
                'Complete all five prayers in a day to keep your streak alive. Open the Streak tab to check off each prayer.',
                'اپنا سلسلہ جاری رکھنے کے لیے دن کی پانچوں نمازیں مکمل کریں۔ ہر نماز مکمل کرنے کے لیے سٹریک ٹیب کھولیں۔',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(app.t('Got it', 'سمجھ گیا')),
              ),
            ],
          ),
        ),
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: 17,
          height: 17,
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.homeGold.withValues(alpha: 0.22)
                : AppColors.homeGoldSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.info_outline_rounded,
            size: 11,
            color: isDark ? AppColors.homeGold : const Color(0xFF8B713A),
          ),
        ),
      ),
    );
  }
}

class _StreakCountBadge extends StatelessWidget {
  final int count;
  final bool isDark;

  const _StreakCountBadge({required this.count, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.homeGold.withValues(alpha: isDark ? 0.18 : 0.22),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 10,
            color: AppColors.homeGold,
          ),
          const SizedBox(width: 2),
          Text(
            '$count',
            style: TextStyle(
              color: isDark ? AppColors.homeGold : const Color(0xFF7B6228),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerDots extends StatelessWidget {
  final DayProgress? today;
  final bool isDark;
  final AppState app;

  const _PrayerDots({
    required this.today,
    required this.isDark,
    required this.app,
  });

  @override
  Widget build(BuildContext context) {
    const prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
    return Row(
      children: [
        for (final prayer in prayers) ...[
          Semantics(
            label: '${app.t('Prayer', 'نماز')} $prayer',
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: today?.of(prayer) == true
                    ? AppColors.homeGreen
                    : (isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFE6E0D2)),
                shape: BoxShape.circle,
                border: today?.of(prayer) == true
                    ? Border.all(
                        color: AppColors.homeGold.withValues(alpha: 0.9),
                        width: 1.2,
                      )
                    : null,
              ),
            ),
          ),
          if (prayer != 'isha') const SizedBox(width: 7),
        ],
      ],
    );
  }
}

class _ViewPill extends StatelessWidget {
  final String label;
  final bool isDark;

  const _ViewPill({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.homeGreen, AppColors.homeGreenDeep],
        ),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: AppColors.homeGreen.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: Colors.white,
            size: 16,
          ),
        ],
      ),
    );
  }
}

class QuickAccessItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color background;
  final Color backgroundStrong;
  final VoidCallback onTap;

  const QuickAccessItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.background,
    required this.backgroundStrong,
    required this.onTap,
  });
}

/// Compact quick access card used inside the single horizontal row.
class _QuickAccessCompactTile extends StatelessWidget {
  final QuickAccessItem item;

  const _QuickAccessCompactTile(this.item);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark
        ? Color.alphaBlend(
            item.backgroundStrong.withValues(alpha: 0.1),
            AppColors.darkSurface,
          )
        : item.background;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 11, 10, 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [cardColor, AppColors.darkSurface]
                  : [
                      item.background,
                      Color.lerp(item.background, item.backgroundStrong, 0.55)!,
                    ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.accent.withValues(alpha: isDark ? 0.28 : 0.18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.accent.withValues(alpha: isDark ? 0.2 : 0.14),
                  border: Border.all(
                    color: item.accent.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(item.icon, color: item.accent, size: 17),
              ),
              const Spacer(),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.homeText(isDark),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All four quick access features in one horizontal row.
///
/// On normal phones the row is fully visible; on very narrow devices the
/// tiles keep a comfortable size and the row scrolls horizontally instead
/// of shrinking into unusable cards.
class QuickAccessRow extends StatelessWidget {
  final List<QuickAccessItem> items;

  const QuickAccessRow({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        const minTileWidth = 76.0;
        final fits =
            (constraints.maxWidth + gap) / items.length >= minTileWidth + gap;
        if (fits) {
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                // Fixed height: the tile's Column uses a Spacer, which
                // needs a bounded height (sliver/scroll parents hand down
                // unbounded height constraints).
                Expanded(
                  child: SizedBox(
                    height: 104,
                    child: _QuickAccessCompactTile(items[i]),
                  ),
                ),
              ],
            ],
          );
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: SizedBox(
            height: 104,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  SizedBox(width: 88, child: _QuickAccessCompactTile(items[i])),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class QuickAccessCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color background;
  final Color backgroundStrong;
  final VoidCallback onTap;

  const QuickAccessCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.background,
    required this.backgroundStrong,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark
        ? Color.alphaBlend(
            backgroundStrong.withValues(alpha: 0.1),
            AppColors.darkSurface,
          )
        : background;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [cardColor, AppColors.darkSurface]
                  : [
                      background,
                      Color.lerp(background, backgroundStrong, 0.55)!,
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.035 : 0.05),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -18,
                bottom: -22,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: isDark ? 0.05 : 0.06),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(
                                alpha: isDark ? 0.2 : 0.14,
                              ),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Icon(icon, color: accent, size: 19),
                          ),
                          const Spacer(),
                          Container(
                            width: 21,
                            height: 21,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.1),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              color: accent,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Large-text users: scale the label block down to the
                      // space left instead of pushing past the card edge.
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: w,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.homeText(isDark),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.homeSubText(isDark),
                                    fontSize: 12,
                                    height: 1.3,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PremiumAyahCard extends StatelessWidget {
  final String title;
  final String arabic;
  final String? translation;
  final String contentLang;
  final ValueChanged<String> onLanguageChanged;
  final String surahName;
  final String verseRef;

  const PremiumAyahCard({
    super.key,
    required this.title,
    required this.arabic,
    required this.translation,
    required this.contentLang,
    required this.onLanguageChanged,
    required this.surahName,
    required this.verseRef,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [AppColors.darkSurface, AppColors.darkSurfaceAlt]
              : [AppColors.homePaper, const Color(0xFFFBF7EC)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.homeGold.withValues(alpha: isDark ? 0.4 : 0.58),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 4,
            left: 4,
            width: 54,
            height: 58,
            child: Transform.flip(
              flipX: true,
              flipY: true,
              child: Image.asset(
                'assets/ui/decorations/ayah_corner.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Positioned(
            right: 4,
            bottom: 4,
            width: 54,
            height: 58,
            child: Image.asset(
              'assets/ui/decorations/ayah_corner.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 540;
                    final heading = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.homeMint.withValues(
                              alpha: isDark ? 0.12 : 1,
                            ),
                            border: Border.all(
                              color: AppColors.homeGold.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Icon(
                            Icons.auto_stories_rounded,
                            color: AppColors.homeGreen,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.homeText(isDark),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 31,
                          height: 1.2,
                          color: AppColors.homeGold.withValues(alpha: 0.6),
                        ),
                      ],
                    );
                    final chips = _AyahLanguageChips(
                      selected: contentLang,
                      onChanged: onLanguageChanged,
                      isDark: isDark,
                    );
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: heading),
                          const SizedBox(width: 10),
                          chips,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        const SizedBox(height: 9),
                        Align(alignment: Alignment.centerRight, child: chips),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.homeText(isDark),
                    fontFamily: 'serif',
                    fontSize: 20,
                    height: 1.9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (translation != null && translation!.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    translation!,
                    textDirection: contentLang == 'ur'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    textAlign: contentLang == 'ur'
                        ? TextAlign.right
                        : TextAlign.center,
                    style: TextStyle(
                      color: AppColors.homeSubText(isDark),
                      fontSize: 13.5,
                      height: 1.65,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 5,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.homeGreen,
                      size: 14,
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        surahName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isDark
                              ? AppColors.homeGold
                              : const Color(0xFF8B713A),
                          fontFamily: 'serif',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      verseRef,
                      style: TextStyle(
                        color: isDark
                            ? AppColors.homeGold
                            : const Color(0xFF8B713A),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AyahLanguageChips extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  final bool isDark;

  const _AyahLanguageChips({
    required this.selected,
    required this.onChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (code, label) in kContentLanguages) ...[
              _chip(code, label),
              const SizedBox(width: 5),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String code, String label) {
    final selectedChip = code == selected;
    return InkWell(
      onTap: () => onChanged(code),
      borderRadius: BorderRadius.circular(99),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selectedChip
              ? AppColors.homeGreen
              : (isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF3EDDF)),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selectedChip
                ? AppColors.homeGreen
                : AppColors.homeLine.withValues(alpha: isDark ? 0.2 : 0.7),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selectedChip ? Colors.white : AppColors.homeSubText(isDark),
            fontSize: 10.5,
            height: 1.2,
            fontWeight: selectedChip ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
