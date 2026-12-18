import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';
import '../../../../shared/theme/sky_theme.dart';
import '../../../prayers/ui/providers/prayer_provider.dart';
import '../../domain/entities/user_stats_entity.dart';
import '../month_marks.dart';
import '../providers/stats_provider.dart';
import '../widgets/day_sheet.dart';
import '../widgets/month_graph.dart';
import '../widgets/stats_header.dart';

/// A month of prayers: how many were prayed on time, and the month as a
/// contribution graph in a card resting on the bottom edge. The top of the
/// page takes a wash of the sky outside, as on home.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final detailAsync = ref.watch(monthDetailProvider);
    final status = ref.watch(prayerStatusProvider).valueOrNull;
    final latestMonth =
        (status?.activeDay ?? DateFormat('yyyy-MM-dd').format(DateTime.now()))
            .substring(0, 7);

    final sky = SkyTheme.forPrayer(status?.phase);
    final wash = Color.lerp(
      Color.lerp(sky.top, sky.horizon, 0.5),
      Colors.white,
      0.82,
    )!;

    final detail = detailAsync.valueOrNull;
    final Widget body;
    if (detail == null && detailAsync.hasError) {
      body = _LoadError(
        month: monthKey,
        onRetry: () => ref.invalidate(monthDetailProvider),
      );
    } else if (detail == null) {
      body = const Center(
        child: CircularProgressIndicator(color: AppColors.ink),
      );
    } else {
      // While a month loads, the last one stays in place, dimmed and still.
      // The grid is drawn for the month the marks belong to, never the one
      // being fetched, so a loading month never shows as missed.
      final shownMonth = detail.month ?? monthKey;
      final settled = !detailAsync.isLoading && shownMonth == monthKey;
      final marks =
          MonthMarks.forKey(shownMonth, detail: detail, status: status);
      body = AnimatedOpacity(
        opacity: settled ? 1 : 0.45,
        duration: const Duration(milliseconds: 200),
        child: IgnorePointer(
          ignoring: !settled,
          child: _MonthBody(
            marks: marks,
            stats: shownMonth == latestMonth
                ? ref.watch(statsNotifierProvider).valueOrNull
                : null,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // Off-white below, so the white card stands out.
            colors: [wash, Color.lerp(wash, Colors.white, 0.6)!],
            stops: const [0, 0.5],
          ),
        ),
        child: SafeArea(
          // The card runs to the bottom edge and pads itself.
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatsHeader(latestMonth: latestMonth),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthBody extends StatelessWidget {
  final MonthMarks marks;
  final UserStatsEntity? stats;

  const _MonthBody({required this.marks, required this.stats});

  static const _cardTop = 16.0;
  static const _legendGap = 10.0;
  static const _cardBottom = 12.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: _Summary(marks: marks, stats: stats),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The card rests on the bottom edge and the whole month fits
              // in it; on short screens the rows hold a minimum and scroll.
              final bottomInset = MediaQuery.paddingOf(context).bottom;
              final chrome = _cardTop +
                  MonthGraphLegend.height +
                  _legendGap +
                  MonthGraph.chromeHeight +
                  _cardBottom +
                  bottomInset;
              final rowHeight =
                  ((constraints.maxHeight - chrome) / marks.daysInMonth)
                      .clamp(14.0, 22.0);
              final card = Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(
                    top: BorderSide(color: AppColors.cardBorder),
                    left: BorderSide(color: AppColors.cardBorder),
                    right: BorderSide(color: AppColors.cardBorder),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                    18, _cardTop, 18, _cardBottom + bottomInset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MonthGraphLegend(),
                    const SizedBox(height: _legendGap),
                    MonthGraph(
                      marks: marks,
                      rowHeight: rowHeight,
                      onDayTap: (day) {
                        final date = marks.dateOf(day);
                        // Days still ahead have nothing to show.
                        if (date.compareTo(marks.today) > 0) return;
                        showDaySheet(context, date);
                      },
                    ),
                  ],
                ),
              );
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Align(alignment: Alignment.bottomCenter, child: card),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The month's on-time count, and beside it the streaks (current month only:
/// they run across months).
class _Summary extends StatelessWidget {
  final MonthMarks marks;
  final UserStatsEntity? stats;

  const _Summary({required this.marks, required this.stats});

  @override
  Widget build(BuildContext context) {
    final kaza = marks.kazaTotal;
    final stats = this.stats;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${marks.onTimeTotal}',
                style: const TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 46,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                  height: 1.05,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'prayed on time, of ${marks.possibleTotal}',
                style: const TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 15,
                  color: AppColors.inkSubtle,
                ),
              ),
              if (kaza > 0)
                Text(
                  '$kaza more as kaza',
                  style: const TextStyle(
                    fontFamily: AppFonts.text,
                    fontSize: 13,
                    color: AppColors.inkMuted,
                  ),
                ),
            ],
          ),
        ),
        if (stats != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Streak(days: stats.currentStreak, label: 'Current streak'),
              const SizedBox(height: 12),
              _Streak(days: stats.longestStreak, label: 'Longest streak'),
            ],
          ),
      ],
    );
  }
}

class _Streak extends StatelessWidget {
  final int days;
  final String label;

  const _Streak({required this.days, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          days == 1 ? '1 day' : '$days days',
          style: const TextStyle(
            fontFamily: AppFonts.text,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppFonts.text,
            fontSize: 12,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  final String month;
  final VoidCallback onRetry;

  const _LoadError({required this.month, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final parts = month.split('-');
    final name = DateFormat('MMMM').format(
      DateTime(int.parse(parts[0]), int.parse(parts[1])),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "$name couldn't be loaded",
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Check your connection, then try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 14,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: AppColors.frame),
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
