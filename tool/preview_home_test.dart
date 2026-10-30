import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sajda_dataplus/state/app_state.dart';
import 'package:sajda_dataplus/state/streak_state.dart';
import 'package:sajda_dataplus/theme/app_theme.dart';
import 'package:sajda_dataplus/widgets/home/home_cards.dart';
import 'package:sajda_dataplus/widgets/home/home_chrome.dart';
import 'package:sajda_dataplus/widgets/home/home_header.dart';
import 'package:sajda_dataplus/widgets/home/home_models.dart';
import 'package:sajda_dataplus/widgets/home/premium_bottom_nav.dart';
import 'package:sajda_dataplus/widgets/home/prayer_hero_card.dart';

void main() {
  testWidgets('render premium home preview', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final app = AppState();
    final streak = StreakState();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: app),
          ChangeNotifierProvider<StreakState>.value(value: streak),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: RepaintBoundary(
            key: const Key('preview'),
            child: Scaffold(
              backgroundColor: AppColors.homePage(false),
              bottomNavigationBar: SafeArea(
                minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: PremiumBottomNav(
                  selectedIndex: 0,
                  labels: const [
                    'Home',
                    'Radio',
                    'Streak',
                    'Tasbeeh',
                    'Settings',
                  ],
                  onSelected: (_) {},
                ),
              ),
              body: Stack(
                children: [
                  const Positioned.fill(
                    child: HomeBackdrop(isDark: false),
                  ),
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        PremiumHomeHeader(
                          arabicName: 'الرَّحْمَٰن',
                          subtitle: 'The Most Compassionate • Ar-Rahman',
                          cityLabel: 'Lahore, Pakistan',
                          unread: 2,
                          onNotifications: () {},
                          onPrayerTimes: () {},
                          onLocationTap: () {},
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: PrayerHeroCard(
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
                            onLocationTap: () {},
                            onPrayerTimes: () {},
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: StreakSummaryCard(),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                          child: HomeSectionHeader(
                            title: 'Quick Access',
                            trailing: HomeTextLink(
                              label: 'View All Features',
                              onTap: () {},
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: GridView.count(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            childAspectRatio: 178 / 167,
                            children: [
                              QuickAccessCard(
                                title: 'Al-Quran',
                                subtitle: 'Read the Holy Quran',
                                icon: Icons.menu_book_rounded,
                                accent: AppColors.homeQuranInk,
                                background: AppColors.homeMint,
                                backgroundStrong: AppColors.homeMintStrong,
                                onTap: () {},
                              ),
                              QuickAccessCard(
                                title: 'Prayer Times',
                                subtitle: 'Timings & Qibla',
                                icon: Icons.schedule_rounded,
                                accent: AppColors.homePrayerInk,
                                background: AppColors.homeBlue,
                                backgroundStrong: AppColors.homeBlueStrong,
                                onTap: () {},
                              ),
                              QuickAccessCard(
                                title: 'Azkar',
                                subtitle: 'Morning & Evening Azkar',
                                icon: Icons.volunteer_activism_rounded,
                                accent: AppColors.homeAzkarInk,
                                background: AppColors.homeLavender,
                                backgroundStrong: AppColors.homeLavenderStrong,
                                onTap: () {},
                              ),
                              QuickAccessCard(
                                title: 'Qibla',
                                subtitle: 'Direction of Kaaba',
                                icon: Icons.explore_rounded,
                                accent: AppColors.homeQiblaInk,
                                background: AppColors.homePeach,
                                backgroundStrong: AppColors.homePeachStrong,
                                onTap: () {},
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                          child: PremiumAyahCard(
                            title: 'Ayah of the Day',
                            arabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                            translation:
                                'In the name of Allah, the Most Compassionate, the Most Merciful.',
                            contentLang: 'en',
                            onLanguageChanged: (_) {},
                            reference: 'Al-Fatihah • 1:1',
                            readMoreLabel: 'Read More',
                            onReadMore: () {},
                          ),
                        ),
                        const SizedBox(height: 30),
                      ],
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

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('preview')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(
      'design_reference/home_render_preview.png',
    ).writeAsBytesSync(data!.buffer.asUint8List());
  });
}
