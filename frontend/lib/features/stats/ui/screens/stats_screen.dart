import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/features/stats/ui/providers/stats_provider.dart';
import 'package:intl/intl.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(statsNotifierProvider);
    final monthDetailAsync = ref.watch(monthDetailProvider);

    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthName = DateFormat('MMMM yyyy').format(now);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

    return Scaffold(
      backgroundColor: const Color(0xFF200F40),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    monthName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  statsAsync.when(
                    data: (s) => Text(
                      '${s.totalPrayed}/${daysInMonth * 5}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    loading: () => const SizedBox(width: 60),
                    error: (_, __) => const SizedBox(width: 60),
                  ),
                ],
              ),
            ),

            // Progress indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: statsAsync.when(
                data: (s) => _ProgressBar(
                  progress: (s.totalPrayed / (daysInMonth * 5)).clamp(0.0, 1.0),
                ),
                loading: () => const SizedBox(height: 6),
                error: (_, __) => const SizedBox(height: 6),
              ),
            ),

            const SizedBox(height: 16),

            // Calendar grid with days as rows, prayers as columns
            Expanded(
              child: monthDetailAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
                error: (e, _) => Center(
                  child: Text('Error: $e', style: const TextStyle(color: Colors.white)),
                ),
                data: (detail) => _CalendarGrid(
                  detail: detail,
                  year: now.year,
                  month: now.month,
                  daysInMonth: daysInMonth,
                ),
              ),
            ),
          ],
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
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF00E5A0),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  final MonthDetailEntity detail;
  final int year;
  final int month;
  final int daysInMonth;

  const _CalendarGrid({
    required this.detail,
    required this.year,
    required this.month,
    required this.daysInMonth,
  });

  @override
  Widget build(BuildContext context) {
    const prayerOrder = ['fazr', 'zuhr', 'asr', 'maghrib', 'isha'];
    const prayerLabels = ['F', 'Z', 'A', 'M', 'I'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFE2FFF2),
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          children: [
            // Header row: empty corner + prayer initials
            _HeaderRow(prayerLabels: prayerLabels),
            const SizedBox(height: 8),
            // Scrollable list of day rows - fits all days without scrolling
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: daysInMonth,
              separatorBuilder: (_, __) => const SizedBox(height: 4),
              itemBuilder: (context, index) {
                final day = index + 1;
                final dateStr =
                    '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                final prayersForDay = detail.getPrayersForDate(dateStr);
                return _DayRow(
                  day: day,
                  prayersForDay: prayersForDay,
                  prayerOrder: prayerOrder,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final List<String> prayerLabels;

  const _HeaderRow({required this.prayerLabels});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Empty corner for day number column
        SizedBox(
          width: 28,
          child: Text(
            '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 9,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        // Prayer initials
        ...prayerLabels.map((label) => Expanded(
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 10,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  final int day;
  final Map<String, bool> prayersForDay;
  final List<String> prayerOrder;

  const _DayRow({
    required this.day,
    required this.prayersForDay,
    required this.prayerOrder,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Day number
        SizedBox(
          width: 28,
          child: Text(
            '$day',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 11,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        // Prayer circles
        ...prayerOrder.map((prayer) => Expanded(
              child: Center(
                child: _PrayerDot(
                  isDone: prayersForDay[prayer] ?? false,
                ),
              ),
            )),
      ],
    );
  }
}

class _PrayerDot extends StatelessWidget {
  final bool isDone;

  const _PrayerDot({required this.isDone});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: isDone ? Colors.black : Colors.grey[300],
        shape: BoxShape.circle,
      ),
    );
  }
}