import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/prayers/domain/entities/month_detail_entity.dart';
import 'package:frontend/features/stats/ui/providers/stats_provider.dart';
import 'package:frontend/shared/theme/app_colors.dart';
import 'package:intl/intl.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthDetailAsync = ref.watch(monthDetailProvider);
    final monthKey = ref.watch(selectedMonthProvider);

    final parts = monthKey.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final monthName = DateFormat('MMMM yyyy').format(DateTime(year, month));
    final shortMonthName =
        DateFormat('MMM yyyy').format(DateTime(year, month));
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
              // Header
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => ref
                          .read(selectedMonthProvider.notifier)
                          .state = _shiftMonth(monthKey, -1),
                      icon: const Icon(Icons.chevron_left,
                          color: AppColors.ink),
                      tooltip: 'Previous month',
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints.tightFor(width: 36, height: 36),
                      padding: EdgeInsets.zero,
                    ),
                    Expanded(
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final compact = constraints.maxWidth < 200;
                            return InkWell(
                              onTap: () => _pickMonth(context, ref, monthKey),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        compact ? shortMonthName : monthName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontSize: 20,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: AppColors.inkMuted,
                                        size: 20),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => ref
                          .read(selectedMonthProvider.notifier)
                          .state = _shiftMonth(monthKey, 1),
                      icon: const Icon(Icons.chevron_right,
                          color: AppColors.ink),
                      tooltip: 'Next month',
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints.tightFor(width: 36, height: 36),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      onPressed: () => ref
                          .read(statsLevelGridProvider.notifier)
                          .state = !ref.read(statsLevelGridProvider),
                      icon: Icon(
                        ref.watch(statsLevelGridProvider)
                            ? Icons.grid_on_rounded
                            : Icons.bar_chart_rounded,
                        color: AppColors.ink,
                      ),
                      tooltip: ref.watch(statsLevelGridProvider)
                          ? 'Show prayer grid'
                          : 'Show fill graph',
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints.tightFor(width: 36, height: 36),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),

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
                          child: _CalendarGrid(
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

  String _shiftMonth(String key, int delta) {
    final parts = key.split('-');
    var year = int.parse(parts[0]);
    var month = int.parse(parts[1]) + delta;
    if (month < 1) {
      month = 12;
      year -= 1;
    } else if (month > 12) {
      month = 1;
      year += 1;
    }
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  Future<void> _pickMonth(
      BuildContext context, WidgetRef ref, String currentKey) async {
    final parts = currentKey.split('-');
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => _MonthPickerDialog(
        initialYear: int.parse(parts[0]),
        initialMonth: int.parse(parts[1]),
      ),
    );
    if (picked != null) {
      ref.read(selectedMonthProvider.notifier).state = picked;
    }
  }
}

class _MonthPickerDialog extends StatefulWidget {
  final int initialYear;
  final int initialMonth;

  const _MonthPickerDialog({
    required this.initialYear,
    required this.initialMonth,
  });

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year = widget.initialYear;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.frame),
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => setState(() => _year -= 1),
                  icon: const Icon(Icons.chevron_left, color: AppColors.ink),
                  tooltip: 'Previous year',
                ),
                Text(
                  '$_year',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _year += 1),
                  icon: const Icon(Icons.chevron_right, color: AppColors.ink),
                  tooltip: 'Next year',
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.1,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var m = 1; m <= 12; m++)
                  _MonthTile(
                    label: DateFormat('MMM').format(DateTime(_year, m)),
                    selected: _year == widget.initialYear &&
                        m == widget.initialMonth,
                    onTap: () => Navigator.pop(
                        context, '$_year-${m.toString().padLeft(2, '0')}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MonthTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? null : AppColors.track,
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.accentStart, AppColors.accentEnd],
                  )
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.ink,
                fontSize: 13,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
              ),
            ),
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

class _CalendarGrid extends StatelessWidget {
  final MonthDetailEntity detail;
  final int year;
  final int month;
  final int daysInMonth;
  final bool levelView;

  const _CalendarGrid({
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