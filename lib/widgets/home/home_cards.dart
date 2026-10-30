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
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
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
              Positioned(
                right: 50,
                bottom: -9,
                width: 160,
                child: Opacity(
                  opacity: isDark ? 0.13 : 0.32,
                  child: Image.asset(
                    'assets/ui/decorations/streak_leaves.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Row(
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
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                                height: 1,
                                letterSpacing: -0.7,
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
      width: 64,
      height: 64,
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
            color: AppColors.homeGreen.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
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
                color: accent.withValues(alpha: isDark ? 0.06 : 0.08),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -18,
                bottom: -22,
                child: Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: isDark ? 0.05 : 0.06),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: isDark ? 0.2 : 0.14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Icon(icon, color: accent, size: 21),
                      ),
                      const Spacer(),
                      Container(
                        width: 23,
                        height: 23,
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
                          size: 12,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.homeText(isDark),
                      fontFamily: 'serif',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      height: 1.12,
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
                      fontSize: 11,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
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
  final String reference;
  final String readMoreLabel;
  final VoidCallback onReadMore;

  const PremiumAyahCard({
    super.key,
    required this.title,
    required this.arabic,
    required this.translation,
    required this.contentLang,
    required this.onLanguageChanged,
    required this.reference,
    required this.readMoreLabel,
    required this.onReadMore,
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
                          width: 37,
                          height: 37,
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
                            size: 18,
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
                              fontFamily: 'serif',
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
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
                Row(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.homeGreen,
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        reference,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isDark
                              ? AppColors.homeGold
                              : const Color(0xFF8B713A),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ReadMoreButton(
                      label: readMoreLabel,
                      onTap: onReadMore,
                      isDark: isDark,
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

class _ReadMoreButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isDark;

  const _ReadMoreButton({
    required this.label,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDark ? AppColors.primary : AppColors.homeGreen;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.homeGreen.withValues(alpha: 0.14)
                : const Color(0xFFF7F2E5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, color: color, size: 15),
            ],
          ),
        ),
      ),
    );
  }
}
