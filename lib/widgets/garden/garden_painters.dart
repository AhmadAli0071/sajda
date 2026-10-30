import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/garden.dart';

/// Builds the correct environment painter for a world id.
GardenWorldPainter createGardenPainter(
  GardenSceneData data, {
  Animation<double>? animation,
  double fixedPhase = 0.38,
}) {
  switch (data.worldId) {
    case 'mountain_valley':
      return MountainValleyPainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
    case 'emerald_forest':
      return EmeraldForestPainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
    case 'garden_of_peace':
      return GardenOfPeacePainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
    case 'snow_garden':
      return SnowGardenPainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
    case 'coastal_garden':
      return CoastalGardenPainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
    case 'desert_oasis':
    default:
      return DesertOasisPainter(
        data,
        animation: animation,
        fixedPhase: fixedPhase,
      );
  }
}

/// Shared procedural scenery primitives.
///
/// Every painter is deterministic for a given [GardenSceneData] and phase so
/// the live Garden, collection thumbnails and exported PNGs stay identical.
abstract class GardenWorldPainter extends CustomPainter {
  final GardenSceneData data;
  final Animation<double>? _animation;
  final double fixedPhase;

  GardenWorldPainter(
    this.data, {
    Animation<double>? animation,
    this.fixedPhase = 0.38,
  }) : _animation = animation,
       super(repaint: animation);

  double get phase => _animation?.value ?? fixedPhase;

  int get stage => data.stage;

  bool get complete => data.complete;

