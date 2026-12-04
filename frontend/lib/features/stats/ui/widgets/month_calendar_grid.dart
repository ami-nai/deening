import 'package:flutter/material.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/shared/theme/app_colors.dart';

/// One row per day of the month, as prayer dots or as a fill level.
class MonthCalendarGrid extends StatelessWidget {
  final MonthDetailEntity detail;
  final int year;
  final int month;
  final int daysInMonth;
  final bool levelView;

  const MonthCalendarGrid({
    super.key,
    required this.detail,
    required this.year,
    required this.month,
    required this.daysInMonth,
    required this.levelView,
  });

  @override
  Widget build(BuildContext context) {
    const prayerOrder = ['fazr', 'zuhr', 'asr', 'maghrib', 'isha'];
    const prayerLabels = ['F', 'Z', 'A', 'M', 'I'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: AppColors.cardBorder),
            left: BorderSide(color: AppColors.cardBorder),
            right: BorderSide(color: AppColors.cardBorder),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Header row: empty corner + prayer initials
            levelView
                ? const _LevelHeaderRow()
                : const _HeaderRow(prayerLabels: prayerLabels),
            const SizedBox(height: 6),
            Container(height: 1, color: AppColors.cardBorder),
            const SizedBox(height: 4),
            // Scrollable list of day rows - fits all days without scrolling
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: daysInMonth,
              itemBuilder: (context, index) {
                final day = index + 1;
                final dateStr =
                    '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                final prayersForDay = detail.getPrayersForDate(dateStr);
                if (levelView) {
                  return _LevelRow(
                    day: day,
                    prayersForDay: prayersForDay,
                    prayerOrder: prayerOrder,
                  );
                }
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

/// Header for the level view: five ascending level marks.
class _LevelHeaderRow extends StatelessWidget {
  const _LevelHeaderRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 20,
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.cardBorder)),
          ),
        ),
        ...List.generate(5, (index) {
          final width = 5.0 + index * 1.5;
          final height = 6.0 + index * 3.0;
          return Expanded(
            child: SizedBox(
              height: 20,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: width,
                  height: height,
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(
                      alpha: 0.4 + index * 0.12,
                    ),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Level view of one day: [prayedCount] filled dots followed by lighter
/// placeholders, so each row reads as a bar from the left.
class _LevelRow extends StatelessWidget {
  final int day;
  final Map<String, bool> prayersForDay;
  final List<String> prayerOrder;

  const _LevelRow({
    required this.day,
    required this.prayersForDay,
    required this.prayerOrder,
  });

  @override
  Widget build(BuildContext context) {
    final prayed = prayerOrder
        .where((prayer) => prayersForDay[prayer] ?? false)
        .length;

    return Row(
      children: [
        Container(
          width: 32,
          height: 18,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.cardBorder)),
          ),
          child: Text(
            '$day',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSubtle,
              fontSize: 11,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        ...List.generate(prayerOrder.length, (index) {
          final filled = index < prayed;
          return Expanded(
            child: SizedBox(
              height: 18,
              child: Center(
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: filled
                        ? AppColors.ink
                        : AppColors.ink.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          );
        }),
      ],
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
        Container(
          width: 32,
          height: 20,
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.cardBorder)),
          ),
        ),
        // Prayer initials
        ...prayerLabels.map((label) => Expanded(
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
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
        Container(
          width: 32,
          height: 18,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.cardBorder)),
          ),
          child: Text(
            '$day',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSubtle,
              fontSize: 11,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        // Prayer circles
        ...prayerOrder.map((prayer) => Expanded(
              child: SizedBox(
                height: 18,
                child: Center(
                  child: _PrayerDot(
                    isDone: prayersForDay[prayer] ?? false,
                  ),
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
        color: isDone ? AppColors.ink : AppColors.track,
        shape: BoxShape.circle,
      ),
    );
  }
}
