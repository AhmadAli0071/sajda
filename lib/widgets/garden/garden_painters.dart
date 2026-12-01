import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/garden.dart';

enum GardenBackdrop { dunes, mountains, coast, forest, meadow, orchard, valley }

enum GardenWater { none, pond, ice, stream, sea }

enum GardenTreeStyle { palm, pine, broadleaf, fruit, desert }

enum GardenBirdStyle { gull, dove, falcon, songbird, eagle }

enum GardenAnimalStyle { camel, goat, deer, sheep, horse }

class GardenTheme {
  final GardenBackdrop backdrop;
  final GardenWater water;
  final GardenTreeStyle tree;
  final GardenBirdStyle bird;
  final GardenAnimalStyle? animal;
  final List<Color> sky;
  final List<Color> ground;
  final List<Color> canopy;
  final List<Color> flowers;
  final Color sun;
  final Color path;
  final Color waterColor;
  final Color trunk;
  final bool stars;
  final bool clouds;
  final bool snow;
  final bool aurora;
  final double groundTop;
  final Offset sunAt;

  const GardenTheme({
    required this.backdrop,
    required this.water,
    required this.tree,
    required this.bird,
    required this.animal,
    required this.sky,
    required this.ground,
    required this.canopy,
    required this.flowers,
    required this.sun,
    required this.path,
    required this.waterColor,
    required this.trunk,
    this.stars = false,
    this.clouds = false,
    this.snow = false,
    this.aurora = false,
    this.groundTop = 0.66,
    this.sunAt = const Offset(0.72, 0.26),
  });
}

GardenTheme gardenThemeFor(String worldId) {
  switch (worldId) {
    case 'snow_garden':
      return _snowTheme;
    case 'orchard_garden':
      return _orchardTheme;
    case 'coastal_garden':
      return _coastalTheme;
    case 'peace_garden':
      return _peaceTheme;
    case 'desert_garden':
      return _desertTheme;
    case 'mountain_garden':
      return _mountainTheme;
    case 'emerald_forest':
      return _forestTheme;
    case 'meadow_garden':
      return _meadowTheme;
    case 'valley_garden':
      return _valleyTheme;
    case 'oasis_garden':
    default:
      return _oasisTheme;
  }
}

const _oasisTheme = GardenTheme(
  backdrop: GardenBackdrop.dunes,
  water: GardenWater.pond,
  tree: GardenTreeStyle.palm,
  bird: GardenBirdStyle.falcon,
  animal: null,
  sky: [
    Color(0xFF201A4A),
    Color(0xFF7A5478),
    Color(0xFFE8A06C),
    Color(0xFFF6D5A2),
  ],
  ground: [Color(0xFFD9A468), Color(0xFFB77B45), Color(0xFF7C4F2C)],
  canopy: [Color(0xFF2F8A4F), Color(0xFF3FA46A), Color(0xFF246B42)],
  flowers: [
    Color(0xFFFFB3BA),
    Color(0xFFFFD166),
    Color(0xFFE8BAFF),
    Color(0xFFFF8FA3),
  ],
  sun: Color(0xFFFFE3AA),
  path: Color(0xFFE7C08A),
  waterColor: Color(0xFF3EB7B0),
  trunk: Color(0xFF6B4A2A),
  stars: true,
  groundTop: 0.64,
  sunAt: Offset(0.73, 0.29),
);

const _snowTheme = GardenTheme(
  backdrop: GardenBackdrop.mountains,
  water: GardenWater.ice,
  tree: GardenTreeStyle.pine,
  bird: GardenBirdStyle.dove,
  animal: null,
  sky: [
    Color(0xFF17233D),
    Color(0xFF4C7197),
    Color(0xFFB9D4E8),
    Color(0xFFEFF6FB),
  ],
  ground: [Color(0xFFF8FCFF), Color(0xFFDCEAF5), Color(0xFFB9CEE0)],
  canopy: [Color(0xFF2D5A4A), Color(0xFF376552), Color(0xFF264C40)],
  flowers: [Color(0xFFE6F2FF), Color(0xFFC7DDF5), Color(0xFFF3E6F5)],
  sun: Color(0xFFFFF4E0),
  path: Color(0xFFD6E4EF),
  waterColor: Color(0xFFB7D8EA),
  trunk: Color(0xFF51341F),
  stars: true,
  snow: true,
  groundTop: 0.67,
  sunAt: Offset(0.27, 0.25),
);

const _orchardTheme = GardenTheme(
  backdrop: GardenBackdrop.orchard,
  water: GardenWater.none,
  tree: GardenTreeStyle.fruit,
  bird: GardenBirdStyle.songbird,
  animal: null,
  sky: [Color(0xFF4D8FC4), Color(0xFF8FC2E0), Color(0xFFE5F2E8)],
  ground: [Color(0xFF7FB56A), Color(0xFF4F8E52), Color(0xFF2E603A)],
  canopy: [Color(0xFF3F8F55), Color(0xFF54A864), Color(0xFF2F7445)],
  flowers: [Color(0xFFFFF0F5), Color(0xFFF7C6D9), Color(0xFFFFE1A8)],
  sun: Color(0xFFFFF1C9),
  path: Color(0xFFD9C39A),
  waterColor: Color(0xFF7CC7C0),
  trunk: Color(0xFF6A4528),
  clouds: true,
  groundTop: 0.68,
  sunAt: Offset(0.22, 0.22),
);

