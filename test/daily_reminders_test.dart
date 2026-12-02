import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/data/daily_reminders.dart';

void main() {
  group('daily zikr and du\'a rotation', () {
    test('rotation is stable for a given day', () {
      final day = DateTime(2026, 10, 19);
      expect(reminderForDay(day).id, reminderForDay(day).id);
      expect(reminderForDay(DateTime(2026, 1, 1)).id, 'subhanallah');
    });

    test('every entry has complete content', () {
      for (final r in dailyReminders) {
        expect(r.id, isNotEmpty);
        expect(r.arabic, isNotEmpty);
        expect(r.transliteration, isNotEmpty);
        expect(r.translationEn, isNotEmpty);
        expect(r.translationUr, isNotEmpty);
        expect(r.source, isNotEmpty);
        expect(r.titleEn, isNotEmpty);
        expect(r.titleUr, isNotEmpty);
      }
      expect(dailyReminders.map((r) => r.id).toSet(), hasLength(13));
    });

    test('category filters only return the requested kind', () {
      for (var i = 0; i < 40; i++) {
        final day = DateTime(2026, 1, 1).add(Duration(days: i));
        expect(reminderForDay(day, category: 'zikr').kind, ReminderKind.zikr);
        expect(reminderForDay(day, category: 'dua').kind, ReminderKind.dua);
      }
    });

    test('cycle covers both categories and wraps by day of year', () {
      // Default (undisclosed) pool: the 12 shared reminders.
      final zikr = <String>{};
      final dua = <String>{};
      for (var i = 0; i < 12; i++) {
        final reminder = reminderForDay(DateTime(2026, 1, 1 + i));
        if (reminder.kind == ReminderKind.zikr) {
          zikr.add(reminder.id);
        } else {
          dua.add(reminder.id);
        }
      }
      expect(zikr, hasLength(7));
      expect(dua, hasLength(5));
      expect(
        reminderForDay(DateTime(2026, 1, 13)).id,
        reminderForDay(DateTime(2026, 1, 1)).id,
      );

      // The female pool adds the female-only reminder.
      final femaleZikr = <String>{};
      final femaleDua = <String>{};
      for (var i = 0; i < 13; i++) {
        final r = reminderForDay(DateTime(2026, 1, 1 + i), gender: 'female');
        if (r.kind == ReminderKind.zikr) {
          femaleZikr.add(r.id);
        } else {
          femaleDua.add(r.id);
        }
      }
      expect(femaleZikr, hasLength(7));
      expect(femaleDua, hasLength(6));
      expect(
        reminderForDay(DateTime(2026, 1, 14), gender: 'female').id,
        reminderForDay(DateTime(2026, 1, 1), gender: 'female').id,
      );
    });
  });

  group('gender-based content filtering', () {
    test('female-specific content only reaches users who chose female', () {
      const femaleOnly = 'zakariya_dua';
      final female = dailyReminders.firstWhere((r) => r.id == femaleOnly);
      expect(female.audience, ReminderAudience.female);
      expect(female.appliesTo('female'), isTrue);
      expect(female.appliesTo('male'), isFalse);
      // Conservative: an undisclosed gender never receives it either.
      expect(female.appliesTo('undisclosed'), isFalse);
    });

    test('male and undisclosed users never see the female-only reminder', () {
      for (var i = 0; i < 130; i++) {
        final day = DateTime(2026, 1, 1).add(Duration(days: i));
        expect(reminderForDay(day, gender: 'male').id, isNot('zakariya_dua'));
        expect(
          reminderForDay(day, gender: 'undisclosed').id,
          isNot('zakariya_dua'),
        );
      }
    });

    test('female users do receive the female-only reminder', () {
      // Day-of-year 12 → index 12 in the 13-item female pool.
      expect(
        reminderForDay(DateTime(2026, 1, 13), gender: 'female').id,
        'zakariya_dua',
      );
      final seen = <String>{};
      for (var i = 0; i < 13; i++) {
        seen.add(
          reminderForDay(DateTime(2026, 1, 1 + i), gender: 'female').id,
        );
      }
      expect(seen, hasLength(13));
    });

    test('filtering never returns an empty/invalid pick', () {
      for (final gender in const ['female', 'male', 'undisclosed']) {
        for (final category in const ['all', 'zikr', 'dua']) {
          for (var i = 0; i < 30; i++) {
            final day = DateTime(2026, 1, 1).add(Duration(days: i));
            final r = reminderForDay(
              day,
              category: category,
              gender: gender,
            );
            expect(r.id, isNotEmpty);
            expect(r.appliesTo(gender), isTrue);
            if (category != 'all') {
              expect(
                r.kind,
                category == 'zikr' ? ReminderKind.zikr : ReminderKind.dua,
              );
            }
          }
        }
      }
    });
  });
}
