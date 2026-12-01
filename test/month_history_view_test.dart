import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:sajda_dataplus/models/streak_v2.dart';
import 'package:sajda_dataplus/screens/solo_history_screen.dart';
import 'package:sajda_dataplus/services/streak_clock.dart';
import 'package:sajda_dataplus/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => StreakClock.setTimezone('Asia/Karachi'));

  String keyOf(int year, int month, int day) =>
      '$year-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  Future<void> pumpView(
    WidgetTester tester, {
    required Future<HistoryData> Function(int year, int month) fetch,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<AppState>(
          create: (_) => AppState(),
          child: Scaffold(
            body: SingleChildScrollView(
              child: MonthHistoryView(title: 'History', fetch: fetch),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// MonthHistoryView runs a 60s rollover Timer — unmount before the test
  /// ends so the framework doesn't report a pending timer.
  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  group('MonthHistoryView', () {
    testWidgets('renders a complete day whose `day` field is missing (B4)',
        (tester) async {
      final now = DateTime.now();
      await pumpView(
        tester,
        fetch: (y, m) async => HistoryData(
          year: y,
          month: m,
          calendar: [
            // Valid dateKey, no `day` — the cell must still resolve.
            MonthDay.fromJson({
              'dateKey': keyOf(now.year, now.month, 17),
              'state': 'complete',
              'completedCount': 5,
            }),
          ],
        ),
      );

      final cell = find.descendant(
        of: find.byType(MonthHistoryView),
        matching: find.text('17'),
      );
      expect(cell, findsOneWidget);
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(of: cell, matching: find.byType(Tooltip)),
      );
      expect(
        tooltip.message,
        '5/5',
        reason: 'the day must render as complete, not as an empty none cell',
      );
      await unmount(tester);
    });

    testWidgets('does not page into future months (B5)', (tester) async {
      await pumpView(
        tester,
        fetch: (y, m) async => HistoryData(
          year: y,
          month: m,
          calendar: const [],
        ),
      );

      final next = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_right_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(next.onPressed, isNull, reason: 'current month is the limit');

      final prev = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_left_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(prev.onPressed, isNotNull);
      await unmount(tester);
    });

    testWidgets('tapping the title jumps back to the current month (B5)',
        (tester) async {
      final now = DateTime.now();
      final requested = <(int, int)>[];
      await pumpView(
        tester,
        fetch: (y, m) async {
          requested.add((y, m));
          return HistoryData(
            year: y,
            month: m,
            calendar: const [],
          );
        },
      );
      expect(requested.single, (now.year, now.month));

      // Page back one month.
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      expect(requested.last.$1 * 12 + requested.last.$2,
          now.year * 12 + now.month - 1);

      // The title becomes a "jump to today" affordance while off-month.
      final jump = tester.widget<TextButton>(
        find.ancestor(of: find.byIcon(Icons.calendar_today_rounded),
            matching: find.byType(TextButton)),
      );
      expect(jump.onPressed, isNotNull);

      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      expect(requested.last, (now.year, now.month));
      await unmount(tester);
    });
  });
}
