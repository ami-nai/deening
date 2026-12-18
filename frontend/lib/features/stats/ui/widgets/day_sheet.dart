import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';
import '../../../../shared/theme/prayer_colors.dart';
import '../../../../shared/theme/prayer_screen_theme.dart';
import '../../../prayers/domain/entities/month_detail_entity.dart';
import '../../../prayers/domain/entities/prayer_status_entity.dart';
import '../../../prayers/ui/providers/prayer_provider.dart';
import '../../../prayers/ui/widgets/kaza_choice_sheet.dart';
import '../../../prayers/ui/widgets/mark_prayer.dart';

/// Opens one day of the month shown in Stats: its five prayers, and within
/// the backfill window, marking and unmarking them.
Future<void> showDaySheet(BuildContext context, String date) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (_) => DaySheet(date: date),
  );
}

class DaySheet extends ConsumerStatefulWidget {
  /// The prayer day, `yyyy-MM-dd`.
  final String date;

  const DaySheet({super.key, required this.date});

  @override
  ConsumerState<DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends ConsumerState<DaySheet> {
  String? _busy;
  String? _error;

  String _label(String prayer) => PrayerScreenTheme.byPrayer[prayer]!.label;

  Future<void> _mark(String prayer, MarkRule rule) async {
    var kaza = false;
    if (rule == MarkRule.choose) {
      final choice = await askKaza(context, _label(prayer));
      if (choice == null || !mounted) return;
      kaza = choice;
    }
    await _run(prayer, () async {
      await ref
          .read(prayerNotifierProvider.notifier)
          .logPrayer(date: widget.date, prayer: prayer, kaza: kaza);
    }, markFailureMessage);
  }

  Future<void> _unmark(String prayer) => _run(prayer, () async {
        await ref
            .read(prayerNotifierProvider.notifier)
            .unlogPrayer(date: widget.date, prayer: prayer);
      }, (_) => 'Could not unmark ${_label(prayer)}. Try again.');

  Future<void> _run(
    String prayer,
    Future<void> Function() action,
    String Function(Object error) message,
  ) async {
    setState(() {
      _busy = prayer;
      _error = null;
    });
    try {
      await action();
      // Hold the row until the refreshed month shows the change.
      await ref.read(monthDetailProvider.future);
    } catch (error) {
      if (mounted) setState(() => _error = message(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(monthDetailProvider).valueOrNull ??
        const MonthDetailEntity(days: {});
    final status = ref.watch(prayerStatusProvider).valueOrNull;
    final date = widget.date;
    final day = DateTime.parse(date);
    final isToday = status?.activeDay == date;
    final rules = {
      for (final p in prayerOrder) p: status?.ruleFor(date, p),
    };
    final readOnly = rules.values.every((r) => r == MarkRule.tooOld);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isToday ? 'Today' : DateFormat('EEEE').format(day),
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 24,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
            Text(
              DateFormat('d MMMM yyyy').format(day),
              style: const TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 14,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 12),
            for (final prayer in prayerOrder)
              _PrayerRow(
                label: _label(prayer),
                prayer: prayer,
                marked: detail.isMarked(date, prayer),
                kaza: detail.isKaza(date, prayer),
                rule: rules[prayer],
                busy: _busy == prayer,
                enabled: _busy == null,
                onMark: () => _mark(prayer, rules[prayer]!),
                onUnmark: () => _unmark(prayer),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 13,
                  color: AppColors.error,
                ),
              ),
            ],
            if (readOnly) ...[
              const SizedBox(height: 10),
              Text(
                _windowNote(status),
                style: const TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 13,
                  color: AppColors.inkMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _windowNote(PrayerStatusEntity? status) {
    final from = status?.backfillFrom;
    if (status == null || from == null) {
      return 'This day can no longer be changed.';
    }
    final days = DateTime.parse(status.activeDay)
        .difference(DateTime.parse(from))
        .inDays;
    return 'Only today and the $days days before it can be changed.';
  }
}

class _PrayerRow extends StatelessWidget {
  final String label;
  final String prayer;
  final bool marked;
  final bool kaza;
  final MarkRule? rule;
  final bool busy;
  final bool enabled;
  final VoidCallback onMark;
  final VoidCallback onUnmark;

  const _PrayerRow({
    required this.label,
    required this.prayer,
    required this.marked,
    required this.kaza,
    required this.rule,
    required this.busy,
    required this.enabled,
    required this.onMark,
    required this.onUnmark,
  });

  @override
  Widget build(BuildContext context) {
    final notYet = !marked && rule == MarkRule.notYet;
    final editable = rule == MarkRule.onTime || rule == MarkRule.choose;
    final Color swatch;
    final String state;
    if (marked && kaza) {
      swatch = PrayerColors.kaza(prayer);
      state = 'Kaza';
    } else if (marked) {
      swatch = PrayerColors.onTime(prayer);
      state = 'Prayed on time';
    } else if (notYet) {
      swatch = PrayerColors.notYet(prayer);
      state = 'Not yet';
    } else {
      swatch = PrayerColors.missed(prayer);
      state = 'Not marked';
    }

    final Widget? action;
    if (busy) {
      action = const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.ink,
        ),
      );
    } else if (editable) {
      action = TextButton(
        onPressed: enabled ? (marked ? onUnmark : onMark) : null,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(76, 40),
          alignment: Alignment.centerRight,
        ),
        child: Text(marked ? 'Unmark' : 'Mark'),
      );
    } else {
      action = null;
    }

    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: swatch,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: AppFonts.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  state,
                  style: const TextStyle(
                    fontFamily: AppFonts.text,
                    fontSize: 13,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }
}
