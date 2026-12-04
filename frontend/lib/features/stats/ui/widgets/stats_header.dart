import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/prayers/ui/providers/prayer_provider.dart';
import 'package:frontend/features/stats/ui/providers/stats_provider.dart';
import 'package:frontend/shared/theme/app_colors.dart';
import 'package:intl/intl.dart';

import 'month_picker_dialog.dart';

/// Month navigation (previous / picker / next) and the grid/level toggle.
class StatsHeader extends ConsumerWidget {
  const StatsHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final parts = monthKey.split('-');
    final shown = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    final monthName = DateFormat('MMMM yyyy').format(shown);
    final shortMonthName = DateFormat('MMM yyyy').format(shown);

    return Padding(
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
      builder: (context) => MonthPickerDialog(
        initialYear: int.parse(parts[0]),
        initialMonth: int.parse(parts[1]),
      ),
    );
    if (picked != null) {
      ref.read(selectedMonthProvider.notifier).state = picked;
    }
  }
}
