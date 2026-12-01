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

  // Bar layout constants. Everything (icons, labels, the streak button and
  // its selected background) lives INSIDE the bar container — nothing may
  // protrude above it.
  static const _barHeight = 80.0;
  static const _streakCircle = 52.0;
  static const _pillHeight = 32.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Container(
        height: _barHeight,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.homePaper,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isDark ? AppColors.darkSurfaceAlt : AppColors.homeLine,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.09),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            _item(0, Icons.home_outlined, Icons.home_rounded, isDark: isDark),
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
          child: _NavTile(
            isDark: isDark,
            iconArea: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 46 : 40,
                height: _pillHeight,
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
                  size: 22,
                ),
              ),
            ),
            label: labels[index],
            labelColor: color,
            labelWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
          borderRadius: BorderRadius.circular(24),
          child: _NavTile(
            isDark: isDark,
            iconArea: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: _streakCircle,
                height: _streakCircle,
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
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
            label: labels[2],
            labelColor: selected
                ? (isDark ? AppColors.primary : AppColors.homeGreen)
                : AppColors.homeSubText(isDark),
            labelWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Column layout shared by every slot: an expanding icon area and a
/// bottom-anchored label — guaranteed inside the bar with no overlap.
class _NavTile extends StatelessWidget {
  final bool isDark;
  final Widget iconArea;
  final String label;
  final Color labelColor;
  final FontWeight labelWeight;

  const _NavTile({
    required this.isDark,
    required this.iconArea,
    required this.label,
    required this.labelColor,
    required this.labelWeight,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
      child: Column(
        children: [
          Expanded(child: iconArea),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: labelColor,
              fontSize: 10,
              height: 1.15,
              fontWeight: labelWeight,
            ),
          ),
        ],
      ),
    );
  }
}
