import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sajda_dataplus/theme/app_theme.dart';
import 'package:sajda_dataplus/widgets/home/home_cards.dart';
import 'package:sajda_dataplus/widgets/home/home_header.dart';
import 'package:sajda_dataplus/widgets/home/home_models.dart';
import 'package:sajda_dataplus/widgets/home/premium_bottom_nav.dart';
import 'package:sajda_dataplus/widgets/home/prayer_hero_card.dart';

void main() {
  testWidgets('premium home cards fit a narrow phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    var notifications = 0;
    var prayerTimes = 0;
    var location = 0;
    var quickAccess = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 20, bottom: 40),
              child: Column(
                children: [
                  PremiumHomeHeader(
                    arabicName: 'الرَّحْمَٰن',
                    subtitle: 'The Most Compassionate • Ar-Rahman',
                    unread: 3,
                    onNotifications: () => notifications++,
                    onPrayerTimes: () => prayerTimes++,
                  ),
                  const SizedBox(height: 16),
                  PrayerHeroCard(
                    data: const HomePrayerViewData(
                      heroLabel: 'CURRENT PRAYER',
                      prayerName: 'Fajr',
                      prayerTime: '5:12 AM',
                      waiting: false,
                      progress: 0.42,
                      countdown: 'Ends in 1h 12m',
                      nextLine: 'Next: Dhuhr • 12:15 PM',
                    ),
                    hijriDate: '15 Rabi al-Awwal 1447',
                    gregorianDate: 'Monday, 6 October 2026',
                    cityLabel: 'Lahore',
                    onLocationTap: () => location++,
                    onPrayerTimes: () => prayerTimes++,
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SizedBox(
                      height: 132,
                      child: QuickAccessCard(
                        title: 'Al-Quran',
                        subtitle: 'Read the Holy Quran',
                        icon: Icons.menu_book_rounded,
                        accent: AppColors.homeQuranInk,
                        background: AppColors.homeMint,
                        backgroundStrong: AppColors.homeMintStrong,
                        onTap: () => quickAccess++,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: PremiumAyahCard(
                      title: 'Ayah of the Day',
                      arabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                      translation: 'In the name of Allah, the Most Gracious.',
                      contentLang: 'en',
                      onLanguageChanged: (_) {},
                      surahName: 'الفاتحة',
                      verseRef: '1:1',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Fajr'), findsOneWidget);
    expect(find.text('Al-Quran'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.tap(
      find.descendant(
        of: find.byType(PremiumHomeHeader),
        matching: find.byIcon(Icons.schedule_rounded),
      ),
    );
    await tester.tap(find.text('Al-Quran'));
    await tester.pumpAndSettle();
    expect(notifications, 1);
    expect(prayerTimes, 1);
    expect(quickAccess, 1);
  });

  testWidgets('premium bottom nav selects every tab without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: PremiumBottomNav(
                selectedIndex: selected,
                labels: const [
                  'Home',
                  'Radio',
                  'Streak',
                  'Tasbeeh',
                  'Settings',
                ],
                onSelected: (index) => selected = index,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final label in ['Home', 'Radio', 'Streak', 'Tasbeeh', 'Settings']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(selected, 4);
  });

  testWidgets('bottom nav keeps every icon and label inside the bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: PremiumBottomNav(
              selectedIndex: 2,
              labels: const ['Home', 'Radio', 'Streak', 'Tasbeeh', 'Settings'],
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final barRect = tester.getRect(find.byType(PremiumBottomNav));
    // The whole nav bar plus streak button and selected pill must stay
    // within its own bounds — this is the regression made the icons stick
    // out of the top of the bar.
    expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);
    final fire = tester.getRect(
      find.byIcon(Icons.local_fire_department_rounded),
    );
    expect(fire.top, greaterThanOrEqualTo(barRect.top + 1));
    expect(fire.bottom, lessThanOrEqualTo(barRect.bottom));
    expect(barRect.height, 80);
    for (final label in ['Home', 'Radio', 'Streak', 'Tasbeeh', 'Settings']) {
      expect(
        tester.getRect(find.text(label)).bottom,
        lessThanOrEqualTo(barRect.bottom),
      );
    }
  });

  testWidgets('quick access renders as one row of four taps on a phone', (
    tester,
  ) async {
    await _pumpQuickAccessRow(tester, width: 360, dpr: 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final title in _qaTitles) {
      expect(find.text(title), findsOneWidget);
    }
    // Verify all titles sit on the same horizontal band (one row).
    final bottoms = _qaTitles
        .map((t) => tester.getRect(find.text(t)).bottom)
        .toList();
    expect(bottoms.toSet().length, 1);
  });

  testWidgets(
    'quick access falls back to a horizontal scroll row on narrow screens',
    (tester) async {
      await _pumpQuickAccessRow(tester, width: 190, dpr: 2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Every title must still be reachable (scrollable), never overflow.
      expect(find.byType(QuickAccessRow), findsOneWidget);
      final scrollable = find.descendant(
        of: find.byType(QuickAccessRow),
        matching: find.byType(Scrollable),
      );
      expect(scrollable, findsOneWidget);
      expect(find.text(_qaTitles.first), findsOneWidget);
    },
  );
}

const _qaTitles = ['Al-Quran', 'Prayer Times', 'Azkar', 'Qibla'];

Future<void> _pumpQuickAccessRow(
  WidgetTester tester, {
  required double width,
  required double dpr,
}) async {
  tester.view.physicalSize = Size(width * dpr, 1200);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: QuickAccessRow(items: _qaDemoItems()),
        ),
      ),
    ),
  );
}

List<QuickAccessItem> _qaDemoItems() {
  return [
    for (final title in _qaTitles)
      QuickAccessItem(
        title: title,
        subtitle: 'subtitle of $title',
        icon: Icons.home_rounded,
        accent: AppColors.homeQuranInk,
        background: AppColors.homeMint,
        backgroundStrong: AppColors.homeMintStrong,
        onTap: () {},
      ),
  ];
}