const _coastalTheme = GardenTheme(
  backdrop: GardenBackdrop.coast,
  water: GardenWater.sea,
  tree: GardenTreeStyle.palm,
  bird: GardenBirdStyle.gull,
  animal: null,
  sky: [
    Color(0xFF102F4C),
    Color(0xFF2C7C9C),
    Color(0xFF9AD2D8),
    Color(0xFFEFF2DF),
  ],
  ground: [Color(0xFFF0D8A8), Color(0xFFD8B97C), Color(0xFFB08D58)],
  canopy: [Color(0xFF2F8A4F), Color(0xFF47A65F), Color(0xFF246B42)],
  flowers: [
    Color(0xFFF2B6C6),
    Color(0xFFFFD9A0),
    Color(0xFFB7E3D0),
    Color(0xFFE8BAFF),
  ],
  sun: Color(0xFFFFF3CE),
  path: Color(0xFFEBD3A1),
  waterColor: Color(0xFF2FB4B2),
  trunk: Color(0xFF6B4A2A),
  clouds: true,
  groundTop: 0.7,
  sunAt: Offset(0.76, 0.24),
);

const _peaceTheme = GardenTheme(
  backdrop: GardenBackdrop.meadow,
  water: GardenWater.pond,
  tree: GardenTreeStyle.broadleaf,
  bird: GardenBirdStyle.dove,
  animal: null,
  sky: [
    Color(0xFF262650),
    Color(0xFF63609A),
    Color(0xFFC8A9B8),
    Color(0xFFF2DFCF),
  ],
  ground: [Color(0xFF4E8A5C), Color(0xFF2F6240), Color(0xFF1B3D2A)],
  canopy: [Color(0xFF2F7A4B), Color(0xFF3F9660), Color(0xFF25653F)],
  flowers: [
    Color(0xFFF3B6C8),
    Color(0xFFFFD9A0),
    Color(0xFFE8BAFF),
    Color(0xFFFFF0B3),
  ],
  sun: Color(0xFFFFE9C4),
  path: Color(0xFFC8BFA8),
  waterColor: Color(0xFF6DB7C4),
  trunk: Color(0xFF5B3A22),
  stars: true,
  groundTop: 0.65,
  sunAt: Offset(0.7, 0.24),
);

const _desertTheme = GardenTheme(
  backdrop: GardenBackdrop.dunes,
  water: GardenWater.none,
  tree: GardenTreeStyle.desert,
  bird: GardenBirdStyle.falcon,
  animal: GardenAnimalStyle.camel,
  sky: [
    Color(0xFF3C2340),
    Color(0xFFA85B5A),
    Color(0xFFE89B67),
    Color(0xFFF8DDAA),
  ],
  ground: [Color(0xFFE0A561), Color(0xFFC08145), Color(0xFF8A5A31)],
  canopy: [Color(0xFF5C8A4A), Color(0xFF789B55), Color(0xFF456E3A)],
  flowers: [
    Color(0xFFFFB347),
    Color(0xFFE8BAFF),
    Color(0xFFFF7F6A),
    Color(0xFFFFE08A),
  ],
  sun: Color(0xFFFFD38A),
  path: Color(0xFFEBC58C),
  waterColor: Color(0xFF5AC8C0),
  trunk: Color(0xFF7A5230),
  stars: true,
  groundTop: 0.64,
  sunAt: Offset(0.78, 0.27),
);

const _mountainTheme = GardenTheme(
  backdrop: GardenBackdrop.mountains,
  water: GardenWater.stream,
  tree: GardenTreeStyle.pine,
  bird: GardenBirdStyle.eagle,
  animal: GardenAnimalStyle.goat,
  sky: [
    Color(0xFF15294B),
    Color(0xFF4E7FA3),
    Color(0xFFA9CCE0),
    Color(0xFFE9F2EE),
  ],
  ground: [Color(0xFF5E9A64), Color(0xFF357A4C), Color(0xFF1D4A30)],
  canopy: [Color(0xFF246046), Color(0xFF2D7050), Color(0xFF1E5139)],
  flowers: [
    Color(0xFFF7E7A1),
    Color(0xFFB7D9F2),
    Color(0xFFF2B6C6),
    Color(0xFFD6C4F2),
  ],
  sun: Color(0xFFFFF2CF),
  path: Color(0xFFC9B58C),
  waterColor: Color(0xFF6FC5C1),
  trunk: Color(0xFF51341F),
  clouds: true,
  groundTop: 0.68,
  sunAt: Offset(0.24, 0.24),
);

const _forestTheme = GardenTheme(
  backdrop: GardenBackdrop.forest,
  water: GardenWater.stream,
  tree: GardenTreeStyle.broadleaf,
  bird: GardenBirdStyle.songbird,
  animal: GardenAnimalStyle.deer,
  sky: [
    Color(0xFF0B2418),
    Color(0xFF173F2A),
    Color(0xFF265C3B),
    Color(0xFF3B7A4D),
  ],
  ground: [Color(0xFF3C6E45), Color(0xFF25522F), Color(0xFF13331F)],
  canopy: [Color(0xFF1C5130), Color(0xFF24633A), Color(0xFF2B7042)],
  flowers: [
    Color(0xFFE8BAFF),
    Color(0xFFF2E7A1),
    Color(0xFF9FD8B5),
    Color(0xFFF2B6C6),
  ],
  sun: Color(0xFFEFFBE7),
  path: Color(0xFF9C8A63),
  waterColor: Color(0xFF3F8C78),
  trunk: Color(0xFF4A3220),
  groundTop: 0.66,
  sunAt: Offset(0.78, 0.2),
);