  double rnd(int seed) {
    final x = math.sin(seed * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    paintScene(canvas, size);
    if (data.fireflies > 0) {
      _paintFireflies(canvas, size);
    }
    if (complete) {
      _paintCompletionSparkles(canvas, size);
    }
    canvas.restore();
  }

  void paintScene(Canvas canvas, Size size);

  @override
  bool shouldRepaint(covariant GardenWorldPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.fixedPhase != fixedPhase ||
      oldDelegate._animation != _animation;

  // ── Sky / atmosphere ──────────────────────────────────────────────────

  void paintSky(Canvas canvas, Size size, List<Color> colors) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: const [0.0, 0.38, 0.68, 1.0],
        ).createShader(rect),
    );
  }

  void paintSun(
    Canvas canvas,
    Offset center,
    double radius,
    Color color, {
    double glow = 0.42,
  }) {
    canvas.drawCircle(
      center,
      radius * 4.2,
      Paint()
        ..color = color.withValues(alpha: glow * 0.3)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 1.4),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = color.withValues(alpha: 0.92),
    );
  }

  void paintStars(
    Canvas canvas,
    Size size,
    int count, {
    required double maxY,
    Color color = Colors.white,
  }) {
    final paint = Paint()..color = color.withValues(alpha: 0.72);
    for (var i = 0; i < count; i++) {
      final x = rnd(i * 7 + 3) * size.width;
      final y = rnd(i * 13 + 9) * maxY;
      final radius = rnd(i * 5 + 1) * 1.1 + 0.3;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  void paintClouds(
    Canvas canvas,
    Size size, {
    int count = 3,
    required double baseY,
    Color color = Colors.white,
    double alpha = 0.5,
    double scale = 1,
  }) {
    for (var i = 0; i < count; i++) {
      final drift = math.sin(phase * math.pi * 2 + i * 1.7) * 7;
      final x = size.width * (0.12 + rnd(i * 17 + 4) * 0.74) + drift;
      final y = baseY + rnd(i * 23 + 8) * size.height * 0.07;
      final s = scale * (0.7 + rnd(i * 31 + 2) * 0.55);
      final paint = Paint()..color = color.withValues(alpha: alpha);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 86 * s, height: 24 * s),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x - 24 * s, y - 8 * s),
          width: 42 * s,
          height: 22 * s,
        ),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x + 27 * s, y - 6 * s),
          width: 48 * s,
          height: 20 * s,
        ),
        paint,
      );
    }
  }

  // ── Terrain / water ──────────────────────────────────────────────────

  void paintGround(
    Canvas canvas,
    Size size, {
    required double top,
    required List<Color> colors,
  }) {
    final rect = Rect.fromLTWH(0, top, size.width, size.height - top);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
  }

  void paintPond(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required List<Color> colors,
    bool ripple = false,
  }) {
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.24),
    );
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.38);
    for (var i = 0; i < 3; i++) {
      final offset = math.sin(phase * math.pi * 2 + i) * 2.2;
      final w = rx * (0.42 - i * 0.08);
      final y = center.dy - ry * 0.18 + i * ry * 0.34;
      canvas.drawLine(
        Offset(center.dx - w + offset, y),
        Offset(center.dx + w + offset, y),
        shine,
      );
    }
    if (ripple) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center + Offset(0, ry * 0.1),
          width: rx * 1.35,
          height: ry * 1.55,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.18),
      );
    }
  }

  void paintStream(
    Canvas canvas, {
    required Size size,
    required Path path,
    required Color color,
    double width = 13,
    bool shine = true,
  }) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    if (!shine) return;
    final shinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.22
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.28);
    canvas.drawPath(path, shinePaint);
    final glint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.white.withValues(alpha: 0.34);
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    for (var i = 0; i < 5; i++) {
      final distance = metric.length * (0.12 + i * 0.17);
      final tangent = metric.getTangentForOffset(
        (distance + math.sin(phase * math.pi * 2 + i) * 8).clamp(
          0,
          metric.length,
        ),
      );
      if (tangent == null) continue;
      canvas.drawLine(
        tangent.position - const Offset(4, 0),
        tangent.position + const Offset(4, 0),
        glint,
      );
    }
  }

  void paintRocks(
    Canvas canvas,
    Size size, {
    int count = 4,
    required double baseY,
    Color color = const Color(0xFF6F6A63),
    double maxScale = 1,
    int seed = 0,
  }) {
    for (var i = 0; i < count; i++) {
      final x = size.width * (0.06 + rnd(seed + i * 11 + 2) * 0.88);
      final y = baseY + rnd(seed + i * 17 + 5) * size.height * 0.13;
      final s = (0.45 + rnd(seed + i * 7 + 9) * 0.7) * maxScale;
      paintRock(canvas, Offset(x, y), s, color);
    }
  }

  void paintRock(Canvas canvas, Offset base, double scale, Color color) {
    final path = Path()
      ..moveTo(base.dx - 10 * scale, base.dy)
      ..lineTo(base.dx - 7 * scale, base.dy - 9 * scale)
      ..lineTo(base.dx - 1 * scale, base.dy - 13 * scale)
      ..lineTo(base.dx + 7 * scale, base.dy - 8 * scale)
      ..lineTo(base.dx + 10 * scale, base.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    final highlight = Path()
      ..moveTo(base.dx - 7 * scale, base.dy - 9 * scale)
      ..lineTo(base.dx - 1 * scale, base.dy - 13 * scale)
      ..lineTo(base.dx + 2 * scale, base.dy - 7 * scale)
      ..lineTo(base.dx - 4 * scale, base.dy - 5 * scale)
      ..close();
    canvas.drawPath(
      highlight,
      Paint()..color = Colors.white.withValues(alpha: 0.13),
    );
  }

  // ── Vegetation ───────────────────────────────────────────────────────

  void paintPine(
    Canvas canvas,
    Offset base,
    double scale, {
    Color trunk = const Color(0xFF51341F),
    Color foliage = const Color(0xFF276749),
    bool snow = false,
    double sway = 0,
  }) {
    canvas.drawRect(
      Rect.fromLTWH(
        base.dx - 1.6 * scale,
        base.dy - 25 * scale,
        3.2 * scale,
        25 * scale,
      ),
      Paint()..color = trunk,
    );
    for (var layer = 0; layer < 3; layer++) {
      final y = base.dy - (13 + layer * 9) * scale;
      final half = (15 - layer * 3.2) * scale;
      final tip = Offset(base.dx + sway * (layer + 1), y - 20 * scale);
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx - half, y)
        ..lineTo(base.dx + half, y)
        ..close();
      canvas.drawPath(path, Paint()..color = foliage);
      if (snow) {
        final snowPath = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(base.dx - half * 0.55, y - 5 * scale)
          ..lineTo(base.dx + half * 0.55, y - 5 * scale)
          ..close();
        canvas.drawPath(
          snowPath,
          Paint()..color = const Color(0xFFF6FBFF).withValues(alpha: 0.92),
        );
      }
    }
  }

  void paintPalm(
    Canvas canvas,
    Offset base,
    double scale, {
    double sway = 0,
    bool lush = true,
  }) {
    final top = Offset(base.dx + 9 * scale + sway, base.dy - 58 * scale);
    final trunk = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(
        base.dx + 5 * scale,
        base.dy - 30 * scale,
        top.dx,
        top.dy,
      );
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4 * scale
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF6B4A2A),
    );
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * scale
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF8C6239),
    );
    final frond = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1 * scale
      ..strokeCap = StrokeCap.round
      ..color = lush ? const Color(0xFF2F8A4F) : const Color(0xFF4E7A45);
    for (var i = 0; i < 7; i++) {
      final angle = -math.pi * 0.92 + i * (math.pi * 1.84 / 6);
      final end =
          top +
          Offset(
            math.cos(angle) * 21 * scale,
            math.sin(angle) * 13 * scale + 5 * scale,
          );
      final control =
          top +
          Offset(
            math.cos(angle) * 12 * scale,
            math.sin(angle) * 7 * scale - 5 * scale,
          );
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
        frond,
      );
    }
    if (lush) {
      canvas.drawCircle(
        top + Offset(-3 * scale, 3 * scale),
        2.2 * scale,
        Paint()..color = const Color(0xFF7A5230),
      );
      canvas.drawCircle(
        top + Offset(2 * scale, 4 * scale),
        2 * scale,
        Paint()..color = const Color(0xFF8A6236),
      );
    }
  }

  void paintTree(
    Canvas canvas,
    Offset base,
    double scale, {
    Color trunk = const Color(0xFF5B3A22),
    List<Color> canopy = const [
      Color(0xFF2E8B57),
      Color(0xFF3FA46A),
      Color(0xFF237A4B),
    ],
    bool blossoms = false,
    int seed = 0,
  }) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(base.dx, base.dy - 18 * scale),
          width: 5 * scale,
          height: 36 * scale,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = trunk,
    );
    final center = Offset(base.dx, base.dy - 42 * scale);
    canvas.drawCircle(center, 18 * scale, Paint()..color = canopy[0]);
    canvas.drawCircle(
      Offset(center.dx - 12 * scale, center.dy + 7 * scale),
      12.5 * scale,
      Paint()..color = canopy[1],
    );
    canvas.drawCircle(
      Offset(center.dx + 12 * scale, center.dy + 6 * scale),
      11.5 * scale,
      Paint()..color = canopy[2],
    );
    if (blossoms) {
      final paint = Paint()..color = const Color(0xFFF3B6C8);
      for (var i = 0; i < 8; i++) {
        canvas.drawCircle(
          Offset(
            center.dx + (rnd(seed + i * 5) - 0.5) * 30 * scale,
            center.dy + (rnd(seed + i * 9 + 2) - 0.5) * 24 * scale,
          ),
          1.8 * scale,
          paint,
        );
      }
    }
  }

  void paintFlower(
    Canvas canvas,
    Offset base,
    double scale, {
    required Color petal,
    Color center = const Color(0xFFFFE082),
  }) {
    canvas.drawLine(
      base,
      Offset(base.dx, base.dy - 8 * scale),
      Paint()
        ..strokeWidth = 1.1 * scale
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF4F9D69),
    );
    final head = Offset(base.dx, base.dy - 9 * scale);
    final paint = Paint()..color = petal;
    for (var i = 0; i < 5; i++) {
      final angle = i * math.pi * 2 / 5;
      canvas.drawCircle(
        head +
            Offset(
              math.cos(angle) * 2.2 * scale,
              math.sin(angle) * 2.2 * scale,
            ),
        1.9 * scale,
        paint,
      );
    }
    canvas.drawCircle(head, 1.4 * scale, Paint()..color = center);
  }

  void paintFlowers(
    Canvas canvas,
    Size size, {
    required int count,
    required double baseY,
    required List<Color> colors,
    int seed = 0,
    double maxScale = 1,
  }) {
    for (var i = 0; i < count; i++) {
      final x = size.width * (0.04 + rnd(seed + i * 13 + 1) * 0.92);
      final y = baseY + rnd(seed + i * 19 + 4) * size.height * 0.16;
      final sway = math.sin(phase * math.pi * 2 + i * 1.3) * 1.2;
      paintFlower(
        canvas,
        Offset(x + sway, y),
        (0.7 + rnd(seed + i * 7 + 6) * 0.7) * maxScale,
        petal: colors[i % colors.length],
      );
    }
  }

  void paintGrass(
    Canvas canvas,
    Size size, {
    required int count,
    required double baseY,
    Color color = const Color(0xFF4F9D69),
    int seed = 0,
  }) {
    final paint = Paint()
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (var i = 0; i < count; i++) {
      final x = size.width * (0.03 + rnd(seed + i * 11 + 3) * 0.94);
      final y = baseY + rnd(seed + i * 17 + 7) * size.height * 0.17;
      final sway = math.sin(phase * math.pi * 2 + i) * 1.4;
      canvas.drawLine(Offset(x, y), Offset(x - 3 + sway, y - 7), paint);
      canvas.drawLine(Offset(x, y), Offset(x + sway, y - 9), paint);
      canvas.drawLine(Offset(x, y), Offset(x + 3 + sway, y - 6), paint);
    }
  }

  void paintShrub(
    Canvas canvas,
    Offset base,
    double scale, {
    Color color = const Color(0xFF3F7A4C),
    bool berries = false,
  }) {
    final paint = Paint()..color = color;
    canvas.drawCircle(base + Offset(0, -6 * scale), 7 * scale, paint);
    canvas.drawCircle(
      base + Offset(-6 * scale, -3 * scale),
      5.5 * scale,
      paint,
    );
    canvas.drawCircle(base + Offset(6 * scale, -3 * scale), 5.5 * scale, paint);
    if (berries) {
      final berry = Paint()..color = const Color(0xFFE45757);
      canvas.drawCircle(
        base + Offset(-3 * scale, -6 * scale),
        1.2 * scale,
        berry,
      );
      canvas.drawCircle(
        base + Offset(4 * scale, -8 * scale),
        1.1 * scale,
        berry,
      );
    }
  }

  void paintFern(
    Canvas canvas,
    Offset base,
    double scale, {
    Color color = const Color(0xFF3D8B5F),
  }) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * scale
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (var i = 0; i < 5; i++) {
      final angle = -math.pi * 0.85 + i * (math.pi * 0.7 / 4);
      final end =
          base +
          Offset(
            math.cos(angle) * 13 * scale,
            math.sin(angle) * 10 * scale - 2 * scale,
          );
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(
            base.dx + (end.dx - base.dx) * 0.4,
            base.dy - 8 * scale,
            end.dx,
            end.dy,
          ),
        paint,
      );
    }
  }

  void paintReeds(
    Canvas canvas,
    Offset base,
    double scale, {
    Color color = const Color(0xFF6E8B3D),
  }) {
    final paint = Paint()
      ..strokeWidth = 1 * scale
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (var i = 0; i < 4; i++) {
      final x = base.dx + (i - 1.5) * 3 * scale;
      final top = base.dy - (10 + i * 2) * scale;
      canvas.drawLine(Offset(x, base.dy), Offset(x + 1, top), paint);
      canvas.drawCircle(
        Offset(x + 1, top),
        1.4 * scale,
        Paint()..color = const Color(0xFF8B6B3F),
      );
    }
  }

  // ── Shared animated details ──────────────────────────────────────────

  void _paintFireflies(Canvas canvas, Size size) {
    final count = data.fireflies.clamp(0, 9);
    for (var i = 0; i < count; i++) {
      final baseX = size.width * (0.12 + rnd(i * 61 + 5) * 0.76);
      final baseY = size.height * (0.38 + rnd(i * 29 + 11) * 0.26);
      final dx = math.sin(phase * math.pi * 2 + i * 1.9) * 14;
      final dy = math.cos(phase * math.pi * 2 + i * 1.3) * 9;
      final position = Offset(baseX + dx, baseY + dy);
      canvas.drawCircle(
        position,
        7,
        Paint()
          ..color = const Color(0xFFFFE082).withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(
        position,
        1.8,
        Paint()..color = const Color(0xFFFFF8D6),
      );
    }
  }

  void _paintCompletionSparkles(Canvas canvas, Size size) {
    for (var i = 0; i < 16; i++) {
      final x = size.width * (0.06 + rnd(i * 37 + 2) * 0.88);
      final y = size.height * (0.32 + rnd(i * 53 + 7) * 0.5);
      final twinkle = 0.25 + (math.sin(phase * math.pi * 2 + i) + 1) * 0.25;
      canvas.drawCircle(
        Offset(x, y),
        1.4,
        Paint()..color = Colors.white.withValues(alpha: twinkle),
      );
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 1 — Desert Oasis
// ───────────────────────────────────────────────────────────────────────

class DesertOasisPainter extends GardenWorldPainter {
  DesertOasisPainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final groundTop = h * 0.64;

    paintSky(canvas, size, const [
      Color(0xFF201A4A),
      Color(0xFF7A5478),
      Color(0xFFE8A06C),
      Color(0xFFF6D5A2),
    ]);
    paintStars(canvas, size, 22, maxY: h * 0.3);
    paintSun(
      canvas,
      Offset(w * 0.73, h * 0.29),
      20 * unit,
      const Color(0xFFFFE3AA),
    );

    final farDune = Path()
      ..moveTo(0, h * 0.57)
      ..quadraticBezierTo(w * 0.28, h * 0.5, w * 0.56, h * 0.58)
      ..quadraticBezierTo(w * 0.82, h * 0.64, w, h * 0.55)
      ..lineTo(w, groundTop + 12)
      ..lineTo(0, groundTop + 12)
      ..close();
    canvas.drawPath(
      farDune,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD89A5D), Color(0xFFB97A43)],
        ).createShader(Rect.fromLTWH(0, h * 0.5, w, h * 0.2)),
    );

    final nearDune = Path()
      ..moveTo(0, h * 0.63)
      ..quadraticBezierTo(w * 0.3, h * 0.57, w * 0.62, h * 0.65)
      ..quadraticBezierTo(w * 0.85, h * 0.69, w, h * 0.62)
      ..lineTo(w, groundTop + 16)
      ..lineTo(0, groundTop + 16)
      ..close();
    canvas.drawPath(
      nearDune,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC68A50), Color(0xFFA96C3B)],
        ).createShader(Rect.fromLTWH(0, h * 0.57, w, h * 0.14)),
    );

    paintGround(
      canvas,
      size,
      top: groundTop,
      colors: const [Color(0xFFD9A468), Color(0xFFB77B45), Color(0xFF7C4F2C)],
    );

    if (stage == 0) {
      final crack = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF7D5330).withValues(alpha: 0.5);
      for (var i = 0; i < 5; i++) {
        final x = w * (0.12 + i * 0.17);
        final y = h * (0.76 + (i % 3) * 0.06);
        canvas.drawPath(
          Path()
            ..moveTo(x - 18, y)
            ..lineTo(x - 4, y + 4)
            ..lineTo(x + 6, y)
            ..lineTo(x + 20, y + 5),
          crack,
        );
      }
    }

    final oasis = Offset(w * 0.63, h * 0.84);
    if (stage >= 2) {
      paintPond(
        canvas,
        center: oasis,
        rx: w * 0.24,
        ry: h * 0.055,
        colors: const [Color(0xFF3EB7B0), Color(0xFF1D7F86), Color(0xFF0E5B67)],
        ripple: complete,
      );
      paintReeds(canvas, Offset(oasis.dx - w * 0.17, oasis.dy + 2), unit * 1.2);
      paintReeds(canvas, Offset(oasis.dx + w * 0.19, oasis.dy + 3), unit * 1.1);
    }

    paintRocks(
      canvas,
      size,
      count: stage == 0 ? 6 : 4,
      baseY: h * 0.68,
      color: const Color(0xFF8A6242),
      maxScale: unit * 1.1,
      seed: 12,
    );

    final palmCount = [0, 1, 3, 5][stage];
    for (var i = 0; i < palmCount; i++) {
      final t = palmCount == 1 ? 0.5 : i / (palmCount - 1);
      final x = w * (0.25 + t * 0.62) + (rnd(i * 13) - 0.5) * 24;
      final y = h * (0.79 + rnd(i * 7 + 2) * 0.09);
      final sway = math.sin(phase * math.pi * 2 + i) * 1.6;
      paintPalm(
        canvas,
        Offset(x.clamp(20, w - 20), y),
        unit * (0.8 + rnd(i * 5 + 3) * 0.5),
        sway: sway,
        lush: stage >= 3,
      );
    }

    final grassCount = [4, 9, 15, 22][stage];
    paintGrass(
      canvas,
      size,
      count: grassCount,
      baseY: h * 0.72,
      color: const Color(0xFF7A9B4E),
      seed: 4,
    );

    final flowerCount = [0, 2, 7, 12][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 34),
      baseY: h * 0.73,
      colors: const [
        Color(0xFFFFB3BA),
        Color(0xFFFFD166),
        Color(0xFFE8BAFF),
        Color(0xFFFF8FA3),
      ],
      seed: 21,
    );

    for (var i = 0; i < 4; i++) {
      paintShrub(
        canvas,
        Offset(w * (0.12 + i * 0.24), h * (0.72 + rnd(i * 9) * 0.08)),
        unit * 0.9,
        color: const Color(0xFF567A3E),
      );
    }

    if (complete) {
      final birds = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF3C2A2A).withValues(alpha: 0.55);
      for (var i = 0; i < 3; i++) {
        final cx = w * (0.2 + i * 0.09);
        final cy = h * (0.2 + i * 0.03);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx - 4, cy), width: 10, height: 6),
          math.pi,
          math.pi * 0.9,
          false,
          birds,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx + 5, cy), width: 10, height: 6),
          math.pi,
          math.pi * 0.9,
          false,
          birds,
        );
      }
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 2 — Mountain Valley
// ───────────────────────────────────────────────────────────────────────

