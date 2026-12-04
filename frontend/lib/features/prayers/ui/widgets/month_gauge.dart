import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';

/// Circular gauge of prayers marked this month against the month's goal.
class MonthGauge extends StatelessWidget {
  final double size;
  final int total;
  final int goal;
  final double progress;
  final VoidCallback onTap;

  const MonthGauge({
    super.key,
    required this.size,
    required this.total,
    required this.goal,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.76;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _GaugePainter(
            progress: progress,
            minLabel: '0',
            maxLabel: '$goal',
          ),
          child: Center(
            child: Container(
              width: inner,
              height: inner,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x264A86C7),
                    blurRadius: 36,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: inner * 0.12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$total',
                            style: TextStyle(
                              fontSize: inner * 0.34,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                              height: 1,
                              letterSpacing: -1.5,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: inner * 0.05),
                            child: Text(
                              ' / $goal',
                              style: TextStyle(
                                fontSize: inner * 0.1,
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: inner * 0.07),
                    Text(
                      'Prayers',
                      style: TextStyle(
                        fontSize: inner * 0.075,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                    Text(
                      'this month',
                      style: TextStyle(
                        fontSize: inner * 0.075,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  static const double _start = math.pi * 5 / 6;
  static const double _sweep = math.pi * 4 / 3;
  static const double _stroke = 8;

  final double progress;
  final String minLabel;
  final String maxLabel;

  _GaugePainter({
    required this.progress,
    required this.minLabel,
    required this.maxLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _stroke) / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..color = AppColors.track,
    );

    final value = progress.clamp(0.0, 1.0);
    if (value > 0) {
      final sweep = _sweep * value;

      canvas.drawArc(
        rect,
        _start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke + 10
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF8CCBF4).withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );

      final shader = const SweepGradient(
        startAngle: 0,
        endAngle: _sweep,
        colors: [
          Color(0xFF6FBDF2),
          Color(0xFF86D2F5),
          Color(0xFFF0AFC3),
        ],
        stops: [0.0, 0.55, 1.0],
        transform: GradientRotation(_start),
      ).createShader(rect);

      canvas.drawArc(
        rect,
        _start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..shader = shader,
      );

      final angle = _start + sweep;
      final thumb = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(
        thumb,
        11,
        Paint()
          ..color = const Color(0x33000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(thumb, 9, Paint()..color = Colors.white);
      canvas.drawCircle(thumb, 3.5, Paint()..color = const Color(0xFF8ECBF4));
    }

    _paintLabel(canvas, center, radius, _start, minLabel, isStart: true);
    _paintLabel(canvas, center, radius, _start + _sweep, maxLabel,
        isStart: false);
  }

  void _paintLabel(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    String text, {
    required bool isStart,
  }) {
    final point =
        center + Offset(math.cos(angle), math.sin(angle)) * (radius + 12);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFFA6B0C3),
          fontFamily: 'Roboto',
          fontFamilyFallback: ['sans-serif'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final dx = isStart ? point.dx - painter.width : point.dx;
    painter.paint(canvas, Offset(dx, point.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.minLabel != minLabel ||
        oldDelegate.maxLabel != maxLabel;
  }
}