const _meadowTheme = GardenTheme(
  backdrop: GardenBackdrop.meadow,
  water: GardenWater.none,
  tree: GardenTreeStyle.broadleaf,
  bird: GardenBirdStyle.songbird,
  animal: GardenAnimalStyle.sheep,
  sky: [Color(0xFF5C9BD1), Color(0xFF9CCAE8), Color(0xFFE8F4E4)],
  ground: [Color(0xFF8FC46B), Color(0xFF5E9C4C), Color(0xFF356F38)],
  canopy: [Color(0xFF3F8F55), Color(0xFF58AC68), Color(0xFF2F7445)],
  flowers: [
    Color(0xFFFFD166),
    Color(0xFFF2B6C6),
    Color(0xFFE8BAFF),
    Color(0xFFFFF0B3),
  ],
  sun: Color(0xFFFFF6D6),
  path: Color(0xFFD7C08A),
  waterColor: Color(0xFF7CC7C0),
  trunk: Color(0xFF5F3D25),
  clouds: true,
  groundTop: 0.67,
  sunAt: Offset(0.8, 0.22),
);

const _valleyTheme = GardenTheme(
  backdrop: GardenBackdrop.valley,
  water: GardenWater.stream,
  tree: GardenTreeStyle.broadleaf,
  bird: GardenBirdStyle.eagle,
  animal: GardenAnimalStyle.horse,
  sky: [
    Color(0xFF2A4B6E),
    Color(0xFF6C9CBF),
    Color(0xFFC7DDE8),
    Color(0xFFF4E8CE),
  ],
  ground: [Color(0xFF6CA35E), Color(0xFF3F7E47), Color(0xFF24532F)],
  canopy: [Color(0xFF367A4A), Color(0xFF4C9258), Color(0xFF28623B)],
  flowers: [
    Color(0xFFFFD9A0),
    Color(0xFFF2B6C6),
    Color(0xFFB7D9F2),
    Color(0xFFE8BAFF),
  ],
  sun: Color(0xFFFFE9B8),
  path: Color(0xFFCDB888),
  waterColor: Color(0xFF5FAEB8),
  trunk: Color(0xFF5A3A22),
  clouds: true,
  groundTop: 0.67,
  sunAt: Offset(0.24, 0.23),
);

GardenWorldPainter createGardenPainter(
  GardenSceneData data, {
  Animation<double>? animation,
  double fixedPhase = 0.38,
}) {
  return GardenWorldPainter(
    data,
    theme: gardenThemeFor(data.worldId),
    animation: animation,
    fixedPhase: fixedPhase,
  );
}

class GardenWorldPainter extends CustomPainter {
  final GardenSceneData data;
  final GardenTheme theme;
  final Animation<double>? _animation;
  final double fixedPhase;

  GardenWorldPainter(
    this.data, {
    required this.theme,
    Animation<double>? animation,
    this.fixedPhase = 0.38,
  }) : _animation = animation,
       super(repaint: animation);

  double get phase => _animation?.value ?? fixedPhase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    _paintSky(canvas, size);
    _paintBackdrop(canvas, size);
    _paintGround(canvas, size);
    _paintWater(canvas, size);
    _paintPath(canvas, size);
    _paintGrass(canvas, size);
    _paintTrees(canvas, size);
    _paintAnimals(canvas, size);
    _paintFlowers(canvas, size);
    _paintBirds(canvas, size);
    if (data.fireflies > 0) _paintFireflies(canvas, size);
    if (data.complete) _paintCompletionSparkles(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GardenWorldPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.theme != theme ||
      oldDelegate.fixedPhase != fixedPhase ||
      oldDelegate._animation != _animation;

  double rnd(int seed) {
    final x = math.sin(seed * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  void _paintSky(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: theme.sky,
          stops: theme.sky.length == 4
              ? const [0.0, 0.38, 0.68, 1.0]
              : null,
        ).createShader(rect),
    );
    if (theme.stars) {
      final paint = Paint()..color = Colors.white.withValues(alpha: 0.7);
      for (var i = 0; i < 22; i++) {
        final x = rnd(i * 7 + 3) * size.width;
        final y = rnd(i * 13 + 9) * size.height * 0.3;
        canvas.drawCircle(Offset(x, y), rnd(i * 5 + 1) + 0.3, paint);
      }
    }
    final sunCenter = Offset(
      size.width * theme.sunAt.dx,
      size.height * theme.sunAt.dy,
    );
    final sunRadius = size.width * 0.045;
    canvas.drawCircle(
      sunCenter,
      sunRadius * 4.2,
      Paint()
        ..color = theme.sun.withValues(alpha: 0.14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, sunRadius * 1.4),
    );
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()..color = theme.sun.withValues(alpha: 0.92),
    );
    if (theme.clouds) {
      for (var i = 0; i < 3; i++) {
        final drift = math.sin(phase * math.pi * 2 + i * 1.7) * 7;
        final x = size.width * (0.12 + rnd(i * 17 + 4) * 0.74) + drift;
        final y = size.height * (0.12 + rnd(i * 23 + 8) * 0.1);
        final s = 0.8 + rnd(i * 31 + 2) * 0.5;
        final paint = Paint()..color = Colors.white.withValues(alpha: 0.45);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, y),
            width: 86 * s,
            height: 24 * s,
          ),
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
  }