class MountainValleyPainter extends GardenWorldPainter {
  MountainValleyPainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final groundTop = h * 0.68;

    paintSky(canvas, size, const [
      Color(0xFF15294B),
      Color(0xFF4E7FA3),
      Color(0xFFA9CCE0),
      Color(0xFFE9F2EE),
    ]);
    paintSun(
      canvas,
      Offset(w * 0.24, h * 0.24),
      17 * unit,
      const Color(0xFFFFF2CF),
      glow: 0.3,
    );
    paintClouds(canvas, size, count: 3, baseY: h * 0.18, alpha: 0.52);

    final farRange = Path()
      ..moveTo(0, h * 0.62)
      ..lineTo(w * 0.12, h * 0.43)
      ..lineTo(w * 0.28, h * 0.58)
      ..lineTo(w * 0.46, h * 0.34)
      ..lineTo(w * 0.66, h * 0.56)
      ..lineTo(w * 0.82, h * 0.4)
      ..lineTo(w, h * 0.58)
      ..lineTo(w, groundTop)
      ..lineTo(0, groundTop)
      ..close();
    canvas.drawPath(
      farRange,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5D7196), Color(0xFF3A4F74)],
        ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.34)),
    );
    final farSnow = Path()
      ..moveTo(w * 0.12, h * 0.43)
      ..lineTo(w * 0.17, h * 0.49)
      ..lineTo(w * 0.2, h * 0.465)
      ..lineTo(w * 0.24, h * 0.5)
      ..lineTo(w * 0.28, h * 0.58)
      ..lineTo(w * 0.22, h * 0.52)
      ..lineTo(w * 0.17, h * 0.535)
      ..close();
    canvas.drawPath(
      farSnow,
      Paint()..color = const Color(0xFFF2F8FF).withValues(alpha: 0.9),
    );

    final midRange = Path()
      ..moveTo(0, h * 0.66)
      ..quadraticBezierTo(w * 0.18, h * 0.5, w * 0.34, h * 0.64)
      ..quadraticBezierTo(w * 0.5, h * 0.48, w * 0.7, h * 0.66)
      ..quadraticBezierTo(w * 0.86, h * 0.55, w, h * 0.66)
      ..lineTo(w, groundTop + 8)
      ..lineTo(0, groundTop + 8)
      ..close();
    canvas.drawPath(
      midRange,
      Paint()..color = const Color(0xFF2E4A46).withValues(alpha: 0.95),
    );

    paintGround(
      canvas,
      size,
      top: groundTop,
      colors: const [Color(0xFF5E9A64), Color(0xFF357A4C), Color(0xFF1D4A30)],
    );

    final stream = Path()
      ..moveTo(w * 0.52, groundTop - 2)
      ..cubicTo(w * 0.47, h * 0.76, w * 0.58, h * 0.84, w * 0.44, h);
    paintStream(
      canvas,
      size: size,
      path: stream,
      color: const Color(0xFF6FC5C1).withValues(alpha: 0.75),
      width: 10 * unit,
    );

    if (stage >= 2) {
      final fallX = w * 0.28;
      final fallTop = h * 0.52;
      final fallBottom = h * 0.68;
      final waterfall = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * unit
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFDDF4F4).withValues(alpha: 0.7);
      canvas.drawLine(
        Offset(fallX, fallTop),
        Offset(fallX + math.sin(phase * math.pi * 2) * 1.4, fallBottom),
        waterfall,
      );
      final mist = Paint()
        ..color = Colors.white.withValues(alpha: 0.2)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * unit);
      canvas.drawCircle(
        Offset(fallX, fallBottom),
        (9 + (complete ? 5 : 0)) * unit,
        mist,
      );
    }

    final pineCount = [2, 5, 9, 14][stage];
    for (var i = 0; i < pineCount; i++) {
      final side = i.isEven ? 0.08 : 0.62;
      final x = w * (side + rnd(i * 17 + 4) * 0.3);
      final y = h * (0.68 + rnd(i * 11 + 7) * 0.22);
      final scale = unit * (0.7 + rnd(i * 5 + 3) * 0.65);
      paintPine(
        canvas,
        Offset(x, y),
        scale,
        foliage: i.isEven ? const Color(0xFF246046) : const Color(0xFF2D7050),
        sway: math.sin(phase * math.pi * 2 + i) * 0.8,
      );
    }

    paintRocks(
      canvas,
      size,
      count: 5,
      baseY: h * 0.71,
      color: const Color(0xFF5C6664),
      maxScale: unit,
      seed: 33,
    );

    final flowerCount = [2, 6, 13, 20][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 40),
      baseY: h * 0.72,
      colors: const [
        Color(0xFFF7E7A1),
        Color(0xFFB7D9F2),
        Color(0xFFF2B6C6),
        Color(0xFFD6C4F2),
      ],
      seed: 8,
    );
    paintGrass(
      canvas,
      size,
      count: [5, 10, 16, 22][stage],
      baseY: h * 0.72,
      color: const Color(0xFF5C9A62),
      seed: 17,
    );

    if (complete) {
      final birds = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFF2E3B46).withValues(alpha: 0.6);
      for (var i = 0; i < 3; i++) {
        final cx = w * (0.58 + i * 0.07);
        final cy = h * (0.22 + i * 0.035);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx - 4, cy), width: 9, height: 5),
          math.pi,
          math.pi * 0.9,
          false,
          birds,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx + 5, cy), width: 9, height: 5),
          math.pi,
          math.pi * 0.9,
          false,
          birds,
        );
      }
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 3 — Emerald Forest
// ───────────────────────────────────────────────────────────────────────

