import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../shared/theme/app_fonts.dart';

/// Time left as home shows it: "1h 5m", "45m", or "<1m". Whole minutes,
/// rounded down, so it never promises more time than there is.
String shortTimeLeft(Duration left) =>
    _parts(left).map((part) => part.$1).join();

/// [shortTimeLeft] in words, for screen readers.
String spokenTimeLeft(Duration left) {
  final minutes = left.inMinutes;
  if (minutes < 1) return 'less than a minute';
  String unit(int n, String name) => '$n $name${n == 1 ? '' : 's'}';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return unit(rest, 'minute');
  if (rest == 0) return unit(hours, 'hour');
  return '${unit(hours, 'hour')} ${unit(rest, 'minute')}';
}

/// The time left in pieces, each marked as a number or a unit, so the units
/// can be set smaller than the numbers.
List<(String, bool)> _parts(Duration left) {
  final minutes = left.inMinutes;
  if (minutes < 1) return const [('<1', false), ('m', true)];
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [
    if (hours > 0) ...[('$hours', false), ('h', true)],
    if (hours > 0 && rest > 0) (' ', false),
    if (rest > 0 || hours == 0) ...[('$rest', false), ('m', true)],
  ];
}

/// Rebuilds [builder] with the time left until [until] each time the whole
/// minutes left change, and calls [onElapsed] once when it arrives. The time
/// left is null without [until], or once it has passed.
class Countdown extends StatefulWidget {
  final DateTime? until;
  final VoidCallback? onElapsed;
  final Widget Function(Duration? left) builder;

  const Countdown({
    super.key,
    required this.until,
    required this.builder,
    this.onElapsed,
  });

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;

  /// The instant [widget.onElapsed] last ran for, so a refresh that brings
  /// the same instant back (a phone clock running ahead) doesn't loop.
  DateTime? _elapsedFor;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.until != widget.until) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final until = widget.until;
    if (until == null) return;
    final left = until.difference(DateTime.now());
    if (left <= Duration.zero) {
      if (_elapsedFor != until) {
        _elapsedFor = until;
        // Not during a build: the callback may refresh what home shows.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onElapsed?.call();
        });
      }
      return;
    }
    // Wake just as the whole minutes left drop, or at the end itself.
    final wait = left -
        Duration(minutes: left.inMinutes) +
        const Duration(milliseconds: 1);
    _timer = Timer(wait, () {
      if (!mounted) return;
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final until = widget.until;
    final left = until?.difference(DateTime.now());
    return widget.builder(left != null && left > Duration.zero ? left : null);
  }
}

/// The time left, set large inside the sun's path, with what it counts to
/// beneath it ("left to pray", "until Maghrib"). Shows nothing without a
/// time to count to, or once it has passed.
class ArcCountdown extends StatelessWidget {
  final DateTime? until;
  final String caption;
  final Color ink;

  /// The numbers' size; units and caption follow from it.
  final double size;

  /// Called once when [until] arrives.
  final VoidCallback? onTimeUp;

  const ArcCountdown({
    super.key,
    required this.until,
    required this.caption,
    required this.ink,
    required this.size,
    this.onTimeUp,
  });

  @override
  Widget build(BuildContext context) {
    return Countdown(
      until: until,
      onElapsed: onTimeUp,
      builder: (left) {
        if (left == null) return const SizedBox.shrink();
        final number = TextStyle(
          fontFamily: AppFonts.display,
          fontSize: size,
          height: 1.1,
          color: ink,
        );
        final unit = TextStyle(
          fontFamily: AppFonts.display,
          fontSize: size * 0.52,
          color: ink.withValues(alpha: 0.72),
        );
        return Semantics(
          label: '${spokenTimeLeft(left)} $caption',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(children: [
                  for (final (text, isUnit) in _parts(left))
                    TextSpan(text: text, style: isUnit ? unit : number),
                ]),
                maxLines: 1,
                softWrap: false,
              ),
              Text(
                caption,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ink.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
