import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class HomeBackdrop extends StatelessWidget {
  final bool isDark;

  const HomeBackdrop({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppColors.homePage(isDark)),
          Positioned(
            top: -130,
            right: -95,
            child: Container(
              width: 310,
              height: 310,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.homeGold.withValues(alpha: isDark ? 0.07 : 0.16),
                    AppColors.homeGold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -110,
            child: Container(
              width: 330,
              height: 330,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.homeGreen.withValues(alpha: isDark ? 0.08 : 0.07),
                    AppColors.homeGreen.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: HomeSkylinePainter(isDark: isDark)),
          ),
          Positioned(
            top: 22,
            right: -10,
            width: 78,
            child: Opacity(
              opacity: isDark ? 0.18 : 0.55,
              child: Image.asset(
                'assets/ui/decorations/leaves_header_right.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Positioned(
            left: -10,
            bottom: 36,
            width: 120,
            child: Opacity(
              opacity: isDark ? 0.16 : 0.42,
              child: Image.asset(
                'assets/ui/decorations/leaves_bottom_left.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Positioned(
            right: -6,
            bottom: 30,
            width: 94,
            child: Opacity(
              opacity: isDark ? 0.16 : 0.42,
              child: Image.asset(
                'assets/ui/decorations/leaves_bottom_right.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HomeSkylinePainter extends CustomPainter {
  final bool isDark;

  const HomeSkylinePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? Colors.white : AppColors.homeGreen).withValues(
        alpha: isDark ? 0.035 : 0.045,
      )
      ..style = PaintingStyle.fill;
    final baseY = size.height * 0.235;
    final startX = size.width * 0.48;

    _dome(canvas, startX + 36, baseY, 25, paint);
    _dome(canvas, startX + 120, baseY - 4, 44, paint);
    _dome(canvas, startX + 210, baseY + 2, 30, paint);
    _dome(canvas, startX + 282, baseY, 20, paint);
    _minaret(canvas, startX + 82, baseY, 54, paint);
    _minaret(canvas, startX + 242, baseY, 44, paint);
    _minaret(canvas, startX + 320, baseY, 36, paint);
  }

  void _dome(
    Canvas canvas,
    double x,
    double baseY,
    double radius,
    Paint paint,
  ) {
    final domeBase = baseY - radius * 0.55;
    canvas.drawRect(
      Rect.fromLTWH(x - radius, domeBase, radius * 2, radius * 0.55),
      paint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(x, domeBase), radius: radius),
      math.pi,
      math.pi,
      true,
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(x - 1, baseY - radius * 1.72, 2, radius * 0.22),
      paint,
    );
  }

  void _minaret(
    Canvas canvas,
    double x,
    double baseY,
    double height,
    Paint paint,
  ) {
    canvas.drawRect(Rect.fromLTWH(x - 2.5, baseY - height, 5, height), paint);
    canvas.drawCircle(Offset(x, baseY - height), 4.2, paint);
    canvas.drawRect(
      Rect.fromLTWH(x - 4.5, baseY - height * 0.52, 9, 2.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant HomeSkylinePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class HomePatternPainter extends CustomPainter {
  final Color color;
  final double opacity;

  const HomePatternPainter({required this.color, this.opacity = 0.055});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 58.0;
    for (double x = -step; x < size.width + step; x += step) {
      for (double y = -step; y < size.height + step; y += step) {
        final center = Offset(x, y);
        final path = Path();
        for (var index = 0; index < 8; index++) {
          final angle = index * math.pi / 4;
          final radius = index.isEven ? step * 0.38 : step * 0.18;
          final point = Offset(
            center.dx + radius * math.cos(angle),
            center.dy + radius * math.sin(angle),
          );
          if (index == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant HomePatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
}

class HomeSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const HomeSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 4,
          height: 25,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.homeGold, Color(0xFFE8D49C)],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.homeText(isDark),
                  fontFamily: 'serif',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  height: 1.1,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.homeSubText(isDark),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class HomeTextLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const HomeTextLink({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? AppColors.primary : AppColors.homeGreen;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, color: color, size: 17),
            ],
          ),
        ),
      ),
    );
  }
}
