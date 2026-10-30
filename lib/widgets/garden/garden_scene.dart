import 'package:flutter/material.dart';

import '../../models/garden.dart';
import 'garden_painters.dart';

/// Procedurally rendered Garden environment.
///
/// The painter listens to the controller directly (via `CustomPainter.repaint`)
/// so animated scenery never rebuilds widget trees every frame. When
/// [animate] is false the scene is rendered at a fixed phase, which makes
/// exports deterministic.
class GardenScene extends StatefulWidget {
  final GardenWorld world;
  final GardenSceneData data;
  final bool animate;
  final double staticPhase;

  const GardenScene({
    super.key,
    required this.world,
    required this.data,
    this.animate = true,
    this.staticPhase = 0.38,
  });

  @override
  State<GardenScene> createState() => _GardenSceneState();
}

class _GardenSceneState extends State<GardenScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  bool get _shouldAnimate => widget.animate && !_reduceMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    if (widget.animate) _controller.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _reduceMotion = reduceMotion;
    if (_shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(covariant GardenScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.world.nameEn,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: createGardenPainter(
            widget.data,
            animation: _shouldAnimate ? _controller : null,
            fixedPhase: widget.staticPhase,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
