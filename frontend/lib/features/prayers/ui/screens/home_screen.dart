import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../auth/ui/providers/auth_provider.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../stats/ui/providers/stats_provider.dart';
import '../providers/prayer_provider.dart';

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

    final prayerFlags = status?.actionablePrayers ?? const <String, bool>{};
    final now = DateTime.tryParse(status?.date ?? '') ?? DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final goal = daysInMonth * 5;
    final total = ref.watch(homeMonthCountProvider).valueOrNull ?? 0;
    final streak = stats?.currentStreak ?? 0;
    final progress = goal == 0 ? 0.0 : (total / goal).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.canvasGradientStart,
              AppColors.canvasGradientEnd
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _Header(
                monthLabel: DateFormat('MMMM yyyy').format(now),
                onLogout: _loggingOut ? null : _logout,
              ),
              if (status != null && status.currentPrayer == null)
                TextButton.icon(
                  onPressed: () => context.push('/location'),
                  icon: const Icon(Icons.location_on_outlined),
                  label: const Text('Set location for prayer times'),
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
                        onTap: () => context.push('/stats'),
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
              const SizedBox(height: 44),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String monthLabel;
  final VoidCallback? onLogout;

  const _Header({required this.monthLabel, this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                padding: const EdgeInsets.all(6),
                child: SvgPicture.asset(
                  'assets/logos/kaba3.svg',
                  fit: BoxFit.contain,
                ),
              ),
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
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  monthLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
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
              child: PopupMenuButton<String>(
                enabled: onLogout != null,
                tooltip: 'Menu',
                offset: const Offset(0, 44),
                color: Colors.white,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.cardBorder),
                ),
                onSelected: (value) {
                  if (value == 'logout') onLogout?.call();
                  if (value == 'location') context.push('/location');
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'location',
                    child: Text('Location'),
                  ),
                  PopupMenuItem<String>(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout_rounded,
                            size: 18, color: AppColors.ink),
                        SizedBox(width: 10),
                        Text(
                          'Log out',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Material(
                  color: AppColors.ink,
                  shape: const CircleBorder(),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      Icons.menu_rounded,
                      color: onLogout == null ? Colors.white54 : Colors.white,
                      size: 18,
                    ),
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
  final VoidCallback onTap;

  const _StatGauge({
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
            color: AppColors.inkMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$streak ${streak == 1 ? 'DAY' : 'DAYS'}',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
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
                    colors: [AppColors.accentStart, AppColors.accentEnd],
                  )
                : null,
            color: prayed ? null : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: isCurrent && !prayed
                ? Border.all(color: const Color(0xFF9ACBF3), width: 1.4)
                : null,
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