class EmeraldForestPainter extends GardenWorldPainter {
  EmeraldForestPainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final groundTop = h * 0.66;

    paintSky(canvas, size, const [
      Color(0xFF0B2418),
      Color(0xFF173F2A),
      Color(0xFF265C3B),
      Color(0xFF3B7A4D),
    ]);

    final light = Paint()
      ..color = const Color(0xFFEFFBE7).withValues(alpha: 0.08);
    for (var i = 0; i < 4; i++) {
      final x = w * (0.18 + i * 0.2);
      final sway = math.sin(phase * math.pi * 2 + i * 0.8) * 4;
      canvas.drawPath(
        Path()
          ..moveTo(x + sway, 0)
          ..lineTo(x + 26 + sway, 0)
          ..lineTo(x - 24 + sway, groundTop)
          ..lineTo(x - 66 + sway, groundTop)
          ..close(),
        light,
      );
    }

    // Distant canopy wall.
    final canopyPaint = Paint()..color = const Color(0xFF10341F);
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(
        Offset(w * (i / 8), groundTop - h * (0.06 + rnd(i * 7) * 0.14)),
        w * (0.12 + rnd(i * 11) * 0.07),
        canopyPaint,
      );
    }

    paintGround(
      canvas,
      size,
      top: groundTop,
      colors: const [Color(0xFF3C6E45), Color(0xFF25522F), Color(0xFF13331F)],
    );

    final stream = Path()
      ..moveTo(w * 0.46, groundTop - 4)
      ..cubicTo(w * 0.36, h * 0.75, w * 0.62, h * 0.82, w * 0.46, h);
    paintStream(
      canvas,
      size: size,
      path: stream,
      color: const Color(0xFF3F8C78).withValues(alpha: 0.8),
      width: 12 * unit,
    );

    final trunkCount = [3, 5, 7, 9][stage];
    for (var i = 0; i < trunkCount; i++) {
      final x = w * (0.06 + i / math.max(1, trunkCount - 1) * 0.88);
      final y = h * (0.69 + rnd(i * 13) * 0.2);
      final trunkW = (5 + rnd(i * 5 + 2) * 6) * unit;
      final trunkTop = h * (0.1 + rnd(i * 7 + 4) * 0.2);
      canvas.drawRect(
        Rect.fromLTRB(x - trunkW / 2, trunkTop, x + trunkW / 2, y),
        Paint()
          ..shader =
              const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF3E2A1C),
                  Color(0xFF6E4D31),
                  Color(0xFF342216),
                ],
              ).createShader(
                Rect.fromLTRB(x - trunkW / 2, trunkTop, x + trunkW / 2, y),
              ),
      );
      final canopy = Paint()
        ..color = i.isEven ? const Color(0xFF1C5130) : const Color(0xFF24633A);
      canvas.drawCircle(
        Offset(x - 8 * unit, trunkTop + 4 * unit),
        20 * unit,
        canopy,
      );
      canvas.drawCircle(
        Offset(x + 10 * unit, trunkTop),
        17 * unit,
        canopy..color = const Color(0xFF2B7042),
      );
    }

    final fernCount = [5, 9, 14, 18][stage];
    for (var i = 0; i < fernCount; i++) {
      final x = w * (0.04 + rnd(i * 19 + 2) * 0.92);
      final y = h * (0.7 + rnd(i * 23 + 5) * 0.24);
      paintFern(
        canvas,
        Offset(x, y),
        unit * (0.8 + rnd(i * 7) * 0.7),
        color: i.isEven ? const Color(0xFF4B9A67) : const Color(0xFF357A4E),
      );
    }

    for (var i = 0; i < 5; i++) {
      paintShrub(
        canvas,
        Offset(w * (0.1 + i * 0.2), h * (0.71 + rnd(i * 11) * 0.18)),
        unit,
        color: const Color(0xFF2F6B3F),
        berries: i.isEven,
      );
    }

    final flowerCount = [1, 5, 10, 16][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 34),
      baseY: h * 0.72,
      colors: const [
        Color(0xFFE8BAFF),
        Color(0xFFF2E7A1),
        Color(0xFF9FD8B5),
        Color(0xFFF2B6C6),
      ],
      seed: 44,
    );

    // Mossy rocks.
    paintRocks(
      canvas,
      size,
      count: 4,
      baseY: h * 0.73,
      color: const Color(0xFF3E5542),
      maxScale: unit,
      seed: 51,
    );

    if (complete) {
      for (var i = 0; i < 8; i++) {
        final x = w * (0.14 + rnd(i * 31 + 4) * 0.72);
        final y = h * (0.4 + rnd(i * 43 + 8) * 0.3);
        final glow = 0.16 + (math.sin(phase * math.pi * 2 + i) + 1) * 0.1;
        canvas.drawCircle(
          Offset(x, y),
          3.2,
          Paint()
            ..color = const Color(0xFFD9FFE7).withValues(alpha: glow)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 4 — Garden of Peace
// ───────────────────────────────────────────────────────────────────────

class GardenOfPeacePainter extends GardenWorldPainter {
  GardenOfPeacePainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final groundTop = h * 0.64;

    paintSky(canvas, size, const [
      Color(0xFF262650),
      Color(0xFF63609A),
      Color(0xFFC8A9B8),
      Color(0xFFF2DFCF),
    ]);
    paintStars(canvas, size, 18, maxY: h * 0.26);
    paintSun(
      canvas,
      Offset(w * 0.7, h * 0.24),
      16 * unit,
      const Color(0xFFFFE9C4),
      glow: 0.28,
    );

    // Distant hedge line.
    final hedge = Paint()..color = const Color(0xFF244B35);
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(Offset(w * (i / 9), groundTop - 8), w * 0.075, hedge);
    }

    paintGround(
      canvas,
      size,
      top: groundTop,
      colors: const [Color(0xFF4E8A5C), Color(0xFF2F6240), Color(0xFF1B3D2A)],
    );

    // Stone path to the fountain.
    final path = Path()
      ..moveTo(w * 0.32, h)
      ..lineTo(w * 0.44, groundTop + h * 0.05)
      ..lineTo(w * 0.56, groundTop + h * 0.05)
      ..lineTo(w * 0.68, h)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFFC8BFA8).withValues(alpha: 0.9),
    );
    final slab = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF8E8674).withValues(alpha: 0.65);
    for (var i = 1; i < 6; i++) {
      final y = groundTop + (h - groundTop) * (i / 6);
      final spread = (0.12 + i * 0.03) * w;
      canvas.drawLine(
        Offset(w * 0.5 - spread, y),
        Offset(w * 0.5 + spread, y),
        slab,
      );
    }

    // Formal hedges.
    for (var i = 0; i < 4; i++) {
      final hedgeY = h * (0.7 + i * 0.075);
      final width = w * (0.16 - i * 0.018);
      paintShrub(
        canvas,
        Offset(w * (0.16 - i * 0.005), hedgeY),
        unit * (1.15 - i * 0.1),
        color: const Color(0xFF2F6B3F),
      );
      paintShrub(
        canvas,
        Offset(w * (0.84 + i * 0.005), hedgeY),
        unit * (1.15 - i * 0.1),
        color: const Color(0xFF2F6B3F),
      );
      if (i < 2) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.07, hedgeY - 5 * unit, width, 10 * unit),
            const Radius.circular(4),
          ),
          Paint()..color = const Color(0xFF385F3F),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              w - w * 0.07 - width,
              hedgeY - 5 * unit,
              width,
              10 * unit,
            ),
            const Radius.circular(4),
          ),
          Paint()..color = const Color(0xFF385F3F),
        );
      }
    }

    // Flowering trees.
    final treeCount = [1, 2, 4, 5][stage];
    for (var i = 0; i < treeCount; i++) {
      final left = i.isEven;
      final index = i ~/ 2;
      final x = left ? w * (0.13 + index * 0.12) : w * (0.87 - index * 0.12);
      final y = h * (0.72 + index * 0.045);
      paintTree(
        canvas,
        Offset(x, y),
        unit * (0.9 + rnd(i * 7) * 0.45),
        canopy: const [Color(0xFF2F7A4B), Color(0xFF3F9660), Color(0xFF25653F)],
        blossoms: true,
        seed: i * 5,
      );
    }

    if (stage >= 2) {
      paintPond(
        canvas,
        center: Offset(w * 0.5, h * 0.81),
        rx: w * 0.23,
        ry: h * 0.045,
        colors: const [Color(0xFF6DB7C4), Color(0xFF3B7F9A), Color(0xFF245A74)],
        ripple: true,
      );
    }

    // Fountain pedestal (stage 2+) and sprays (stage 3/complete).
    if (stage >= 2) {
      final base = Offset(w * 0.5, h * 0.79);
      final stone = Paint()..color = const Color(0xFFCFC6B0);
      final shade = Paint()..color = const Color(0xFF9E9480);
      canvas.drawOval(
        Rect.fromCenter(center: base, width: 44 * unit, height: 12 * unit),
        shade,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: base - Offset(0, 10 * unit),
          width: 22 * unit,
          height: 20 * unit,
        ),
        stone,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: base - Offset(0, 20 * unit),
          width: 34 * unit,
          height: 10 * unit,
        ),
        stone,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: base - Offset(0, 32 * unit),
          width: 10 * unit,
          height: 24 * unit,
        ),
        stone,
      );
      if (stage >= 2) {
        final water = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * unit
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFCFF4F4).withValues(alpha: 0.75);
        for (var i = 0; i < 6; i++) {
          final angle = -math.pi * 0.82 + i * (math.pi * 0.64 / 5);
          final reach = (14 + math.sin(phase * math.pi * 2 + i) * 2) * unit;
          final start = base - Offset(0, 44 * unit);
          final end =
              start +
              Offset(
                math.cos(angle) * reach,
                math.sin(angle) * reach * 0.7 + 16 * unit,
              );
          canvas.drawPath(
            Path()
              ..moveTo(start.dx, start.dy)
              ..quadraticBezierTo(
                start.dx + (end.dx - start.dx) * 0.5,
                start.dy - 6 * unit,
                end.dx,
                end.dy,
              ),
            water,
          );
        }
      }
    }

    final flowerCount = [3, 8, 14, 20][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 40),
      baseY: h * 0.7,
      colors: const [
        Color(0xFFF3B6C8),
        Color(0xFFFFD9A0),
        Color(0xFFE8BAFF),
        Color(0xFFFFF0B3),
      ],
      seed: 63,
    );

    if (stage >= 3) {
      for (var i = 0; i < 4; i++) {
        final x = w * (0.18 + i * 0.21);
        final y = h * (0.74 + (i % 2) * 0.03);
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y - 18 * unit),
          Paint()
            ..strokeWidth = 1.4
            ..color = const Color(0xFF4A4034),
        );
        final glow = Paint()
          ..color = const Color(0xFFFFD98A).withValues(alpha: 0.25)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * unit);
        canvas.drawCircle(Offset(x, y - 20 * unit), 6 * unit, glow);
        canvas.drawCircle(
          Offset(x, y - 20 * unit),
          2.2 * unit,
          Paint()..color = const Color(0xFFFFE7A8),
        );
      }
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 5 — Snow Garden
// ───────────────────────────────────────────────────────────────────────

