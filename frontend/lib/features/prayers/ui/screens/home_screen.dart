import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../auth/ui/providers/auth_provider.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../stats/ui/providers/stats_provider.dart';
import '../providers/prayer_provider.dart';
import '../widgets/home_header.dart';
import '../widgets/home_prayer_cards.dart';
import '../widgets/month_gauge.dart';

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
              HomeHeader(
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
                      child: MonthGauge(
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
              HomePrayerCards(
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
