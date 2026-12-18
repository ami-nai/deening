import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/theme/app_fonts.dart';
import '../../../../shared/theme/prayer_screen_theme.dart';
import '../../../../shared/theme/sky_theme.dart';

/// Where each prayer sits on the sun's path, in degrees from the eastern
/// (left) horizon over the top: 0 is sunrise, 90 is noon, 180 is sunset.
/// Fajr and Isha fall below the horizon, as the sun does at those times.
const prayerPathDegrees = <String, double>{
  'fazr': -16,
  'zuhr': 90,
  'asr': 140,
  'maghrib': 180,
  'isha': 196,
};

/// Where the sun rests between sunrise and Zuhr: risen, low in the east.
const _morningDegrees = 20.0;

/// Where the sun rests in each phase of the day.
double? _sunDegreesFor(String? phase) =>
    phase == 'morning' ? _morningDegrees : prayerPathDegrees[phase];

const _prayerOrder = ['fazr', 'zuhr', 'asr', 'maghrib', 'isha'];

/// Where the path starts and ends, a little beyond Fajr and Isha.
const _pathStart = -19.0;
const _pathEnd = 199.0;

/// Geometry shared by the sky and the path, in the home screen's coordinates.
class DayArcGeometry {
  final Offset center;
  final double radius;
  final double width;

  const DayArcGeometry({
    required this.center,
    required this.radius,
    required this.width,
  });

  double get horizonY => center.dy;

  Offset pointAt(double degrees) {
    final t = degrees * math.pi / 180;
    return Offset(
      center.dx - radius * math.cos(t),
      center.dy - radius * math.sin(t),
    );
  }
}

/// The day drawn as the sun's path over the horizon, with the five prayers
/// on it. The sun rests at the current prayer, or low in the east between
/// sunrise and Zuhr; on first show it travels there from before dawn.
/// Tapping a prayer opens its screen.
class DayArc extends StatefulWidget {
  final DayArcGeometry geometry;
  final SkyPalette palette;
  final Map<String, bool> prayed;

  /// Prayed after their time: drawn as faded marks.
  final List<String> kaza;

  /// Where the day is: a prayer, `'morning'`, or null to hide the sun
  /// (`PrayerStatusEntity.phase`).
  final String? phase;
  final ValueChanged<String> onOpenPrayer;

  const DayArc({
    super.key,
    required this.geometry,
    required this.palette,
    required this.prayed,
    this.kaza = const [],
    required this.phase,
    required this.onOpenPrayer,
  });

  @override
  State<DayArc> createState() => _DayArcState();
}

class _DayArcState extends State<DayArc> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..addListener(() => setState(() {}));

  double _from = _pathStart;
  double _to = _pathStart;

  double get _sunDegrees =>
      _from +
      (_to - _from) * Curves.easeInOutCubic.transform(_controller.value);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _travelTo(widget.phase);
    });
  }

  @override
  void didUpdateWidget(DayArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) {
      _travelTo(widget.phase);
    }
  }

  void _travelTo(String? phase) {
    final target = _sunDegreesFor(phase);
    if (target == null) return;
    // A new day starts the sun again from before dawn.
    _from = target < _sunDegrees ? _pathStart : _sunDegrees;
    _to = target;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    final sunAt = _sunDegreesFor(phase);
    final sunVisible = sunAt != null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PathPainter(
                geometry: widget.geometry,
                palette: widget.palette,
                sunDegrees: sunVisible ? _sunDegrees : null,
              ),
            ),
          ),
        ),
        for (final prayer in _prayerOrder)
          ..._marker(
            prayer,
            isCurrent: prayer == phase,
            isAhead: sunAt != null && prayerPathDegrees[prayer]! > sunAt,
          ),
      ],
    );
  }

  List<Widget> _marker(
    String prayer, {
    required bool isCurrent,
    required bool isAhead,
  }) {
    final point = widget.geometry.pointAt(prayerPathDegrees[prayer]!);
    final prayed = widget.prayed[prayer] ?? false;
    final kaza = prayed && widget.kaza.contains(prayer);
    final label = PrayerScreenTheme.byPrayer[prayer]!.label;
    final placement = _labelPlacement[prayer]!;
    final ink = _belowHorizon.contains(prayer)
        ? widget.palette.groundInk
        : widget.palette.skyInk;
    const tapSize = 56.0;

    return [
      Positioned(
        left: point.dx + placement.anchor.dx,
        top: point.dy + placement.anchor.dy,
        child: IgnorePointer(
          child: FractionalTranslation(
            translation: placement.shift,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 13,
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                color: ink.withValues(
                  alpha: isCurrent ? 1 : (isAhead ? 0.72 : 0.86),
                ),
                shadows: [_haloFor(ink)],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: point.dx - tapSize / 2,
        top: point.dy - tapSize / 2,
        width: tapSize,
        height: tapSize,
        child: Semantics(
          button: true,
          label:
              '$label, ${kaza ? 'prayed as kaza' : prayed ? 'prayed' : 'not prayed'}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onOpenPrayer(prayer),
            child: Center(
              // The current prayer is marked by the sun itself.
              child: isCurrent
                  ? const SizedBox.shrink()
                  : _Dot(prayed: prayed, kaza: kaza, dim: isAhead, ink: ink),
            ),
          ),
        ),
      ),
    ];
  }
}