class SnowGardenPainter extends GardenWorldPainter {
  SnowGardenPainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final groundTop = h * 0.67;

    paintSky(canvas, size, const [
      Color(0xFF17233D),
      Color(0xFF4C7197),
      Color(0xFFB9D4E8),
      Color(0xFFEFF6FB),
    ]);
    paintStars(canvas, size, 14, maxY: h * 0.22);
    paintSun(
      canvas,
      Offset(w * 0.27, h * 0.25),
      15 * unit,
      const Color(0xFFFFF4E0),
      glow: 0.24,
    );

    final farRidge = Path()
      ..moveTo(0, h * 0.6)
      ..lineTo(w * 0.16, h * 0.4)
      ..lineTo(w * 0.32, h * 0.57)
      ..lineTo(w * 0.52, h * 0.36)
      ..lineTo(w * 0.72, h * 0.56)
      ..lineTo(w * 0.88, h * 0.43)
      ..lineTo(w, h * 0.58)
      ..lineTo(w, groundTop)
      ..lineTo(0, groundTop)
      ..close();
    canvas.drawPath(
      farRidge,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB9CDE0), Color(0xFF819CB8)],
        ).createShader(Rect.fromLTWH(0, h * 0.36, w, h * 0.32)),
    );
    final ridgeSnow = Path()
      ..moveTo(w * 0.16, h * 0.4)
      ..lineTo(w * 0.22, h * 0.48)
      ..lineTo(w * 0.28, h * 0.45)
      ..lineTo(w * 0.32, h * 0.57)
      ..lineTo(w * 0.24, h * 0.5)
      ..lineTo(w * 0.19, h * 0.52)
      ..close();
    canvas.drawPath(ridgeSnow, Paint()..color = const Color(0xFFF8FCFF));

    final nearRidge = Path()
      ..moveTo(0, h * 0.65)
      ..quadraticBezierTo(w * 0.24, h * 0.52, w * 0.48, h * 0.64)
      ..quadraticBezierTo(w * 0.72, h * 0.55, w, h * 0.64)
      ..lineTo(w, groundTop + 8)
      ..lineTo(0, groundTop + 8)
      ..close();
    canvas.drawPath(
      nearRidge,
      Paint()..color = const Color(0xFF6B87A3).withValues(alpha: 0.9),
    );

    paintGround(
      canvas,
      size,
      top: groundTop,
      colors: const [Color(0xFFF8FCFF), Color(0xFFDCEAF5), Color(0xFFB9CEE0)],
    );

    if (stage >= 2) {
      paintPond(
        canvas,
        center: Offset(w * 0.58, h * 0.83),
        rx: w * 0.24,
        ry: h * 0.05,
        colors: const [Color(0xFFCDE7F5), Color(0xFF9EC6DF), Color(0xFF7FA6C4)],
      );
      final crack = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF6C90AD).withValues(alpha: 0.7);
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.42, h * 0.83)
          ..lineTo(w * 0.52, h * 0.825)
          ..lineTo(w * 0.58, h * 0.84)
          ..lineTo(w * 0.68, h * 0.828),
        crack,
      );
      canvas.drawLine(
        Offset(w * 0.55, h * 0.82),
        Offset(w * 0.6, h * 0.845),
        crack,
      );
    }

    final pineCount = [3, 6, 10, 14][stage];
    for (var i = 0; i < pineCount; i++) {
      final x = w * (0.05 + rnd(i * 17 + 3) * 0.9);
      final y = h * (0.68 + rnd(i * 11 + 8) * 0.22);
      final scale = unit * (0.65 + rnd(i * 5 + 1) * 0.65);
      paintPine(
        canvas,
        Offset(x, y),
        scale,
        foliage: i.isEven ? const Color(0xFF2D5A4A) : const Color(0xFF376552),
        snow: true,
        sway: math.sin(phase * math.pi * 2 + i) * 0.6,
      );
    }

    paintRocks(
      canvas,
      size,
      count: 5,
      baseY: h * 0.71,
      color: const Color(0xFF8EA3B6),
      maxScale: unit,
      seed: 71,
    );
    for (var i = 0; i < 5; i++) {
      final x = w * (0.08 + rnd(i * 23 + 4) * 0.84);
      final y = h * (0.74 + rnd(i * 31 + 7) * 0.14);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: 16 * unit,
          height: 5 * unit,
        ),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.8),
      );
    }

    final flowerCount = [0, 3, 7, 12][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 30),
      baseY: h * 0.72,
      colors: const [Color(0xFFE6F2FF), Color(0xFFC7DDF5), Color(0xFFF3E6F5)],
      seed: 77,
      maxScale: 0.9,
    );

    // Drifting snow.
    for (var i = 0; i < 28; i++) {
      final x =
          (rnd(i * 13 + 2) * w + math.sin(phase * math.pi * 2 + i) * 8 + w) % w;
      final y = (rnd(i * 29 + 5) * h + phase * 18 + rnd(i * 7) * 20) % h;
      canvas.drawCircle(
        Offset(x, y),
        0.8 + rnd(i * 5) * 1.2,
        Paint()..color = Colors.white.withValues(alpha: 0.7),
      );
    }

    if (complete) {
      // Soft aurora ribbons.
      for (var i = 0; i < 2; i++) {
        final ribbon = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (10 - i * 3) * unit
          ..strokeCap = StrokeCap.round
          ..color = (i == 0 ? const Color(0xFF8FF2D0) : const Color(0xFFB7A6F2))
              .withValues(alpha: 0.16);
        final y = h * (0.2 + i * 0.06);
        final wave = math.sin(phase * math.pi * 2 + i) * 5;
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.08, y + wave)
            ..cubicTo(
              w * 0.3,
              y - 18 * unit,
              w * 0.55,
              y + 18 * unit,
              w * 0.92,
              y - 4 * unit,
            ),
          ribbon,
        );
      }
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// World 6 — Coastal Garden
// ───────────────────────────────────────────────────────────────────────

