import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_fonts.dart';
import '../providers/prayer_provider.dart';

/// Bottom of home: one tick per day of the month (taller for more prayers),
/// then the month and streak in plain words. Tapping opens Stats.
class MonthSummary extends StatelessWidget {
  final HomeMonth? month;
  final int streak;
  final VoidCallback onTap;

  /// Text and tick colour, from the ground below the horizon.
  final Color ink;

  const MonthSummary({
    super.key,
    required this.ink,
    required this.month,
    required this.streak,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final data = month;
    final parts = (data?.month ?? DateFormat('yyyy-MM').format(DateTime.now()))
        .split('-');
    final year = int.parse(parts[0]);
    final monthNumber = int.parse(parts[1]);
    final daysInMonth = DateTime(year, monthNumber + 1, 0).day;
    final today = data == null ? 0 : int.parse(data.today.split('-').last);
    final monthName = DateFormat('MMMM').format(DateTime(year, monthNumber));

    final streakLine = streak == 0
        ? 'Pray all five today to start a streak'
        : '$streak ${streak == 1 ? 'day' : 'days'} in a row with all five prayers';

    return Semantics(
      button: true,
      label: 'Open stats',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 30,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var day = 1; day <= daysInMonth; day++)
                    Expanded(
                      child: _DayTick(
                        count: data?.countsByDay[day] ?? 0,
                        isToday: day == today,
                        isAhead: data != null && day > today,
                        ink: ink,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AnimatedOpacity(
                    opacity: data == null ? 0 : 1,
                    duration: const Duration(milliseconds: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${data?.total ?? 0} of ${daysInMonth * 5} prayers in $monthName',
                          style: TextStyle(
                            fontFamily: AppFonts.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          streakLine,
                          style: TextStyle(
                            fontFamily: AppFonts.text,
                            fontSize: 14,
                            color: ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ink.withValues(alpha: 0.7),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayTick extends StatelessWidget {
  final int count;
  final bool isToday;
  final bool isAhead;
  final Color ink;

  const _DayTick({
    required this.ink,
    required this.count,
    required this.isToday,
    required this.isAhead,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = count.clamp(0, 5);
    final alpha = isAhead ? 0.12 : 0.22 + clamped * 0.156;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          width: 3,
          height: 4 + clamped * 3.6,
          decoration: BoxDecoration(
            color: ink.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 3,
          height: 3,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isToday ? ink : Colors.transparent,
          ),
        ),
      ],
    );
  }
}
