import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../auth/ui/providers/auth_provider.dart';
import '../../../stats/ui/providers/stats_provider.dart';
import '../providers/prayer_provider.dart';

const _ink = Color(0xFF141A2E);
const _muted = Color(0xFF98A2B3);
const _accentStart = Color(0xFF57AAF3);
const _accentEnd = Color(0xFF79D9F6);

const _prayers = <_PrayerItem>[
  _PrayerItem('fazr', 'Fazr', Icons.wb_twilight_rounded),
  _PrayerItem('zuhr', 'Zuhr', Icons.wb_sunny_rounded),
  _PrayerItem('asr', 'Asr', Icons.light_mode_rounded),
  _PrayerItem('maghrib', 'Maghrib', Icons.brightness_4_rounded),
  _PrayerItem('isha', 'Isha', Icons.nightlight_round),
];

class _PrayerItem {
  final String key;
  final String label;
  final IconData icon;

  const _PrayerItem(this.key, this.label, this.icon);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _loggingOut = false;

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Log out?'),
              content: const Text(
                  'Your prayer history will stay saved to your account.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Log out')),
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final revoked = await ref.read(authNotifierProvider.notifier).logout();
      if (!mounted) return;
      context.go('/login');
      if (!revoked) {
        messenger.showSnackBar(const SnackBar(
            content: Text(
          'Logged out on this device. Server sign-out could not be confirmed.',
        )));
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text(
          'Could not clear your session. Please try logging out again.',
        )));
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(prayerStatusProvider).valueOrNull;
    final stats = ref.watch(statsNotifierProvider).valueOrNull;

    final prayerFlags = status?.prayers ?? const <String, bool>{};
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final goal = daysInMonth * 5;
    final total = stats?.totalPrayed ?? 0;
    final streak = stats?.currentStreak ?? 0;
    final progress = goal == 0 ? 0.0 : (total / goal).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FE),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEDF5FD), Color(0xFFFCFDFF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _Header(
                monthLabel: DateFormat('MMMM yyyy').format(now),
                onBack: context.canPop() ? () => context.pop() : null,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = math
                        .min(constraints.maxWidth * 0.72, constraints.maxHeight)
                        .clamp(120.0, 300.0);
                    return Center(
                      child: _StatGauge(
                        size: size,
                        total: total,
                        goal: goal,
                        progress: progress,
                      ),
                    );
                  },
                ),
              ),
              _StreakLine(streak: streak),
              const SizedBox(height: 24),
              _PrayerCards(
                flags: prayerFlags,
                currentPrayer: status?.currentPrayer,
              ),
              const SizedBox(height: 22),
              _LogoutButton(busy: _loggingOut, onTap: _logout),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String monthLabel;
  final VoidCallback? onBack;

  const _Header({required this.monthLabel, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: onBack == null
                ? null
                : IconButton(
                    onPressed: onBack,
                    padding: EdgeInsets.zero,
                    color: _ink,
                    icon: const Icon(Icons.arrow_back_rounded, size: 20),
                    tooltip: 'Back',
                  ),
          ),
          Expanded(
            child: Column(
              children: [
                const Text(
                  'Deening',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => context.push('/stats'),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          monthLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _muted,
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded,
                            size: 15, color: _muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 40,
            height: 40,
            child: Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: _ink,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.push('/stats'),
                  child: const SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(Icons.insights_rounded,
                        color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatGauge extends StatelessWidget {
  final double size;
  final int total;
  final int goal;
  final double progress;

  const _StatGauge({
    required this.size,
    required this.total,
    required this.goal,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.76;
    return SizedBox(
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
                            color: _ink,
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
                              color: _muted,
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
                      color: const Color(0xFF5C6679),
                    ),
                  ),
                  Text(
                    'this month',
                    style: TextStyle(
                      fontSize: inner * 0.075,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF5C6679),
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
        ..color = const Color(0xFFE5EDF9),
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
      final thumb =
          center + Offset(math.cos(angle), math.sin(angle)) * radius;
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
    final point = center + Offset(math.cos(angle), math.sin(angle)) * (radius + 12);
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

class _StreakLine extends StatelessWidget {
  final int streak;

  const _StreakLine({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'CURRENT STREAK',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.6,
            color: _muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$streak ${streak == 1 ? 'DAY' : 'DAYS'}',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: _ink,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

class _PrayerCards extends StatelessWidget {
  final Map<String, bool> flags;
  final String? currentPrayer;

  const _PrayerCards({required this.flags, this.currentPrayer});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 9,
        children: [
          for (final item in _prayers)
            Expanded(
              child: _PrayerCard(
                item: item,
                prayed: flags[item.key] ?? false,
                isCurrent: currentPrayer == item.key,
                onTap: () => context.push('/${item.key}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  final _PrayerItem item;
  final bool prayed;
  final bool isCurrent;
  final VoidCallback onTap;

  const _PrayerCard({
    required this.item,
    required this.prayed,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: prayed
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_accentStart, _accentEnd],
                  )
                : null,
            color: prayed ? null : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: isCurrent && !prayed
                ? Border.all(color: const Color(0xFF9ACBF3), width: 1.4)
                : null,
            boxShadow: const [
              BoxShadow(
                color: Color(0x140E2E5C),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.icon,
                  size: 22,
                  color: prayed ? Colors.white : const Color(0xFF4C5A75),
                ),
                const SizedBox(height: 8),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: prayed ? Colors.white : const Color(0xFF232B3D),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;

  const _LogoutButton({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_accentStart, _accentEnd],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x4D57AAF3),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: busy
                    ? const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.power_settings_new_rounded,
                        color: Colors.white, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                busy ? 'Logging out…' : 'Log out',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF8B96AA),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
