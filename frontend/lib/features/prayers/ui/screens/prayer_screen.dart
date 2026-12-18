import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frontend/shared/theme/prayer_screen_theme.dart';
import '../../domain/entities/prayer_status_entity.dart';
import '../providers/prayer_provider.dart';
import '../widgets/swipe_to_mark.dart';
import '../widgets/mark_prayer.dart';
import '../widgets/prayer_back_button.dart';

/// Full-screen prompt for one prayer: drag the sun/moon right to mark it.
/// Once marked, it shows a check and offers to unmark.
/// [prayer] is the backend prayer id: fazr, zuhr, asr, maghrib or isha.
class PrayerScreen extends ConsumerStatefulWidget {
  const PrayerScreen({super.key, required this.prayer});

  final String prayer;

  @override
  ConsumerState<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends ConsumerState<PrayerScreen> {
  /// How long the check stays on screen before returning home.
  static const _confirmationPause = Duration(milliseconds: 900);

  bool _celebrating = false;
  bool _celebratingKaza = false;
  bool _unmarking = false;

  Future<void> _mark() => markPrayer(
        context,
        ref,
        widget.prayer,
        onMarked: (kaza) async {
          if (!mounted) return;
          setState(() {
            _celebrating = true;
            _celebratingKaza = kaza;
          });
          await Future<void>.delayed(_confirmationPause);
        },
      );

  Future<void> _unmark() async {
    setState(() => _unmarking = true);
    await unmarkPrayer(context, ref, widget.prayer);
    if (mounted) setState(() => _unmarking = false);
  }

  @override
  Widget build(BuildContext context) {
    final prayer = widget.prayer;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final theme = PrayerScreenTheme.byPrayer[prayer]!;
    final status = ref.watch(prayerStatusProvider).valueOrNull;
    final marked = _celebrating || (status?.actionablePrayers[prayer] ?? false);
    final kaza = _celebrating
        ? _celebratingKaza
        : marked && (status?.isKaza(prayer) ?? false);
    final notYet = !marked &&
        status?.ruleFor(status.dateFor(prayer), prayer) == MarkRule.notYet;
    final String prompt;
    if (kaza) {
      prompt = 'Marked as kaza';
    } else if (marked) {
      prompt = 'Marked as prayed';
    } else if (notYet) {
      prompt = "Its time hasn't started yet";
    } else {
      prompt = 'Swipe right to mark as prayed';
    }

    return Scaffold(
      body: Container(
        width: screenWidth,
        height: screenHeight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: theme.gradientBegin,
            end: theme.gradientEnd,
            colors: theme.colors,
          ),
          boxShadow: const [
            BoxShadow(
              color: PrayerScreenTheme.shadowColor,
              blurRadius: PrayerScreenTheme.shadowBlur,
              offset: PrayerScreenTheme.shadowOffset,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Stack(
          children: [
            PrayerBackButton(color: theme.textColor),
            if (theme.hasStars) ..._generateStars(screenWidth, screenHeight),
            // Sun or moon (centered) — drag it right to mark as prayed
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwipeToMark(
                    marked: marked,
                    enabled: !notYet,
                    onMark: _mark,
                    icon: Opacity(
                      // Kaza stays a faded mark, as on home and in stats.
                      opacity: notYet || kaza ? 0.55 : 1,
                      child: SizedBox(
                        width: screenWidth * theme.iconWidthRatio,
                        height: screenWidth * theme.iconHeightRatio,
                        child: SvgPicture.asset(
                          theme.assetPath,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    prompt,
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: screenWidth * 0.03,
                      fontWeight: marked ? FontWeight.w600 : null,
                    ),
                  ),
                  // Keeps the layout steady when the button appears.
                  SizedBox(
                    height: 48,
                    child: marked && !_celebrating
                        ? TextButton(
                            onPressed: _unmarking ? null : _unmark,
                            style: TextButton.styleFrom(
                              foregroundColor: theme.textColor,
                            ),
                            child: Text(_unmarking
                                ? 'Unmarking…'
                                : 'Mark as not prayed'),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            // Prayer name (bottom). Decorative: never block taps beneath it.
            Positioned(
              left: 0,
              right: 0,
              bottom: screenHeight * PrayerScreenTheme.textBottomOffsetRatio,
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    theme.label,
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: screenWidth * PrayerScreenTheme.textSizeRatio,
                      fontFamily: PrayerScreenTheme.fontFamily,
                      fontWeight: PrayerScreenTheme.fontWeight,
                      letterSpacing: theme.letterSpacing,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _generateStars(double screenWidth, double screenHeight) {
    final random = Random(42); // Seeded for consistent positioning
    return [
      for (int i = 0; i < 12; i++)
        Positioned(
          left: random.nextDouble() * screenWidth,
          // Concentrate in the upper/middle area
          top: random.nextDouble() * screenHeight * 0.7,
          child: Icon(
            Icons.star,
            color: Colors.white,
            size: random.nextDouble() * 8 + 4, // Size between 4-12
          ),
        ),
    ];
  }
}
