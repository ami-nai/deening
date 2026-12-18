import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:frontend/shared/theme/app_colors.dart';

/// Year + month grid picker. Pops with the chosen month as `yyyy-MM`.
/// Months after [latestYear]/[latestMonth] can't be chosen.
class MonthPickerDialog extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  final int latestYear;
  final int latestMonth;

  const MonthPickerDialog({
    super.key,
    required this.initialYear,
    required this.initialMonth,
    required this.latestYear,
    required this.latestMonth,
  });

  @override
  State<MonthPickerDialog> createState() => MonthPickerDialogState();
}

class MonthPickerDialogState extends State<MonthPickerDialog> {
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
                  onPressed: _year >= widget.latestYear
                      ? null
                      : () => setState(() => _year += 1),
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
                    selected:
                        _year == widget.initialYear && m == widget.initialMonth,
                    onTap: _year > widget.latestYear ||
                            (_year == widget.latestYear &&
                                m > widget.latestMonth)
                        ? null
                        : () => Navigator.pop(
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
  final VoidCallback? onTap;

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
            color: selected ? AppColors.ink : AppColors.track,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : AppColors.ink.withValues(alpha: onTap == null ? 0.3 : 1),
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
