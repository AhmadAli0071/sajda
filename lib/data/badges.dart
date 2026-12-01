import 'package:flutter/material.dart';

import '../services/sajda_stats_service.dart';

/// A collectible achievement. Unlock rules read only on-device stats, so
/// badge status works offline and needs no backend changes.
///
/// Every badge is a simple threshold on one stat: [value] reads that stat,
/// [target] is the amount needed. Keeping both lets [progress] (and therefore
/// the "Next: …" hero) rank locked badges by how close they actually are
/// instead of by list order.
class SajdaBadge {
  final String id;
  final String titleEn;
  final String titleUr;
  final String descriptionEn;
  final String descriptionUr;
  final IconData icon;
  final Color color;

  /// The stat this badge counts (e.g. total prayers logged).
  final double Function(SajdaStatsSnapshot stats) value;

  /// Amount of [value] required to unlock.
  final double target;

  const SajdaBadge({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.descriptionEn,
    required this.descriptionUr,
    required this.icon,
    required this.color,
    required this.value,
    required this.target,
  });

  bool isUnlocked(SajdaStatsSnapshot stats) => value(stats) >= target;

  /// 0..1 — how far along the user is toward unlocking this badge.
  double progress(SajdaStatsSnapshot stats) {
    if (target <= 0) return isUnlocked(stats) ? 1 : 0;
    final p = value(stats) / target;
    if (p <= 0) return 0;
    if (p >= 1) return 1;
    return p;
  }
}

const _gold = Color(0xFFD4A937);
const _green = Color(0xFF1B7F5C);
const _blue = Color(0xFF1F618D);
const _violet = Color(0xFF7D3C98);
const _rose = Color(0xFFC0392B);
const _teal = Color(0xFF117A65);
const _amber = Color(0xFFB9770E);