class CoastalGardenPainter extends GardenWorldPainter {
  CoastalGardenPainter(super.data, {super.animation, super.fixedPhase});

  @override
  void paintScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = w / 360;
    final horizon = h * 0.42;
    final shoreTop = h * 0.7;

    paintSky(canvas, size, const [
      Color(0xFF102F4C),
      Color(0xFF2C7C9C),
      Color(0xFF9AD2D8),
      Color(0xFFEFF2DF),
    ]);
    paintSun(
      canvas,
      Offset(w * 0.76, h * 0.24),
      17 * unit,
      const Color(0xFFFFF3CE),
    );
    paintClouds(canvas, size, count: 2, baseY: h * 0.14, alpha: 0.45);

    // Sea.
    final seaRect = Rect.fromLTWH(0, horizon, w, shoreTop - horizon);
    canvas.drawRect(
      seaRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2E95A8), Color(0xFF2FB4B2), Color(0xFF6FD3C8)],
        ).createShader(seaRect),
    );
    canvas.drawLine(
      Offset(0, horizon),
      Offset(w, horizon),
      Paint()
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.35);
    for (var i = 0; i < 7; i++) {
      final y = horizon + (shoreTop - horizon) * (0.18 + i * 0.11);
      final offset = math.sin(phase * math.pi * 2 + i) * 6;
      final path = Path()..moveTo(-10 + offset, y);
      for (var x = 0.0; x < w + 20; x += 26) {
        path.quadraticBezierTo(x + 6.5, y - 2.4, x + 13, y);
        path.quadraticBezierTo(x + 19.5, y + 2.4, x + 26, y);
      }
      canvas.drawPath(path, wave);
    }

    // Shore.
    paintGround(
      canvas,
      size,
      top: shoreTop,
      colors: const [Color(0xFFF0D8A8), Color(0xFFD8B97C), Color(0xFFB08D58)],
    );
    final wetSand = Path()
      ..moveTo(0, shoreTop)
      ..quadraticBezierTo(w * 0.5, shoreTop - 12, w, shoreTop + 4)
      ..lineTo(w, shoreTop + 16)
      ..lineTo(0, shoreTop + 16)
      ..close();
    canvas.drawPath(
      wetSand,
      Paint()..color = const Color(0xFFC9A46B).withValues(alpha: 0.65),
    );

    // Cliffs.
    final cliff = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF6E5C48), Color(0xFF4A3C31)],
      ).createShader(Rect.fromLTWH(0, h * 0.34, w * 0.22, h * 0.4));
    final leftCliff = Path()
      ..moveTo(0, h * 0.34)
      ..lineTo(w * 0.1, h * 0.38)
      ..lineTo(w * 0.16, h * 0.5)
      ..lineTo(w * 0.2, h * 0.7)
      ..lineTo(0, h * 0.7)
      ..close();
    canvas.drawPath(leftCliff, cliff);
    final rightCliff = Path()
      ..moveTo(w, h * 0.36)
      ..lineTo(w * 0.9, h * 0.4)
      ..lineTo(w * 0.84, h * 0.53)
      ..lineTo(w * 0.8, h * 0.7)
      ..lineTo(w, h * 0.7)
      ..close();
    canvas.drawPath(rightCliff, cliff);
    final grassCap = Paint()..color = const Color(0xFF4F7A4A);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.08, h * 0.365),
        width: w * 0.17,
        height: 10 * unit,
      ),
      grassCap,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.92, h * 0.385),
        width: w * 0.17,
        height: 10 * unit,
      ),
      grassCap,
    );

    final palmCount = [1, 3, 5, 7][stage];
    for (var i = 0; i < palmCount; i++) {
      final t = palmCount == 1 ? 0.5 : i / (palmCount - 1);
      final x = w * (0.2 + t * 0.6) + (rnd(i * 17) - 0.5) * 20;
      final y = h * (0.76 + rnd(i * 9 + 4) * 0.12);
      paintPalm(
        canvas,
        Offset(x, y),
        unit * (0.9 + rnd(i * 5) * 0.5),
        sway: math.sin(phase * math.pi * 2 + i) * 1.8,
        lush: stage >= 2,
      );
    }

    final rockCount = stage == 0 ? 6 : 4;
    paintRocks(
      canvas,
      size,
      count: rockCount,
      baseY: h * 0.73,
      color: const Color(0xFF7C766B),
      maxScale: unit,
      seed: 83,
    );

    if (stage >= 2) {
      paintPond(
        canvas,
        center: Offset(w * 0.68, h * 0.85),
        rx: w * 0.14,
        ry: h * 0.03,
        colors: const [Color(0xFF8FE3D6), Color(0xFF49B3AE), Color(0xFF2A8A8C)],
      );
    }

    final grassCount = [3, 8, 13, 18][stage];
    paintGrass(
      canvas,
      size,
      count: grassCount,
      baseY: h * 0.74,
      color: const Color(0xFF6C9A57),
      seed: 91,
    );

    final flowerCount = [0, 3, 9, 16][stage] + data.flowerDensity;
    paintFlowers(
      canvas,
      size,
      count: flowerCount.clamp(0, 38),
      baseY: h * 0.74,
      colors: const [
        Color(0xFFF2B6C6),
        Color(0xFFFFD9A0),
        Color(0xFFB7E3D0),
        Color(0xFFE8BAFF),
      ],
      seed: 97,
    );

    if (complete) {
      final sparkle = Paint()..color = Colors.white.withValues(alpha: 0.6);
      for (var i = 0; i < 12; i++) {
        final x = w * (0.04 + rnd(i * 41 + 3) * 0.92);
        final y = horizon + rnd(i * 57 + 9) * (shoreTop - horizon);
        final twinkle = 0.2 + (math.sin(phase * math.pi * 2 + i) + 1) * 0.2;
        canvas.drawCircle(
          Offset(x, y),
          1.2,
          sparkle..color = Colors.white.withValues(alpha: twinkle),
        );
      }
      final bird = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFF213A44).withValues(alpha: 0.6);
      for (var i = 0; i < 3; i++) {
        final cx = w * (0.3 + i * 0.1);
        final cy = h * (0.16 + i * 0.03);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx - 4, cy), width: 9, height: 5),
          math.pi,
          math.pi * 0.9,
          false,
          bird,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx + 5, cy), width: 9, height: 5),
          math.pi,
          math.pi * 0.9,
          false,
          bird,
        );
      }
    }
  }
}
