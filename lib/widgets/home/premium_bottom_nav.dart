import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class PremiumBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<String> labels;

  const PremiumBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SizedBox(
        height: 86,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 68,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.homePaper,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : AppColors.homeLine,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.45 : 0.09,
                      ),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Row(
                children: [
                  _item(
                    0,
                    Icons.home_outlined,
                    Icons.home_rounded,
                    isDark: isDark,
                  ),
                  _item(
                    1,
                    Icons.podcasts_outlined,
                    Icons.podcasts_rounded,
                    isDark: isDark,
                  ),
                  _streakItem(isDark: isDark),
                  _item(
                    3,
                    Icons.blur_circular_rounded,
                    Icons.blur_on_rounded,
                    isDark: isDark,
                  ),
                  _item(
                    4,
                    Icons.settings_outlined,
                    Icons.settings_rounded,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    int index,
    IconData icon,
    IconData selectedIcon, {
    required bool isDark,
  }) {
    final selected = selectedIndex == index;
    final color = selected
        ? (isDark ? AppColors.primary : AppColors.homeGreen)
        : AppColors.homeSubText(isDark);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: labels[index],
        child: InkWell(
          onTap: () => onSelected(index),
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(
                top: 14,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: selected ? 46 : 40,
                    height: 31,
                    decoration: BoxDecoration(
                      color: selected
                          ? (isDark
                                ? AppColors.primary.withValues(alpha: 0.18)
                                : AppColors.homeMintStrong)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Icon(
                      selected ? selectedIcon : icon,
                      color: color,
                      size: 21,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 9,
                child: Text(
                  labels[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _streakItem({required bool isDark}) {
    final selected = selectedIndex == 2;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: labels[2],
        child: InkWell(
          onTap: () => onSelected(2),
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.homeGreen, AppColors.homeGreenDeep],
                      ),
                      border: Border.all(
                        color: AppColors.homeGold.withValues(
                          alpha: selected ? 1 : 0.65,
                        ),
                        width: selected ? 2 : 1.3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.homeGreen.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.local_fire_department_rounded,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 9,
                child: Text(
                  labels[2],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected
                        ? (isDark ? AppColors.primary : AppColors.homeGreen)
                        : AppColors.homeSubText(isDark),
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
