import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/theme/sky_theme.dart';

/// Full-screen sky for [palette], light gathered at [horizonY]. The caller
/// animates [palette] so the sky and the text over it change together.
class SkyBackground extends StatelessWidget {
  final SkyPalette palette;
  final double horizonY;
  final Widget child;

  const SkyBackground({
    super.key,
    required this.palette,
    required this.horizonY,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _SkyPainter(palette, horizonY), child: child);
  }
}

/// Animates between palettes for [TweenAnimationBuilder].
class SkyTween extends Tween<SkyPalette> {
  SkyTween({required SkyPalette end}) : super(begin: end, end: end);

  @override
  SkyPalette lerp(double t) => SkyPalette.lerp(begin!, end!, t);
}

class _SkyPainter extends CustomPainter {
  final SkyPalette sky;
  final double horizonY;

  _SkyPainter(this.sky, this.horizonY);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final h = (horizonY / size.height).clamp(0.2, 0.95);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            sky.top,
            Color.lerp(sky.top, sky.horizon, 0.28)!,
            sky.horizon,
            // The land starts right at the horizon line, in the light it
            // catches there, and settles into its own colour below.
            sky.groundStart,
            sky.ground,
            sky.deep,
          ],
          stops: [
            0,
            h * 0.62,
            h,
            math.min(h + 0.012, 1),
            math.min(h + 0.13, 1),
            1,
          ],
        ).createShader(rect),
    );

    if (sky.stars == 0 || sky.starOpacity == 0) return;
    // Seeded, so the stars stay put between frames and visits.
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < sky.stars; i++) {
      final x = random.nextDouble() * size.width;
      // Denser towards the top, fading out before the horizon glow.
      final y = math.pow(random.nextDouble(), 1.7) * horizonY * 0.78;
      final radius = 0.4 + random.nextDouble() * 1.0;
      final alpha = sky.starOpacity * (0.25 + random.nextDouble() * 0.75);
      paint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y.toDouble()), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.horizonY != horizonY ||
      old.sky.top != sky.top ||
      old.sky.horizon != sky.horizon ||
      old.sky.ground != sky.ground ||
      old.sky.groundStart != sky.groundStart ||
      old.sky.deep != sky.deep ||
      old.sky.stars != sky.stars ||
      old.sky.starOpacity != sky.starOpacity;
}