/// Prayers whose marker sits below the horizon, on the ground's colours.
const _belowHorizon = {'fazr', 'isha'};

/// A soft halo behind small text so it holds up over the sky's gradient:
/// light behind dark ink, dark behind light ink.
Shadow _haloFor(Color ink) => ink.computeLuminance() > 0.5
    ? const Shadow(color: Color(0x80000000), blurRadius: 10)
    : const Shadow(color: Color(0x73FFFFFF), blurRadius: 10);

class _LabelPlacement {
  /// Offset from the marker to the label's anchor point.
  final Offset anchor;

  /// How the label is shifted around its anchor, as a fraction of its size.
  final Offset shift;

  const _LabelPlacement(this.anchor, this.shift);
}

const _labelPlacement = {
  'fazr': _LabelPlacement(Offset(0, 16), Offset(-0.5, 0)),
  'zuhr': _LabelPlacement(Offset(0, -18), Offset(-0.5, -1)),
  'asr': _LabelPlacement(Offset(12, -12), Offset(0, -1)),
  // Inside the arc: there is no room past the western edge.
  'maghrib': _LabelPlacement(Offset(-13, -7), Offset(-1, -1)),
  'isha': _LabelPlacement(Offset(0, 16), Offset(-0.5, 0)),
};

/// A prayer on the path: filled once prayed, faded when prayed as kaza, an
/// open ring until then.
class _Dot extends StatelessWidget {
  final bool prayed;
  final bool kaza;
  final bool dim;
  final Color ink;

  const _Dot({
    required this.prayed,
    required this.kaza,
    required this.dim,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final color = ink.withValues(alpha: kaza ? 0.34 : (dim ? 0.45 : 0.9));
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: prayed ? color : Colors.transparent,
        border: prayed ? null : Border.all(color: color, width: 1.5),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  final DayArcGeometry geometry;
  final SkyPalette palette;
  final double? sunDegrees;

  _PathPainter({
    required this.geometry,
    required this.palette,
    required this.sunDegrees,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintHorizon(canvas);
    _paintPath(canvas, _pathStart, _pathEnd,
        aboveAlpha: 0.26, belowAlpha: 0.16, width: 1.2);
    final sun = sunDegrees;
    if (sun == null) return;
    _paintPath(canvas, _pathStart, sun,
        aboveAlpha: 0.8, belowAlpha: 0.45, width: 1.6);
    _paintSun(canvas, geometry.pointAt(sun));
  }

  void _paintHorizon(Canvas canvas) {
    final y = geometry.horizonY;
    final rect = Rect.fromLTWH(0, y - 0.5, geometry.width, 1);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [
          palette.skyInk.withValues(alpha: 0),
          palette.skyInk.withValues(alpha: 0.32),
          palette.skyInk.withValues(alpha: 0.32),
          palette.skyInk.withValues(alpha: 0),
        ], stops: const [
          0,
          0.2,
          0.8,
          1
        ]).createShader(rect),
    );
  }

  /// Draws the path from [from] to [to] degrees: solid in the sky, dashed
  /// below the horizon.
  void _paintPath(
    Canvas canvas,
    double from,
    double to, {
    required double aboveAlpha,
    required double belowAlpha,
    required double width,
  }) {
    if (to <= from) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    const step = 1.5;
    for (var d = from; d < to; d += step) {
      final end = math.min(d + step, to);
      final below = d < 0 || d >= 180;
      // Dashes below the horizon: draw every other step.
      if (below && ((d - from) / step).floor().isOdd) continue;
      paint.color = below
          ? palette.groundInk.withValues(alpha: belowAlpha)
          : palette.skyInk.withValues(alpha: aboveAlpha);
      canvas.drawLine(geometry.pointAt(d), geometry.pointAt(end), paint);
    }
  }

  void _paintSun(Canvas canvas, Offset at) {
    final body = palette.body;
    final glow = palette.glow;
    canvas.drawCircle(
      at,
      90,
      Paint()
        ..shader = RadialGradient(colors: [
          glow.withValues(alpha: 0.55),
          glow.withValues(alpha: 0.14),
          glow.withValues(alpha: 0),
        ], stops: const [
          0,
          0.45,
          1
        ]).createShader(Rect.fromCircle(center: at, radius: 90)),
    );
    const r = 12.0;
    final disc = Path()..addOval(Rect.fromCircle(center: at, radius: r));
    final shape = palette.isMoon
        ? Path.combine(
            PathOperation.difference,
            disc,
            Path()
              ..addOval(Rect.fromCircle(
                  center: at + const Offset(5.5, -3.5), radius: r * 0.92)),
          )
        : disc;
    canvas.drawPath(
      shape,
      Paint()
        ..color = body
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2),
    );
    if (!palette.isMoon) {
      canvas.drawCircle(
        at,
        r + 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.75),
      );
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.sunDegrees != sunDegrees ||
      old.palette != palette ||
      old.geometry.center != geometry.center ||
      old.geometry.radius != geometry.radius;
}
