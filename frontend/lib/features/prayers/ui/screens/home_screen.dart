import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/ui/providers/auth_provider.dart';
import '../../../../shared/theme/sky_theme.dart';
import '../../../stats/ui/providers/stats_provider.dart';
import '../providers/prayer_provider.dart';
import '../widgets/day_arc.dart';
import '../widgets/home_header.dart';
import '../widgets/home_today.dart';
import '../widgets/month_summary.dart';
import '../widgets/sky_background.dart';

/// Home is the sky at the current prayer: the prayer's name, the day drawn as
/// the sun's path with the five prayers on it, and the month below.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _side = 24.0;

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
    final statusAsync = ref.watch(prayerStatusProvider);
    final status = statusAsync.valueOrNull;
    final month = ref.watch(homeMonthDaysProvider).valueOrNull;
    final streak = ref.watch(statsNotifierProvider).valueOrNull?.currentStreak;

    final current = status?.currentPrayer;
    final palette = SkyTheme.forPrayer(current);

    final HomeTodayState todayState;
    VoidCallback? onTodayTap;
    if (status == null) {
      todayState =
          statusAsync.hasError ? HomeTodayState.failed : HomeTodayState.loading;
      if (statusAsync.hasError) {
        onTodayTap = () => ref.invalidate(prayerStatusProvider);
      }
    } else if (current == null) {
      todayState = HomeTodayState.noLocation;
      onTodayTap = () => context.push('/location');
    } else {
      todayState = status.isCurrentPrayerMarked
          ? HomeTodayState.marked
          : HomeTodayState.unmarked;
      onTodayTap = () => context.push('/$current');
    }

    final padding = MediaQuery.paddingOf(context);

    // One animation drives the sky and everything drawn over it, so text
    // never sits in the wrong colour while the sky changes.
    return TweenAnimationBuilder<SkyPalette>(
      tween: SkyTween(end: palette),
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 1400),
      curve: Curves.easeInOut,
      builder: (context, sky, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (sky.isLightSky
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: sky.deep,
          systemNavigationBarIconBrightness:
              sky.groundInk.computeLuminance() > 0.5
                  ? Brightness.light
                  : Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: sky.deep,
          body: LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;

            // Fixed bands: header and today at the top, the month at the
            // bottom. The sun's path is centred in the space between them.
            final headerTop = padding.top + 10;
            final todayTop = headerTop + 64;
            final todayBottom =
                todayTop + 22 + 6 + (width * 0.2).clamp(56.0, 86.0) * 1.05 + 30;
            final summaryHeight = 30 + 16 + 44.0;
            final summaryTop = height - padding.bottom - 28 - summaryHeight;

            // The path block: room for the label above Zuhr, the arc, and
            // Fajr/Isha with their labels below the horizon. Short screens
            // shrink the arc rather than crowd the text around it.
            const above = 46.0;
            const below = 58.0;
            final available = summaryTop - todayBottom;
            final radius =
                math.min(width * 0.42, (available - above - below) / 1.28);
            final blockHeight = above + radius * 1.28 + below;
            final horizonY = todayBottom +
                math.max(0.0, (available - blockHeight) / 2) +
                above +
                radius;

            final geometry = DayArcGeometry(
              center: Offset(width / 2, horizonY),
              radius: radius,
              width: width,
            );

            return SkyBackground(
              palette: sky,
              horizonY: horizonY,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DayArc(
                      geometry: geometry,
                      palette: sky,
                      prayed: status?.actionablePrayers ?? const {},
                      kaza: status?.kazaPrayers ?? const [],
                      currentPrayer: current,
                      onOpenPrayer: (prayer) => context.push('/$prayer'),
                    ),
                  ),
                  Positioned(
                    left: _side,
                    right: _side - 4,
                    top: headerTop,
                    child: HomeHeader(
                      ink: sky.skyInk,
                      onLogout: _loggingOut ? null : _logout,
                    ),
                  ),
                  Positioned(
                    left: _side,
                    right: _side,
                    top: todayTop,
                    child: HomeToday(
                      state: todayState,
                      prayer: current,
                      width: width,
                      ink: sky.skyInk,
                      onTap: onTodayTap,
                    ),
                  ),
                  Positioned(
                    left: _side,
                    right: _side - 6,
                    top: summaryTop,
                    child: MonthSummary(
                      ink: sky.groundInk,
                      month: month,
                      streak: streak ?? 0,
                      onTap: () => context.push('/stats'),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}
