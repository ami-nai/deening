import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';
import '../../../../shared/theme/prayer_colors.dart';
import '../../../../shared/theme/prayer_screen_theme.dart';
import '../../../prayers/domain/entities/prayer_status_entity.dart';
import '../month_marks.dart';

/// The month as a contribution graph: one row per day, the five prayers side
/// by side in their own colors. A cell is solid when prayed on time, faded
/// when prayed as kaza, a pale track when not marked, and barely there before
/// its time. Tapping a day opens it.
class MonthGraph extends StatelessWidget {
  final MonthMarks marks;

  /// Height of one day's row.
  final double rowHeight;
  final ValueChanged<int> onDayTap;

  const MonthGraph({
    super.key,
    required this.marks,
    required this.rowHeight,
    required this.onDayTap,
  });

  static const _dayColumnWidth = 34.0;
  static const _headerHeight = 22.0;
  static const _dividerSpace = 9.0;

  /// Height of everything above the day rows.
  static const chromeHeight = _headerHeight + _dividerSpace;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth - _dayColumnWidth) / 5;
        final gap = rowHeight >= 18 ? 4.0 : 3.0;
        final cellHeight = rowHeight - gap;
        final cellWidth = math.min(columnWidth - 10, cellHeight * 2.4);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _headerHeight,
              child: Row(
                children: [
                  const SizedBox(width: _dayColumnWidth),
                  for (final prayer in prayerOrder)
                    Expanded(
                      child: Center(
                        child: Text(
                          PrayerScreenTheme.byPrayer[prayer]!.label,
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                          softWrap: false,
                          style: const TextStyle(
                            fontFamily: AppFonts.text,
                            fontSize: 11.5,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.only(top: 4, bottom: _dividerSpace - 5),
              color: AppColors.cardBorder,
            ),
            for (var day = 1; day <= marks.daysInMonth; day++)
              _DayRow(
                day: day,
                marks: marks,
                height: rowHeight,
                cellWidth: cellWidth,
                cellHeight: cellHeight,
                dayColumnWidth: _dayColumnWidth,
                onTap: () => onDayTap(day),
              ),
          ],
        );
      },
    );
  }
}

class _DayRow extends StatelessWidget {
  final int day;
  final MonthMarks marks;
  final double height;
  final double cellWidth;
  final double cellHeight;
  final double dayColumnWidth;
  final VoidCallback onTap;

  const _DayRow({
    required this.day,
    required this.marks,
    required this.height,
    required this.cellWidth,
    required this.cellHeight,
    required this.dayColumnWidth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final today = marks.isToday(day);
    final cellMarks = [for (final p in prayerOrder) marks.mark(day, p)];

    return Semantics(
      button: true,
      label: _describe(cellMarks),
      excludeSemantics: true,
      child: GestureDetector(
        // The whole row, gaps included, is the target: not just a cell.
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              SizedBox(
                width: dayColumnWidth,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _label(today),
                ),
              ),
              for (var i = 0; i < prayerOrder.length; i++)
                Expanded(
                  child: Center(
                    child: Container(
                      width: cellWidth,
                      height: cellHeight,
                      decoration: BoxDecoration(
                        color: _colorFor(prayerOrder[i], cellMarks[i]),
                        borderRadius: BorderRadius.circular(cellHeight * 0.3),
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

  Widget _label(bool today) {
    final text = Text(
      '$day',
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontFamily: AppFonts.text,
        fontSize: 11,
        height: 1.1,
        fontWeight: today ? FontWeight.w600 : FontWeight.w400,
        color: today ? Colors.white : AppColors.inkMuted,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (!today) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(5),
      ),
      child: text,
    );
  }

  String _describe(List<PrayerMark> cellMarks) {
    final date = DateFormat('EEEE d MMMM').format(
      DateTime(marks.year, marks.month, day),
    );
    final onTime = cellMarks.where((m) => m == PrayerMark.onTime).length;
    final kaza = cellMarks.where((m) => m == PrayerMark.kaza).length;
    final parts = ['$onTime on time', if (kaza > 0) '$kaza kaza'];
    return '${marks.isToday(day) ? 'Today, ' : ''}$date: ${parts.join(', ')}';
  }
}

Color _colorFor(String prayer, PrayerMark mark) {
  switch (mark) {
    case PrayerMark.onTime:
      return PrayerColors.onTime(prayer);
    case PrayerMark.kaza:
      return PrayerColors.kaza(prayer);
    case PrayerMark.missed:
      return PrayerColors.missed(prayer);
    case PrayerMark.notYet:
      return PrayerColors.notYet(prayer);
  }
}

/// What solid and faded cells mean. An empty track explains itself.
class MonthGraphLegend extends StatelessWidget {
  const MonthGraphLegend({super.key});

  /// Its height, for laying out the card around it.
  static const height = 18.0;

  @override
  Widget build(BuildContext context) {
    // A neutral ink stands in for the five prayer colors.
    const ink = AppColors.ink;
    return SizedBox(
      height: height,
      // Large text sizes shrink it rather than clip it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _key(ink.withValues(alpha: 0.85), 'On time'),
            const SizedBox(width: 16),
            _key(ink.withValues(alpha: 0.3), 'Kaza, not counted'),
          ],
        ),
      ),
    );
  }

  Widget _key(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppFonts.text,
            fontSize: 11.5,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }
}
