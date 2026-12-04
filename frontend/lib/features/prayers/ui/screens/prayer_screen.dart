import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frontend/shared/theme/prayer_screen_theme.dart';
import '../widgets/swipe_to_mark.dart';
import '../widgets/mark_prayer.dart';
import '../widgets/prayer_back_button.dart';

/// Full-screen prompt for one prayer: drag the sun/moon right to mark it.
/// [prayer] is the backend prayer id: fazr, zuhr, asr, maghrib or isha.
class PrayerScreen extends ConsumerWidget {
  const PrayerScreen({super.key, required this.prayer});

  final String prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final theme = PrayerScreenTheme.byPrayer[prayer]!;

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
                    onMark: () => markPrayer(context, ref, prayer),
                    icon: SizedBox(
                      width: screenWidth * theme.iconWidthRatio,
                      height: screenWidth * theme.iconHeightRatio,
                      child: SvgPicture.asset(
                        theme.assetPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Swipe right to mark as prayed',
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: screenWidth * 0.03,
                    ),
                  ),
                ],
              ),
            ),
            // Prayer name (bottom)
            Positioned(
              left: 0,
              right: 0,
              bottom: screenHeight * PrayerScreenTheme.textBottomOffsetRatio,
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