/// 18 badges spanning consistency, volume, and the app's other tools.
const List<SajdaBadge> sajdaBadges = [
  SajdaBadge(
    id: 'first_prayer',
    titleEn: 'First Step',
    titleUr: 'پہلا قدم',
    descriptionEn: 'Log your first prayer.',
    descriptionUr: 'اپنی پہلی نماز مکمل کریں۔',
    icon: Icons.directions_walk_rounded,
    color: _green,
    value: _totalPrayers,
    target: 1,
  ),
  SajdaBadge(
    id: 'first_complete_day',
    titleEn: 'A Perfect Day',
    titleUr: 'ایک مکمل دن',
    descriptionEn: 'Complete all five prayers in one day.',
    descriptionUr: 'ایک دن میں پانچوں نمازیں مکمل کریں۔',
    icon: Icons.check_circle_rounded,
    color: _green,
    value: _completeDays,
    target: 1,
  ),
  SajdaBadge(
    id: 'streak_3',
    titleEn: 'Three in a Row',
    titleUr: 'تین روزہ سلسلہ',
    descriptionEn: 'Reach a 3-day streak.',
    descriptionUr: 'تین دن کا سلسلہ بنائیں۔',
    icon: Icons.local_fire_department_rounded,
    color: _amber,
    value: _bestStreak,
    target: 3,
  ),
  SajdaBadge(
    id: 'streak_7',
    titleEn: 'Week of Light',
    titleUr: 'روشن ہفتہ',
    descriptionEn: 'Reach a 7-day streak.',
    descriptionUr: 'سات دن کا سلسلہ بنائیں۔',
    icon: Icons.auto_awesome_rounded,
    color: _gold,
    value: _bestStreak,
    target: 7,
  ),
  SajdaBadge(
    id: 'streak_30',
    titleEn: 'Month of Deen',
    titleUr: 'ایمان کا مہینہ',
    descriptionEn: 'Reach a 30-day streak.',
    descriptionUr: 'تیس دن کا سلسلہ بنائیں۔',
    icon: Icons.workspace_premium_rounded,
    color: _gold,
    value: _bestStreak,
    target: 30,
  ),
  SajdaBadge(
    id: 'streak_100',
    titleEn: 'Century of Sajda',
    titleUr: 'سو دن کا سجدہ',
    descriptionEn: 'Reach a 100-day streak.',
    descriptionUr: 'سو دن کا سلسلہ بنائیں۔',
    icon: Icons.military_tech_rounded,
    color: _violet,
    value: _bestStreak,
    target: 100,
  ),
  SajdaBadge(
    id: 'streak_365',
    titleEn: 'Year with Allah',
    titleUr: 'اللہ کے ساتھ ایک سال',
    descriptionEn: 'Reach a 365-day streak.',
    descriptionUr: 'ایک سال کا سلسلہ بنائیں۔',
    icon: Icons.emoji_events_rounded,
    color: _gold,
    value: _bestStreak,
    target: 365,
  ),
  SajdaBadge(
    id: 'prayers_50',
    titleEn: 'Fifty Prayers',
    titleUr: 'پچاس نمازیں',
    descriptionEn: 'Log 50 prayers.',
    descriptionUr: 'پچاس نمازیں مکمل کریں۔',
    icon: Icons.filter_5_rounded,
    color: _green,
    value: _totalPrayers,
    target: 50,
  ),
  SajdaBadge(
    id: 'prayers_500',
    titleEn: 'Five Hundred',
    titleUr: 'پانچ سو',
    descriptionEn: 'Log 500 prayers.',
    descriptionUr: 'پانچ سو نمازیں مکمل کریں۔',
    icon: Icons.bolt_rounded,
    color: _blue,
    value: _totalPrayers,
    target: 500,
  ),
  SajdaBadge(
    id: 'prayers_1000',
    titleEn: 'A Thousand Prayers',
    titleUr: 'ہزار نمازیں',
    descriptionEn: 'Log 1,000 prayers.',
    descriptionUr: 'ہزار نمازیں مکمل کریں۔',
    icon: Icons.whatshot_rounded,
    color: _rose,
    value: _totalPrayers,
    target: 1000,
  ),
  SajdaBadge(
    id: 'early_bird',
    titleEn: 'Early Bird',
    titleUr: 'صبح کا پہلا پرندہ',
    descriptionEn: 'Pray Fajr 21 times.',
    descriptionUr: 'اکیس بار فجر ادا کریں۔',
    icon: Icons.wb_twilight_rounded,
    color: _amber,
    value: _fajrCount,
    target: 21,
  ),
  SajdaBadge(
    id: 'night_guard',
    titleEn: 'Night Guard',
    titleUr: 'رات کا نگہبان',
    descriptionEn: 'Pray Isha 30 times.',
    descriptionUr: 'تیس بار عشاء ادا کریں۔',
    icon: Icons.nightlight_round,
    color: _violet,
    value: _ishaCount,
    target: 30,
  ),
  SajdaBadge(
    id: 'active_30',
    titleEn: 'Thirty Active Days',
    titleUr: 'تیس فعال دن',
    descriptionEn: 'Log prayers on 30 different days.',
    descriptionUr: 'تیس مختلف دنوں میں نمازیں مکمل کریں۔',
    icon: Icons.calendar_month_rounded,
    color: _teal,
    value: _activeDays,
    target: 30,
  ),
  SajdaBadge(
    id: 'active_100',
    titleEn: 'Hundred Days Strong',
    titleUr: 'سو دن مضبوط',
    descriptionEn: 'Log prayers on 100 different days.',
    descriptionUr: 'سو مختلف دنوں میں نمازیں مکمل کریں۔',
    icon: Icons.event_available_rounded,
    color: _blue,
    value: _activeDays,
    target: 100,
  ),
  SajdaBadge(
    id: 'tasbeeh_100',
    titleEn: 'Dhikr Heart',
    titleUr: 'ذکر والا دل',
    descriptionEn: 'Finish 100 tasbeeh sets.',
    descriptionUr: 'سو تسبیح کے دور مکمل کریں۔',
    icon: Icons.circle_rounded,
    color: _teal,
    value: _tasbeehSets,
    target: 100,
  ),
  SajdaBadge(
    id: 'tasbeeh_1000',
    titleEn: 'Ocean of Dhikr',
    titleUr: 'ذکر کا سمندر',
    descriptionEn: 'Finish 1,000 tasbeeh sets.',
    descriptionUr: 'ہزار تسبیح کے دور مکمل کریں۔',
    icon: Icons.water_rounded,
    color: _blue,
    value: _tasbeehSets,
    target: 1000,
  ),
  SajdaBadge(
    id: 'quiz_50',
    titleEn: 'Knowledge Seeker',
    titleUr: 'علم کا طالب',
    descriptionEn: 'Answer 50 quiz questions correctly.',
    descriptionUr: 'پچاس کوئز سوالات کے درست جواب دیں۔',
    icon: Icons.psychology_rounded,
    color: _violet,
    value: _quizCorrect,
    target: 50,
  ),
  SajdaBadge(
    id: 'quiz_250',
    titleEn: 'Quran Scholar',
    titleUr: 'قرآن کا عالم',
    descriptionEn: 'Answer 250 quiz questions correctly.',
    descriptionUr: 'ڈھائی سو کوئز سوالات کے درست جواب دیں۔',
    icon: Icons.school_rounded,
    color: _gold,
    value: _quizCorrect,
    target: 250,
  ),
];

double _totalPrayers(SajdaStatsSnapshot s) => s.totalPrayers.toDouble();
double _completeDays(SajdaStatsSnapshot s) => s.completeDays.toDouble();
double _bestStreak(SajdaStatsSnapshot s) => s.bestStreak.toDouble();
double _fajrCount(SajdaStatsSnapshot s) => s.fajrCount.toDouble();
double _ishaCount(SajdaStatsSnapshot s) => s.ishaCount.toDouble();
double _activeDays(SajdaStatsSnapshot s) => s.activeDays.toDouble();
double _tasbeehSets(SajdaStatsSnapshot s) => s.tasbeehSets.toDouble();
double _quizCorrect(SajdaStatsSnapshot s) => s.quizCorrect.toDouble();

int unlockedBadgeCount(SajdaStatsSnapshot stats) =>
    sajdaBadges.where((b) => b.isUnlocked(stats)).length;

/// Badge closest to unlocking — used by the achievements header.
///
/// Ranks every LOCKED badge by [SajdaBadge.progress] (fraction of its
/// threshold reached) and returns the highest, so the hero shows the badge
/// the user is actually about to earn rather than whichever happens to sit
/// first in category order.
SajdaBadge? nextLockedBadge(SajdaStatsSnapshot stats) {
  SajdaBadge? best;
  var bestProgress = -1.0;
  for (final badge in sajdaBadges) {
    if (badge.isUnlocked(stats)) continue;
    final p = badge.progress(stats);
    if (p > bestProgress) {
      bestProgress = p;
      best = badge;
    }
  }
  return best;
}
