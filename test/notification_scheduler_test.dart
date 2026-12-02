import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/services/notification_scheduler.dart';

void main() {
  group('Grace Mode check-in gating', () {
    test('check-ins are scheduled only when both gates are open', () {
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: false,
          userEnabled: true,
        ),
        isTrue,
      );
      // Grace Mode suppresses the "Did you pray?" nags…
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: true,
          userEnabled: true,
        ),
        isFalse,
      );
      // …but a user who turned them off never gets them anyway.
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: false,
          userEnabled: false,
        ),
        isFalse,
      );
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: true,
          userEnabled: false,
        ),
        isFalse,
      );
    });

    test('disabling Grace Mode restores check-ins on the next schedule pass', () {
      // Enable → suppress.
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: true,
          userEnabled: true,
        ),
        isFalse,
      );
      // Disable → allowed again (same user preference, no other change).
      expect(
        NotificationScheduler.shouldScheduleCheckIns(
          graceEnabled: false,
          userEnabled: true,
        ),
        isTrue,
      );
    });
  });
}
