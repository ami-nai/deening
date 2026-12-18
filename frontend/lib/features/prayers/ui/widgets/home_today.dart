import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_fonts.dart';
import '../../../../shared/theme/prayer_screen_theme.dart';

String _label(String prayer) =>
    PrayerScreenTheme.byPrayer[prayer]?.label ?? prayer;

/// What [HomeToday] says under the prayer name, and what tapping it does.
enum HomeTodayState {
  loading,
  failed,
  noLocation,

  /// Between sunrise and Zuhr: no prayer is due.
  morning,
  unmarked,
  marked,
}

/// Top of home: the time and date, the current prayer's name set large, and
/// one line saying where the user stands with it. The time left is counted
/// down inside the sun's path (`ArcCountdown`).
class HomeToday extends StatelessWidget {
  final HomeTodayState state;
  final String? prayer;
  final double width;
  final VoidCallback? onTap;

  /// Text colour, from the sky behind.
  final Color ink;

  const HomeToday({
    super.key,
    required this.state,
    required this.width,
    required this.ink,
    this.prayer,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = prayer == null ? null : _label(prayer!);
    final nameSize = (width * 0.2).clamp(56.0, 86.0);

    final (String line, bool showChevron) = switch (state) {
      HomeTodayState.loading => ('Loading today’s prayers', false),
      HomeTodayState.failed => (
          'Couldn’t load today’s prayers. Tap to retry',
          false
        ),
      HomeTodayState.noLocation => (
          'Set your location to follow prayer times',
          true
        ),
      HomeTodayState.morning => ('No prayer is due now', false),
      HomeTodayState.unmarked => ('Not marked yet', true),
      HomeTodayState.marked => ('Marked as prayed', true),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ClockLine(ink: ink),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                // Shrinks to fit a narrow screen rather than lose the end.
                child: FittedBox(
                  key: ValueKey(name),
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name ?? 'As-salamu alaykum',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: AppFonts.display,
                      fontSize: name == null ? nameSize * 0.5 : nameSize,
                      height: name == null ? 2.1 : 1.05,
                      letterSpacing: name == null ? 0 : -0.5,
                      color: ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      line,
                      style: TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: ink.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  if (showChevron)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: ink.withValues(alpha: 0.8),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Device-local time and date, following the phone's 12/24-hour setting.
/// Rebuilds at each minute boundary rather than every second.
class _ClockLine extends StatefulWidget {
  final Color ink;

  const _ClockLine({required this.ink});

  @override
  State<_ClockLine> createState() => _ClockLineState();
}

class _ClockLineState extends State<_ClockLine> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  void _scheduleTick() {
    final now = DateTime.now();
    final nextMinute =
        DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);
    _timer = Timer(nextMinute.difference(now), () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _scheduleTick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final time = (use24h ? DateFormat.Hm() : DateFormat.jm()).format(_now);
    final date = DateFormat('EEEE, d MMMM').format(_now);
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: time,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        TextSpan(
          text: '   $date',
          style: TextStyle(color: widget.ink.withValues(alpha: 0.7)),
        ),
      ]),
      style: TextStyle(
        fontFamily: AppFonts.text,
        fontSize: 15,
        color: widget.ink,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}
