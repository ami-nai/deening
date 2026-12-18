import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';
import '../../../prayers/ui/providers/prayer_provider.dart';
import 'month_picker_dialog.dart';

/// Back, the month shown (tap it to pick another) and previous / next.
/// Months after [latestMonth] (`yyyy-MM`) have nothing to show and can't be
/// reached.
class StatsHeader extends ConsumerWidget {
  final String latestMonth;

  const StatsHeader({super.key, required this.latestMonth});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = ref.watch(selectedMonthProvider);
    final shown = _parse(monthKey);
    final atLatest = monthKey.compareTo(latestMonth) >= 0;

    void show(String key) =>
        ref.read(selectedMonthProvider.notifier).state = key;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 8, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
                icon: const Icon(Icons.arrow_back_rounded),
                color: AppColors.ink,
                tooltip: 'Back',
              ),
              const Spacer(),
              IconButton(
                onPressed: () => show(shiftMonth(monthKey, -1)),
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.ink,
                tooltip: 'Previous month',
              ),
              IconButton(
                onPressed:
                    atLatest ? null : () => show(shiftMonth(monthKey, 1)),
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppColors.ink,
                disabledColor: AppColors.ink.withValues(alpha: 0.2),
                tooltip: 'Next month',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            onTap: () => _pickMonth(context, ref, monthKey),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              // Long month names and large text sizes shrink rather than clip.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      DateFormat('MMMM').format(shown),
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 34,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${shown.year}',
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 16,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down_rounded,
                      color: AppColors.inkMuted,
                      semanticLabel: 'Choose month',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickMonth(
      BuildContext context, WidgetRef ref, String currentKey) async {
    final current = _parse(currentKey);
    final latest = _parse(latestMonth);
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => MonthPickerDialog(
        initialYear: current.year,
        initialMonth: current.month,
        latestYear: latest.year,
        latestMonth: latest.month,
      ),
    );
    if (picked != null) {
      ref.read(selectedMonthProvider.notifier).state = picked;
    }
  }
}

DateTime _parse(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]));
}

/// The `yyyy-MM` key [delta] months from [key].
String shiftMonth(String key, int delta) {
  final shifted = _parse(key);
  final target = DateTime(shifted.year, shifted.month + delta);
  return '${target.year}-${target.month.toString().padLeft(2, '0')}';
}
