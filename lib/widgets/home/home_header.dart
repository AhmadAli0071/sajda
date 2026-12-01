import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class PremiumHomeHeader extends StatelessWidget {
  final String arabicName;
  final String subtitle;
  final int unread;
  final VoidCallback onNotifications;
  final VoidCallback onPrayerTimes;

  const PremiumHomeHeader({
    super.key,
    required this.arabicName,
    required this.subtitle,
    required this.unread,
    required this.onNotifications,
    required this.onPrayerTimes,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          _Logo(isDark: isDark),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arabicName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.homeText(isDark),
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.homeSubText(isDark),
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _HeaderAction(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
            unread: unread,
            onTap: onNotifications,
            isDark: isDark,
          ),
          const SizedBox(width: 7),
          _HeaderAction(
            icon: Icons.schedule_rounded,
            label: 'Prayer times',
            onTap: onPrayerTimes,
            isDark: isDark,
            tinted: true,
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  final bool isDark;

  const _Logo({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.homeCard(isDark),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.homeGold.withValues(alpha: isDark ? 0.55 : 0.7),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.1),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          'assets/app_logo.png',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.homeMint,
            child: const Icon(
              Icons.mosque_rounded,
              color: AppColors.homeGreen,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final int unread;
  final VoidCallback onTap;
  final bool isDark;
  final bool tinted;

  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.isDark,
    this.unread = 0,
    this.tinted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tinted
                    ? (isDark
                          ? AppColors.homeMint.withValues(alpha: 0.12)
                          : AppColors.homeMintStrong)
                    : AppColors.homeCard(isDark),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: tinted
                      ? AppColors.homeMintStrong.withValues(
                          alpha: isDark ? 0.5 : 0.9,
                        )
                      : AppColors.homeHairline(isDark),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.05),
                    blurRadius: 9,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Icon(
                      icon,
                      color: isDark
                          ? AppColors.darkText
                          : (tinted ? AppColors.homeGreen : AppColors.homeInk),
                      size: 22,
                    ),
                  ),
                  if (unread > 0)
                    Positioned(
                      top: 1,
                      right: 1,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: AppColors.homeGold,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: AppColors.homeCard(isDark),
                            width: 1.4,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            unread > 9 ? '9+' : '$unread',
                            style: const TextStyle(
                              color: AppColors.homeGreenDeep,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
