import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/data/badges.dart';
import 'package:sajda_dataplus/services/sajda_stats_service.dart';

void main() {
  group('Sajda badges', () {
    SajdaBadge badge(String id) =>
        sajdaBadges.firstWhere((b) => b.id == id);

    test('every badge unlocks from the stats snapshot it describes', () {
      expect(sajdaBadges, hasLength(18));
      expect(badge('first_prayer').isUnlocked(const SajdaStatsSnapshot()),
          isFalse);
      expect(
        badge('first_prayer')
            .isUnlocked(const SajdaStatsSnapshot(totalPrayers: 1)),
        isTrue,
      );
      expect(
        badge('first_complete_day')
            .isUnlocked(const SajdaStatsSnapshot(completeDays: 1)),
        isTrue,
      );
      expect(
        badge('streak_3').isUnlocked(const SajdaStatsSnapshot(bestStreak: 3)),
        isTrue,
      );
      expect(
        badge('early_bird').isUnlocked(const SajdaStatsSnapshot(fajrCount: 21)),
        isTrue,
      );
      expect(
        badge('tasbeeh_1000')
            .isUnlocked(const SajdaStatsSnapshot(tasbeehSets: 1000)),
        isTrue,
      );
      expect(
        badge('quiz_250').isUnlocked(const SajdaStatsSnapshot(quizCorrect: 250)),
        isTrue,
      );
      expect(
        badge('active_100')
            .isUnlocked(const SajdaStatsSnapshot(activeDays: 100)),
        isTrue,
      );
    });

    test('every badge declares a positive target and a matching metric', () {
      for (final b in sajdaBadges) {
        expect(b.target, greaterThan(0), reason: '${b.id} needs a target');
        expect(
          b.isUnlocked(SajdaStatsSnapshot()),
          isFalse,
          reason: '${b.id} must start locked',
        );
      }
      // Each threshold must unlock exactly at the documented amount.
      expect(
        badge('prayers_50').isUnlocked(
          const SajdaStatsSnapshot(totalPrayers: 49),
        ),
        isFalse,
      );
      expect(
        badge('prayers_50').isUnlocked(
          const SajdaStatsSnapshot(totalPrayers: 50),
        ),
        isTrue,
      );
    });

    test('progress is clamped to 0..1', () {
      const empty = SajdaStatsSnapshot();
      const full = SajdaStatsSnapshot(
        totalPrayers: 5000,
        completeDays: 500,
        bestStreak: 500,
        activeDays: 500,
        tasbeehSets: 5000,
        quizCorrect: 500,
        fajrCount: 500,
        ishaCount: 500,
      );
      for (final b in sajdaBadges) {
        expect(b.progress(empty), 0, reason: b.id);
        expect(b.progress(full), 1, reason: b.id);
        final mid = b.progress(const SajdaStatsSnapshot(totalPrayers: 1));
        expect(mid, inInclusiveRange(0, 1), reason: b.id);
      }
    });

    test('unlocked count follows the list', () {
      expect(unlockedBadgeCount(const SajdaStatsSnapshot()), 0);

      const one = SajdaStatsSnapshot(totalPrayers: 1);
      expect(unlockedBadgeCount(one), 1);

      final all = SajdaStatsSnapshot(
        currentStreak: 400,
        bestStreak: 400,
        totalPrayers: 5000,
        completeDays: 400,
        activeDays: 400,
        tasbeehSets: 5000,
        quizCorrect: 500,
        quizDays: 50,
        fajrCount: 400,
        ishaCount: 400,
      );
      expect(unlockedBadgeCount(all), sajdaBadges.length);
      expect(nextLockedBadge(all), isNull);
    });

    test('next badge is the CLOSEST to unlocking, not the first locked one',
        () {
      // With nothing logged every badge sits at 0% — fall back to list order.
      expect(
        nextLockedBadge(const SajdaStatsSnapshot())?.id,
        'first_prayer',
      );

      // Regression: the hero used to show `first_prayer` (first in list)
      // while the user was one prayer away from `prayers_50`.
      const almost = SajdaStatsSnapshot(totalPrayers: 49);
      expect(
        nextLockedBadge(almost)?.id,
        'prayers_50',
        reason: '49/50 prayers is 98% done — nothing else is closer',
      );

      // Streak progress should win once it is the nearest thing to earning.
      const nearStreak = SajdaStatsSnapshot(totalPrayers: 60, bestStreak: 29);
      expect(nextLockedBadge(nearStreak)?.id, 'streak_30');
      expect(
        badge('streak_30').progress(nearStreak),
        closeTo(29 / 30, 0.001),
      );
    });
  });
}
