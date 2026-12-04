import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/stats/ui/providers/stats_provider.dart';
import 'package:frontend/shared/theme/app_colors.dart';

import '../widgets/month_calendar_grid.dart';
import '../widgets/stats_header.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthDetailAsync = ref.watch(monthDetailProvider);
    final monthKey = ref.watch(selectedMonthProvider);

    final parts = monthKey.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final daysInMonth = DateTime(year, month + 1, 0).day;

    final detail = monthDetailAsync.valueOrNull;
    final prayedThisMonth = detail?.days.values
        .expand((prayers) => prayers.values)
        .where((done) => done)
        .length;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.canvasGradientStart,
              AppColors.canvasGradientEnd,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const StatsHeader(),

              // Progress indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: prayedThisMonth == null
                    ? const SizedBox(height: 6)
                    : Column(
                        children: [
                          _ProgressBar(
                            progress: (prayedThisMonth / (daysInMonth * 5))
                                .clamp(0.0, 1.0),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '$prayedThisMonth/${daysInMonth * 5}',
                              style: const TextStyle(
                                color: AppColors.inkMuted,
                                fontSize: 13,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),

              const SizedBox(height: 16),

              // Calendar grid with days as rows, prayers as columns
              Expanded(
                child: monthDetailAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                  error: (e, _) => Center(
                    child: Text('Error: $e',
                        style: const TextStyle(color: AppColors.ink)),
                  ),
                  data: (detail) => LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: MonthCalendarGrid(
                            detail: detail,
                            year: year,
                            month: month,
                            daysInMonth: daysInMonth,
                            levelView: ref.watch(statsLevelGridProvider),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double progress;

  const _ProgressBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: AppColors.track,
        borderRadius: BorderRadius.circular(2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.accentStart, AppColors.accentEnd],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
