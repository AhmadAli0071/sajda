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
    var readMore = 0;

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
                    cityLabel: 'Lahore, Pakistan',
                    unread: 3,
                    onNotifications: () => notifications++,
                    onPrayerTimes: () => prayerTimes++,
                    onLocationTap: () => location++,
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
                      height: 178,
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
                      reference: 'Al-Fatihah \u2022 1:1',
                      readMoreLabel: 'Read More',
                      onReadMore: () => readMore++,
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
    await tester.ensureVisible(find.text('Read More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read More'));
    expect(notifications, 1);
    expect(prayerTimes, 1);
    expect(quickAccess, 1);
    expect(readMore, 1);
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
    for (final label in [
      'Home',
      'Radio',
      'Streak',
      'Tasbeeh',
      'Settings',
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(selected, 4);
  });
}
