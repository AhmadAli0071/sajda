import 'package:flutter_test/flutter_test.dart';
import 'package:sajda_dataplus/services/local_prayer_times_service.dart';

/// F3: on-device prayer time calculation must produce sane, timezone-correct
/// wall-clock strings without touching the network.
void main() {
  // Karachi, Pakistan — University of Islamic Sciences (method 1), Hanafi (school 1).
  const lat = 24.8607;
  const lng = 67.0011;
  final date = DateTime(2026, 10, 19);

  (int, int) hm(String time) {
    final parts = time.split(':');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  group('LocalPrayerTimesService.calculate', () {
    test('returns all six prayers with clean HH:mm for Asia/Karachi', () {
      final result = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Karachi',
        date: date,
        method: 1,
        school: 1,
      );

      expect(result, isNotNull);
      expect(result!.prayers.map((p) => p.name).toList(), [
        'Fajr',
        'Sunrise',
        'Dhuhr',
        'Asr',
        'Maghrib',
        'Isha',
      ]);
      for (final p in result.prayers) {
        expect(
          p.time,
          matches(RegExp(r'^([01]\d|2[0-3]):[0-5]\d$')),
          reason: '${p.name} time must be clean HH:mm, got ${p.time}',
        );
      }
      expect(result.date, '2026-10-19');
      expect(result.hijri.full, isNotEmpty);
    });

    test('Karachi times are in plausible ranges and ordered', () {
      final result = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Karachi',
        date: date,
        method: 1,
        school: 1,
      )!;

      final fajr = hm(result.prayers[0].time);
      final sunrise = hm(result.prayers[1].time);
      final dhuhr = hm(result.prayers[2].time);
      final asr = hm(result.prayers[3].time);
      final maghrib = hm(result.prayers[4].time);
      final isha = hm(result.prayers[5].time);

      int toMin((int, int) t) => t.$1 * 60 + t.$2;
      // Mid-October in Karachi: Fajr before dawn, Dhuhr ~12:20-12:40,
      // Isha roughly 19:30-20:00 — generous windows around those anchors.
      expect(toMin(fajr), inInclusiveRange(4 * 60, 6 * 60));
      expect(toMin(sunrise), inInclusiveRange(5 * 60 + 30, 7 * 60));
      expect(toMin(dhuhr), inInclusiveRange(12 * 60, 13 * 60));
      expect(toMin(asr), inInclusiveRange(15 * 60, 16 * 60 + 30));
      expect(toMin(maghrib), inInclusiveRange(17 * 60 + 30, 18 * 60 + 30));
      expect(toMin(isha), inInclusiveRange(19 * 60, 20 * 60 + 30));

      // Strict ordering through the day.
      expect(toMin(fajr), lessThan(toMin(sunrise)));
      expect(toMin(sunrise), lessThan(toMin(dhuhr)));
      expect(toMin(dhuhr), lessThan(toMin(asr)));
      expect(toMin(asr), lessThan(toMin(maghrib)));
      expect(toMin(maghrib), lessThan(toMin(isha)));
    });

    test('Hanafi Asr is later than Shafi Asr (school 1 vs 0)', () {
      final hanafi = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Karachi',
        date: date,
        method: 1,
        school: 1,
      )!.prayers[3].time;
      final shafi = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Karachi',
        date: date,
        method: 1,
        school: 0,
      )!.prayers[3].time;
      expect(hanafi.compareTo(shafi), greaterThan(0));
    });

    test('same coordinates expressed in Tokyo shift by exactly +4h', () {
      // Karachi is UTC+5, Tokyo UTC+9 → identical absolute events render
      // 4 hours later on Tokyo's wall clock (offset plumbing works).
      final karachi = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Karachi',
        date: date,
        method: 1,
        school: 1,
      )!;
      final tokyo = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Asia/Tokyo',
        date: date,
        method: 1,
        school: 1,
      )!;

      for (var i = 0; i < karachi.prayers.length; i++) {
        final k = hm(karachi.prayers[i].time);
        final t = hm(tokyo.prayers[i].time);
        final kMin = k.$1 * 60 + k.$2;
        var tMin = t.$1 * 60 + t.$2;
        // Normalize the next-day wrap (e.g. Isha 19:45 -> 23:45 is same day;
        // a time past midnight rolls into the next day = +24h before shift).
        if (tMin < kMin) tMin += 24 * 60;
        expect(
          tMin - kMin,
          4 * 60,
          reason: '${karachi.prayers[i].name} must shift +4h in Tokyo',
        );
      }
    });

    test('zero coordinates return null (caller falls back to API)', () {
      expect(
        LocalPrayerTimesService.calculate(
          lat: 0,
          lng: 0,
          timezone: 'Asia/Karachi',
          date: date,
          method: 1,
          school: 1,
        ),
        isNull,
      );
    });

    test('unknown timezone falls back to device offset without throwing', () {
      final result = LocalPrayerTimesService.calculate(
        lat: lat,
        lng: lng,
        timezone: 'Not/A_Zone',
        date: date,
        method: 1,
        school: 1,
      );
      expect(result, isNotNull);
      expect(result!.prayers, hasLength(6));
    });

    test('every Settings method id maps to a valid calculation', () {
      for (final method in [0, 1, 2, 3, 4, 5, 8, 13, 15]) {
        final result = LocalPrayerTimesService.calculate(
          lat: lat,
          lng: lng,
          timezone: 'Asia/Karachi',
          date: date,
          method: method,
          school: 1,
        );
        expect(result, isNotNull, reason: 'method $method must calculate');
        expect(result!.prayers, hasLength(6));
      }
    });

    test(
      'unsupported method id returns null instead of silently using MWL',
      () {
        expect(
          LocalPrayerTimesService.calculate(
            lat: lat,
            lng: lng,
            timezone: 'Asia/Karachi',
            date: date,
            method: 99,
            school: 1,
          ),
          isNull,
          reason: 'callers must fall back to the network for unmapped ids',
        );
      },
    );
  });

  group('Fiqh-e-Jafria (AlAdhan method 0) local calculation', () {
    // Verified against the live AlAdhan API for these exact inputs
    // (api.aladhan.com/v1/timings/02-11-2026?latitude=33.6399&longitude=72.8885
    //  &timezone=Asia/Karachi&method=0&school=0 -> Fajr 05:13, Sunrise 06:28,
    //  Dhuhr 11:52, Asr 14:54 [school 0], Maghrib 17:31, Isha 18:21).
    // Method 0 = "Shia Ithna-Ashari, Leva Institute, Qum"
    // (Fajr 16°, Isha 14°, Maghrib 4°, Midnight Jafari).
    const isbLat = 33.6399;
    const isbLng = 72.8885;
    final isbDate = DateTime(2026, 11, 2);

    int toMin(String hhmm) {
      final parts = hhmm.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    void expectWithin(String actual, String expected, {int minutes = 1}) {
      expect(
        (toMin(actual) - toMin(expected)).abs(),
        lessThanOrEqualTo(minutes),
        reason: 'got $actual, expected ≈$expected',
      );
    }

    test('matches the live AlAdhan Jafari timings for Islamabad', () {
      final result = LocalPrayerTimesService.calculate(
        lat: isbLat,
        lng: isbLng,
        timezone: 'Asia/Karachi',
        date: isbDate,
        method: 0,
        school: 0,
      )!;

      // The adhan package rounds some sub-minute values; allow ≤1 min
      // (Asr: package 14:53 vs API 14:54).
      expectWithin(result.prayers[0].time, '05:13'); // Fajr
      expectWithin(result.prayers[1].time, '06:28'); // Sunrise
      expectWithin(result.prayers[2].time, '11:52'); // Dhuhr
      expectWithin(result.prayers[3].time, '14:54'); // Asr (standard)
      expectWithin(result.prayers[4].time, '17:31'); // Maghrib
      expectWithin(result.prayers[5].time, '18:21'); // Isha
    });

    test(
      'Jafari angles differ from MWL the way Fajr16/Isha14/Maghrib4 imply',
      () {
        final jafari = LocalPrayerTimesService.calculate(
          lat: isbLat,
          lng: isbLng,
          timezone: 'Asia/Karachi',
          date: isbDate,
          method: 0,
          school: 0,
        )!;
        final mwl = LocalPrayerTimesService.calculate(
          lat: isbLat,
          lng: isbLng,
          timezone: 'Asia/Karachi',
          date: isbDate,
          method: 3,
          school: 0,
        )!;

        // Direction semantics (observed on the live AlAdhan API, method 0 vs 3):
        // - Fajr 16° sits shallower than MWL's 18° dip → LATER Fajr.
        // - Isha 14° is shallower than MWL's 17° → EARLIER Isha.
        // - Jafari Maghrib waits until the sun is 4° below the horizon
        //   AFTER sunset; MWL's Maghrib is the sunset instant itself,
        //   so Jafari Maghrib is LATER (17:31 vs ≈17:16 that evening).
        expect(
          toMin(jafari.prayers[0].time),
          greaterThan(toMin(mwl.prayers[0].time)),
        );
        expect(
          toMin(jafari.prayers[4].time),
          greaterThan(toMin(mwl.prayers[4].time)),
        );
        expect(
          toMin(jafari.prayers[5].time),
          lessThan(toMin(mwl.prayers[5].time)),
        );
        // Sunrise/Dhuhr are independent of the method angles (≤1 min
        // rounding drift between presets is tolerated).
        expectWithin(jafari.prayers[1].time, mwl.prayers[1].time);
        expectWithin(jafari.prayers[2].time, mwl.prayers[2].time);
      },
    );

    test('school 1 (Hanafi) still nudges Asr later under Jafari', () {
      final standard = toMin(
        LocalPrayerTimesService.calculate(
          lat: isbLat,
          lng: isbLng,
          timezone: 'Asia/Karachi',
          date: isbDate,
          method: 0,
          school: 0,
        )!.prayers[3].time,
      );
      final hanafi = toMin(
        LocalPrayerTimesService.calculate(
          lat: isbLat,
          lng: isbLng,
          timezone: 'Asia/Karachi',
          date: isbDate,
          method: 0,
          school: 1,
        )!.prayers[3].time,
      );
      expect(hanafi, greaterThan(standard));
    });
  });
}
