import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frontend/shared/theme/prayer_screen_theme.dart';
import '../widgets/swipe_to_mark.dart';
import '../widgets/mark_prayer.dart';
import '../widgets/prayer_back_button.dart';

class FazrScreen extends ConsumerWidget {
  const FazrScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final theme = PrayerScreenTheme.fazr;

    return Scaffold(
      body: Container(
        width: screenWidth,
        height: screenHeight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: PrayerScreenTheme.gradientBegin,
            end: PrayerScreenTheme.gradientEnd,
            colors: theme.colors,
          ),
          boxShadow: [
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
            // Sun (centered) — drag it right to mark as prayed
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwipeToMark(
                    onMark: () => markPrayer(context, ref, 'fazr'),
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
            // Fazr Text (bottom)
            Positioned(
              left: 0,
              right: 0,
              bottom: screenHeight * PrayerScreenTheme.textBottomOffsetRatio,
              child: Center(
                child: Text(
                  'Fazr',
                  style: TextStyle(
                    color: theme.textColor,
                    fontSize: screenWidth * PrayerScreenTheme.textSizeRatio,
                    fontFamily: PrayerScreenTheme.fontFamily,
                    fontWeight: PrayerScreenTheme.fontWeight,
                    letterSpacing: PrayerScreenTheme.letterSpacing,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}