  void _paintBackdrop(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final groundTop = h * theme.groundTop;
    switch (theme.backdrop) {
      case GardenBackdrop.dunes:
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
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.ground[0].withValues(alpha: 0.8),
                theme.ground[1],
              ],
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
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [theme.ground[1], theme.ground[2]],
            ).createShader(Rect.fromLTWH(0, h * 0.57, w, h * 0.14)),
        );
      case GardenBackdrop.mountains:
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
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [theme.ground[0].withValues(alpha: 0.55), theme.ground[2]],
            ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.34)),
        );
        final cap = Paint()..color = const Color(0xFFF4FAFF).withValues(alpha: 0.85);
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.12, h * 0.43)
            ..lineTo(w * 0.17, h * 0.49)
            ..lineTo(w * 0.2, h * 0.465)
            ..lineTo(w * 0.24, h * 0.5)
            ..lineTo(w * 0.28, h * 0.58)
            ..lineTo(w * 0.22, h * 0.52)
            ..lineTo(w * 0.17, h * 0.535)
            ..close(),
          cap,
        );
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.46, h * 0.34)
            ..lineTo(w * 0.53, h * 0.43)
            ..lineTo(w * 0.58, h * 0.4)
            ..lineTo(w * 0.66, h * 0.56)
            ..lineTo(w * 0.58, h * 0.47)
            ..lineTo(w * 0.51, h * 0.48)
            ..close(),
          cap,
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
          Paint()..color = theme.ground[2].withValues(alpha: 0.85),
        );
      case GardenBackdrop.coast:
        final horizon = h * 0.42;
        final seaRect = Rect.fromLTWH(0, horizon, w, groundTop - horizon);
        canvas.drawRect(
          seaRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.waterColor.withValues(alpha: 0.75),
                theme.waterColor,
                theme.waterColor.withValues(alpha: 0.7),
              ],
            ).createShader(seaRect),
        );
        canvas.drawLine(
          Offset(0, horizon),
          Offset(w, horizon),
          Paint()
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.35),
        );
        for (var i = 0; i < 7; i++) {
          final y = horizon + (groundTop - horizon) * (0.18 + i * 0.11);
          final offset = math.sin(phase * math.pi * 2 + i) * 6;
          final wave = Path()..moveTo(-10 + offset, y);
          for (var x = 0.0; x < w + 20; x += 26) {
            wave.quadraticBezierTo(x + 6.5, y - 2.4, x + 13, y);
            wave.quadraticBezierTo(x + 19.5, y + 2.4, x + 26, y);
          }
          canvas.drawPath(
            wave,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = Colors.white.withValues(alpha: 0.28),
          );
        }
      case GardenBackdrop.forest:
        final canopyPaint = Paint()..color = theme.canopy[2];
        for (var i = 0; i < 9; i++) {
          canvas.drawCircle(
            Offset(w * (i / 8), groundTop - h * (0.06 + rnd(i * 7) * 0.14)),
            w * (0.1 + rnd(i * 11) * 0.06),
            canopyPaint,
          );
        }
        final light = Paint()
          ..color = const Color(0xFFEFFBE7).withValues(alpha: 0.07);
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
      case GardenBackdrop.meadow:
        final farHill = Path()
          ..moveTo(0, h * 0.6)
          ..quadraticBezierTo(w * 0.22, h * 0.52, w * 0.48, h * 0.6)
          ..quadraticBezierTo(w * 0.74, h * 0.68, w, h * 0.57)
          ..lineTo(w, groundTop)
          ..lineTo(0, groundTop)
          ..close();
        canvas.drawPath(
          farHill,
          Paint()..color = theme.canopy[2].withValues(alpha: 0.5),
        );
        final nearHill = Path()
          ..moveTo(0, h * 0.66)
          ..quadraticBezierTo(w * 0.3, h * 0.6, w * 0.58, h * 0.67)
          ..quadraticBezierTo(w * 0.82, h * 0.72, w, h * 0.64)
          ..lineTo(w, groundTop)
          ..lineTo(0, groundTop)
          ..close();
        canvas.drawPath(
          nearHill,
          Paint()..color = theme.canopy[1].withValues(alpha: 0.4),
        );
      case GardenBackdrop.orchard:
        final hedge = Paint()..color = theme.canopy[2].withValues(alpha: 0.7);
        for (var i = 0; i < 11; i++) {
          canvas.drawCircle(
            Offset(w * (i / 10), groundTop - 4),
            w * 0.055,
            hedge,
          );
        }
        final fence = Paint()
          ..strokeWidth = 1.1
          ..color = theme.trunk.withValues(alpha: 0.7);
        for (var i = 0; i < 9; i++) {
          final x = w * (0.06 + i * 0.11);
          canvas.drawLine(
            Offset(x, groundTop - 18),
            Offset(x, groundTop - 2),
            fence,
          );
        }
        canvas.drawLine(
          Offset(w * 0.06, groundTop - 12),
          Offset(w * 0.94, groundTop - 12),
          fence,
        );
      case GardenBackdrop.valley:
        final ridge = Path()
          ..moveTo(0, h * 0.55)
          ..lineTo(w * 0.18, h * 0.4)
          ..lineTo(w * 0.38, h * 0.58)
          ..lineTo(w * 0.58, h * 0.36)
          ..lineTo(w * 0.8, h * 0.56)
          ..lineTo(w, h * 0.46)
          ..lineTo(w, groundTop)
          ..lineTo(0, groundTop)
          ..close();
        canvas.drawPath(
          ridge,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [theme.ground[0].withValues(alpha: 0.5), theme.ground[2]],
            ).createShader(Rect.fromLTWH(0, h * 0.36, w, h * 0.34)),
        );
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.18, h * 0.4)
            ..lineTo(w * 0.23, h * 0.46)
            ..lineTo(w * 0.28, h * 0.43)
            ..lineTo(w * 0.38, h * 0.58)
            ..lineTo(w * 0.3, h * 0.5)
            ..lineTo(w * 0.24, h * 0.51)
            ..close(),
          Paint()..color = const Color(0xFFF4FAFF).withValues(alpha: 0.8),
        );
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.58, h * 0.36)
            ..lineTo(w * 0.64, h * 0.43)
            ..lineTo(w * 0.69, h * 0.4)
            ..lineTo(w * 0.8, h * 0.56)
            ..lineTo(w * 0.71, h * 0.47)
            ..lineTo(w * 0.65, h * 0.48)
            ..close(),
          Paint()..color = const Color(0xFFF4FAFF).withValues(alpha: 0.8),
        );
    }
  }

  void _paintGround(Canvas canvas, Size size) {
    final top = size.height * theme.groundTop;
    final rect = Rect.fromLTWH(0, top, size.width, size.height - top);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: theme.ground,
        ).createShader(rect),
    );
  }

  void _paintWater(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final groundTop = h * theme.groundTop;
    switch (theme.water) {
      case GardenWater.none:
        return;
      case GardenWater.sea:
        return;
      case GardenWater.pond:
      case GardenWater.ice:
        final center = Offset(w * 0.64, h * 0.86);
        final rx = w * 0.23;
        final ry = h * 0.045;
        final rect = Rect.fromCenter(
          center: center,
          width: rx * 2,
          height: ry * 2,
        );
        canvas.drawOval(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.waterColor.withValues(alpha: 0.9),
                theme.waterColor,
                theme.waterColor.withValues(alpha: 0.65),
              ],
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
          final width = rx * (0.42 - i * 0.08);
          final y = center.dy - ry * 0.18 + i * ry * 0.34;
          canvas.drawLine(
            Offset(center.dx - width + offset, y),
            Offset(center.dx + width + offset, y),
            shine,
          );
        }
        if (theme.water == GardenWater.ice) {
          canvas.drawPath(
            Path()
              ..moveTo(center.dx - rx * 0.7, center.dy)
              ..lineTo(center.dx - rx * 0.2, center.dy - ry * 0.2)
              ..lineTo(center.dx + rx * 0.25, center.dy + ry * 0.1)
              ..lineTo(center.dx + rx * 0.7, center.dy - ry * 0.1),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.9
              ..color = theme.waterColor.withValues(alpha: 0.55),
          );
        }
      case GardenWater.stream:
        final path = Path()
          ..moveTo(w * 0.32, groundTop - 2)
          ..cubicTo(w * 0.24, h * 0.78, w * 0.38, h * 0.86, w * 0.28, h);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.03
            ..strokeCap = StrokeCap.round
            ..color = theme.waterColor.withValues(alpha: 0.8),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.006
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.28),
        );
    }
  }

  void _paintPath(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final top = h * (theme.groundTop + 0.02);
    final bottomHalf = w * 0.075;
    final topHalf = w * 0.012;
    final path = Path()
      ..moveTo(w * 0.5 - bottomHalf, h)
      ..quadraticBezierTo(
        w * 0.5 - bottomHalf * 0.45,
        h * 0.82,
        w * 0.5 - topHalf,
        top,
      )
      ..lineTo(w * 0.5 + topHalf, top)
      ..quadraticBezierTo(
        w * 0.5 + bottomHalf * 0.45,
        h * 0.82,
        w * 0.5 + bottomHalf,
        h,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = theme.path.withValues(alpha: 0.9),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    final stone = Paint()..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < 7; i++) {
      final t = i / 7;
      final y = top + (h - top) * t;
      final spread = w * (0.012 + t * 0.063);
      canvas.drawLine(
        Offset(w * 0.5 - spread, y),
        Offset(w * 0.5 + spread, y),
        stone,
      );
    }
  }

  void _paintGrass(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = theme.ground[0].withValues(alpha: 0.65);
    for (var i = 0; i < 26; i++) {
      final x = size.width * (0.03 + rnd(i * 11 + 3) * 0.94);
      final y =
          size.height * theme.groundTop +
          rnd(i * 17 + 7) * size.height * (1 - theme.groundTop);
      final sway = math.sin(phase * math.pi * 2 + i) * 1.4;
      canvas.drawLine(Offset(x, y), Offset(x - 2 + sway, y - 5), paint);
      canvas.drawLine(Offset(x, y), Offset(x + sway, y - 7), paint);
      canvas.drawLine(Offset(x, y), Offset(x + 2 + sway, y - 4), paint);
    }
  }

  void _paintTrees(Canvas canvas, Size size) {
    const slots = [
      Offset(0.10, 0.69),
      Offset(0.90, 0.69),
      Offset(0.24, 0.67),
      Offset(0.76, 0.67),
      Offset(0.34, 0.71),
      Offset(0.66, 0.71),
      Offset(0.06, 0.76),
      Offset(0.94, 0.76),
      Offset(0.18, 0.74),
      Offset(0.82, 0.74),
    ];
    final count = data.trees.clamp(0, slots.length);
    final w = size.width;
    final h = size.height;
    final unitScale = w / 360;
    for (var i = 0; i < count; i++) {
      final slot = slots[i];
      final x = (slot.dx * w + (rnd(i * 13 + 3) - 0.5) * 10).clamp(
        18.0,
        w - 18,
      );
      final y = slot.dy * h;
      final scale = unitScale * (0.75 + (slot.dy - 0.66) * 1.4);
      final sway = math.sin(phase * math.pi * 2 + i) * 1.4;
      switch (theme.tree) {
        case GardenTreeStyle.palm:
          _paintPalm(canvas, Offset(x, y), scale, sway: sway);
        case GardenTreeStyle.pine:
          _paintPine(
            canvas,
            Offset(x, y),
            scale,
            snow: theme.snow,
            sway: sway * 0.6,
          );
        case GardenTreeStyle.broadleaf:
          _paintTree(canvas, Offset(x, y), scale, seed: i * 5);
        case GardenTreeStyle.fruit:
          _paintTree(canvas, Offset(x, y), scale, blossoms: true, seed: i * 7);
        case GardenTreeStyle.desert:
          _paintTree(
            canvas,
            Offset(x, y),
            scale * 0.9,
            blossoms: false,
            seed: i * 9,
          );
          _paintCactus(
            canvas,
            Offset(x + 16 * unitScale, y + 4),
            scale * 0.55,
          );
      }
    }
  }

  void _paintFlowers(Canvas canvas, Size size) {
    const slots = [
      Offset(0.08, 0.88),
      Offset(0.18, 0.86),
      Offset(0.28, 0.89),
      Offset(0.38, 0.87),
      Offset(0.62, 0.88),
      Offset(0.72, 0.86),
      Offset(0.82, 0.89),
      Offset(0.92, 0.87),
      Offset(0.05, 0.95),
      Offset(0.15, 0.93),
      Offset(0.25, 0.96),
      Offset(0.35, 0.94),
      Offset(0.65, 0.94),
      Offset(0.75, 0.96),
      Offset(0.85, 0.93),
    ];
    final count = data.flowers.clamp(0, slots.length);
    final w = size.width;
    final h = size.height;
    final unitScale = w / 360;
    for (var i = 0; i < count; i++) {
      final slot = slots[i];
      final x = slot.dx * w + (rnd(i * 19 + 4) - 0.5) * 8;
      final y = slot.dy * h;
      final sway = math.sin(phase * math.pi * 2 + i * 1.3) * 1.2;
      _paintFlower(
        canvas,
        Offset(x + sway, y),
        unitScale * (0.7 + rnd(i * 7 + 6) * 0.5),
        petal: theme.flowers[i % theme.flowers.length],
      );
    }
  }

  void _paintBirds(Canvas canvas, Size size) {
    final count = data.birds.clamp(0, 5);
    final w = size.width;
    final h = size.height;
    final unitScale = w / 360;
    for (var i = 0; i < count; i++) {
      final baseX = w * (0.14 + i * 0.18);
      final drift = math.sin(phase * math.pi * 2 + i * 0.9) * w * 0.035;
      final baseY = h * (0.16 + (i % 3) * 0.06) + math.cos(phase * math.pi * 2 + i) * 3;
      final scale = unitScale * (0.7 + (i % 2) * 0.2);
      final flap = math.sin(phase * math.pi * 2 * 2 + i);
      _paintBird(canvas, Offset(baseX + drift, baseY), scale, flap);
    }
  }

  void _paintAnimals(Canvas canvas, Size size) {
    const slots = [
      Offset(0.16, 0.82),
      Offset(0.84, 0.83),
      Offset(0.30, 0.79),
    ];
    final count = data.animals.clamp(0, slots.length);
    final w = size.width;
    final h = size.height;
    final unitScale = w / 360;
    for (var i = 0; i < count; i++) {
      final slot = slots[i];
      final x = slot.dx * w;
      final y = slot.dy * h;
      final scale = unitScale * (0.85 + rnd(i * 9) * 0.2);
      final step = math.sin(phase * math.pi * 2 + i) * 1.5;
      _paintAnimal(
        canvas,
        theme.animal ?? GardenAnimalStyle.sheep,
        Offset(x + step, y),
        scale,
        i,
      );
    }
  }

  void _paintPalm(
    Canvas canvas,
    Offset base,
    double scale, {
    double sway = 0,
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
        ..color = theme.trunk,
    );
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * scale
        ..strokeCap = StrokeCap.round
        ..color = theme.trunk.withValues(alpha: 0.65),
    );
    final frond = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1 * scale
      ..strokeCap = StrokeCap.round
      ..color = theme.canopy[0];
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
  }

  void _paintPine(
    Canvas canvas,
    Offset base,
    double scale, {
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
      Paint()..color = theme.trunk,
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
      canvas.drawPath(path, Paint()..color = theme.canopy[layer % 2]);
      if (snow) {
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(base.dx - half * 0.55, y - 5 * scale)
            ..lineTo(base.dx + half * 0.55, y - 5 * scale)
            ..close(),
          Paint()..color = const Color(0xFFF6FBFF).withValues(alpha: 0.92),
        );
      }
    }
  }

  void _paintTree(
    Canvas canvas,
    Offset base,
    double scale, {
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
      Paint()..color = theme.trunk,
    );
    final center = Offset(base.dx, base.dy - 42 * scale);
    canvas.drawCircle(center, 18 * scale, Paint()..color = theme.canopy[0]);
    canvas.drawCircle(
      Offset(center.dx - 12 * scale, center.dy + 7 * scale),
      12.5 * scale,
      Paint()..color = theme.canopy[1],
    );
    canvas.drawCircle(
      Offset(center.dx + 12 * scale, center.dy + 6 * scale),
      11.5 * scale,
      Paint()..color = theme.canopy[2],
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

  void _paintCactus(Canvas canvas, Offset base, double scale) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * scale
      ..strokeCap = StrokeCap.round
      ..color = theme.canopy[2];
    canvas.drawLine(
      Offset(base.dx, base.dy),
      Offset(base.dx, base.dy - 22 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(base.dx, base.dy - 14 * scale),
      Offset(base.dx - 7 * scale, base.dy - 14 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(base.dx - 7 * scale, base.dy - 14 * scale),
      Offset(base.dx - 7 * scale, base.dy - 20 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(base.dx, base.dy - 9 * scale),
      Offset(base.dx + 6 * scale, base.dy - 9 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(base.dx + 6 * scale, base.dy - 9 * scale),
      Offset(base.dx + 6 * scale, base.dy - 16 * scale),
      paint,
    );
  }

  void _paintFlower(
    Canvas canvas,
    Offset base,
    double scale, {
    required Color petal,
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
    canvas.drawCircle(head, 1.4 * scale, Paint()..color = const Color(0xFFFFE082));
  }

  void _paintBird(Canvas canvas, Offset center, double scale, double flap) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * scale
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF26343C).withValues(alpha: 0.72);
    final wingLift = 5 * scale * flap;
    switch (theme.bird) {
      case GardenBirdStyle.gull:
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - 7 * scale, center.dy)
            ..quadraticBezierTo(
              center.dx - 3 * scale,
              center.dy - wingLift,
              center.dx,
              center.dy,
            )
            ..quadraticBezierTo(
              center.dx + 3 * scale,
              center.dy - wingLift,
              center.dx + 7 * scale,
              center.dy,
            ),
          paint,
        );
      case GardenBirdStyle.dove:
        canvas.drawOval(
          Rect.fromCenter(
            center: center,
            width: 8 * scale,
            height: 4 * scale,
          ),
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - 2 * scale, center.dy)
            ..quadraticBezierTo(
              center.dx - 8 * scale,
              center.dy - wingLift,
              center.dx - 12 * scale,
              center.dy - 2 * scale,
            )
            ..quadraticBezierTo(
              center.dx - 6 * scale,
              center.dy + 2 * scale,
              center.dx - 2 * scale,
              center.dy,
            ),
          Paint()..color = Colors.white.withValues(alpha: 0.88),
        );
        canvas.drawPath(
          Path()
            ..moveTo(center.dx + 2 * scale, center.dy)
            ..quadraticBezierTo(
              center.dx + 8 * scale,
              center.dy - wingLift,
              center.dx + 12 * scale,
              center.dy - 2 * scale,
            )
            ..quadraticBezierTo(
              center.dx + 6 * scale,
              center.dy + 2 * scale,
              center.dx + 2 * scale,
              center.dy,
            ),
          Paint()..color = Colors.white.withValues(alpha: 0.88),
        );
      case GardenBirdStyle.falcon:
      case GardenBirdStyle.eagle:
        final span = theme.bird == GardenBirdStyle.eagle ? 10.0 : 8.0;
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - span * scale, center.dy + 1 * scale)
            ..quadraticBezierTo(
              center.dx - 4 * scale,
              center.dy - wingLift,
              center.dx,
              center.dy,
            )
            ..quadraticBezierTo(
              center.dx + 4 * scale,
              center.dy - wingLift,
              center.dx + span * scale,
              center.dy + 1 * scale,
            ),
          paint,
        );
        canvas.drawCircle(
          center,
          1.5 * scale,
          Paint()..color = const Color(0xFF26343C).withValues(alpha: 0.72),
        );
      case GardenBirdStyle.songbird:
        canvas.drawOval(
          Rect.fromCenter(
            center: center,
            width: 6 * scale,
            height: 4 * scale,
          ),
          Paint()..color = const Color(0xFF5D4037).withValues(alpha: 0.85),
        );
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - 1 * scale, center.dy)
            ..quadraticBezierTo(
              center.dx - 6 * scale,
              center.dy - wingLift,
              center.dx - 9 * scale,
              center.dy,
            )
            ..quadraticBezierTo(
              center.dx - 5 * scale,
              center.dy + 2 * scale,
              center.dx - 1 * scale,
              center.dy,
            ),
          paint,
        );
    }
  }

  void _paintAnimal(
    Canvas canvas,
    GardenAnimalStyle style,
    Offset base,
    double scale,
    int index,
  ) {
    final body = Paint()..color = _animalColor(style);
    final dark = Paint()..color = _animalColor(style).withValues(alpha: 0.7);
    final legPaint = Paint()
      ..strokeWidth = 1.6 * scale
      ..strokeCap = StrokeCap.round
      ..color = _animalColor(style).withValues(alpha: 0.8);
    switch (style) {
      case GardenAnimalStyle.camel:
        canvas.drawOval(
          Rect.fromCenter(
            center: base - Offset(0, 10 * scale),
            width: 26 * scale,
            height: 10 * scale,
          ),
          body,
        );
        canvas.drawCircle(base - Offset(0, 14 * scale), 5 * scale, dark);
        canvas.drawCircle(base + Offset(8 * scale, -14 * scale), 5 * scale, dark);
        canvas.drawLine(
          base + Offset(10 * scale, -14 * scale),
          base + Offset(15 * scale, -22 * scale),
          legPaint,
        );
        canvas.drawCircle(
          base + Offset(16 * scale, -23 * scale),
          3 * scale,
          body,
        );
        for (var i = 0; i < 4; i++) {
          final dx = (-9 + i * 6) * scale;
          canvas.drawLine(
            base + Offset(dx, -6 * scale),
            base + Offset(dx, 4 * scale),
            legPaint,
          );
        }
      case GardenAnimalStyle.goat:
        canvas.drawOval(
          Rect.fromCenter(
            center: base - Offset(0, 8 * scale),
            width: 20 * scale,
            height: 9 * scale,
          ),
          body,
        );
        canvas.drawCircle(base + Offset(10 * scale, -14 * scale), 4 * scale, dark);
        canvas.drawPath(
          Path()
            ..moveTo(base.dx + 9 * scale, base.dy - 17 * scale)
            ..quadraticBezierTo(
              base.dx + 6 * scale,
              base.dy - 23 * scale,
              base.dx + 11 * scale,
              base.dy - 22 * scale,
            ),
          legPaint,
        );
        for (var i = 0; i < 4; i++) {
          final dx = (-7 + i * 5) * scale;
          canvas.drawLine(
            base + Offset(dx, -5 * scale),
            base + Offset(dx, 4 * scale),
            legPaint,
          );
        }
      case GardenAnimalStyle.deer:
        canvas.drawOval(
          Rect.fromCenter(
            center: base - Offset(0, 9 * scale),
            width: 22 * scale,
            height: 9 * scale,
          ),
          body,
        );
        canvas.drawLine(
          base + Offset(8 * scale, -12 * scale),
          base + Offset(13 * scale, -21 * scale),
          legPaint,
        );
        canvas.drawCircle(base + Offset(14 * scale, -22 * scale), 3.5 * scale, body);
        final antler = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * scale
          ..color = const Color(0xFF8D6E63);
        canvas.drawLine(
          base + Offset(14 * scale, -25 * scale),
          base + Offset(11 * scale, -31 * scale),
          antler,
        );
        canvas.drawLine(
          base + Offset(12 * scale, -28 * scale),
          base + Offset(8 * scale, -27 * scale),
          antler,
        );
        canvas.drawLine(
          base + Offset(14 * scale, -25 * scale),
          base + Offset(17 * scale, -30 * scale),
          antler,
        );
        for (var i = 0; i < 4; i++) {
          final dx = (-8 + i * 5) * scale;
          canvas.drawLine(
            base + Offset(dx, -5 * scale),
            base + Offset(dx, 4 * scale),
            legPaint,
          );
        }
      case GardenAnimalStyle.sheep:
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(
            base +
                Offset(
                  (-7 + i * 4) * scale,
                  -10 * scale - (i.isEven ? 2 : 0) * scale,
                ),
            5 * scale,
            Paint()
              ..color = const Color(0xFFF5F0E6).withValues(alpha: 0.95),
          );
        }
        canvas.drawCircle(
          base + Offset(13 * scale, -12 * scale),
          4 * scale,
          Paint()..color = const Color(0xFF4E4039),
        );
        for (var i = 0; i < 4; i++) {
          final dx = (-6 + i * 4) * scale;
          canvas.drawLine(
            base + Offset(dx, -5 * scale),
            base + Offset(dx, 3 * scale),
            legPaint,
          );
        }
      case GardenAnimalStyle.horse:
        canvas.drawOval(
          Rect.fromCenter(
            center: base - Offset(0, 10 * scale),
            width: 25 * scale,
            height: 10 * scale,
          ),
          body,
        );
        canvas.drawLine(
          base + Offset(9 * scale, -13 * scale),
          base + Offset(14 * scale, -22 * scale),
          legPaint,
        );
        canvas.drawCircle(base + Offset(15 * scale, -23 * scale), 3.5 * scale, body);
        canvas.drawPath(
          Path()
            ..moveTo(base.dx + 12 * scale, base.dy - 26 * scale)
            ..quadraticBezierTo(
              base.dx + 8 * scale,
              base.dy - 28 * scale,
              base.dx + 11 * scale,
              base.dy - 18 * scale,
            ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * scale
            ..color = const Color(0xFF3E2723),
        );
        final tail = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * scale
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF3E2723);
        canvas.drawPath(
          Path()
            ..moveTo(base.dx - 12 * scale, base.dy - 12 * scale)
            ..quadraticBezierTo(
              base.dx - 19 * scale,
              base.dy - 16 * scale,
              base.dx - 18 * scale,
              base.dy - 6 * scale,
            ),
          tail,
        );
        for (var i = 0; i < 4; i++) {
          final dx = (-8 + i * 5) * scale;
          canvas.drawLine(
            base + Offset(dx, -6 * scale),
            base + Offset(dx, 4 * scale),
            legPaint,
          );
        }
    }
  }

  Color _animalColor(GardenAnimalStyle style) {
    switch (style) {
      case GardenAnimalStyle.camel:
        return const Color(0xFFC08A4E);
      case GardenAnimalStyle.goat:
        return const Color(0xFF8D7B68);
      case GardenAnimalStyle.deer:
        return const Color(0xFF9C6B43);
      case GardenAnimalStyle.sheep:
        return const Color(0xFFF5F0E6);
      case GardenAnimalStyle.horse:
        return const Color(0xFF6D4C41);
    }
  }

  void _paintFireflies(Canvas canvas, Size size) {
    final count = data.fireflies.clamp(0, gardenMaxFireflies);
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
