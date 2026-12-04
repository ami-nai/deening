import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/app_colors.dart';

const _prayers = <_PrayerItem>[
  _PrayerItem('fazr', 'Fazr', Icons.wb_twilight_rounded),
  _PrayerItem('zuhr', 'Zuhr', Icons.wb_sunny_rounded),
  _PrayerItem('asr', 'Asr', Icons.light_mode_rounded),
  _PrayerItem('maghrib', 'Maghrib', Icons.brightness_4_rounded),
  _PrayerItem('isha', 'Isha', Icons.nightlight_round),
];

class _PrayerItem {
  final String key;
  final String label;
  final IconData icon;

  const _PrayerItem(this.key, this.label, this.icon);
}

/// Row of five prayer cards; tapping one opens that prayer's screen.
class HomePrayerCards extends StatelessWidget {
  final Map<String, bool> flags;
  final String? currentPrayer;

  const HomePrayerCards({super.key, required this.flags, this.currentPrayer});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 9,
        children: [
          for (final item in _prayers)
            Expanded(
              child: _PrayerCard(
                item: item,
                prayed: flags[item.key] ?? false,
                isCurrent: currentPrayer == item.key,
                onTap: () => context.push('/${item.key}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  final _PrayerItem item;
  final bool prayed;
  final bool isCurrent;
  final VoidCallback onTap;

  const _PrayerCard({
    required this.item,
    required this.prayed,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: prayed
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.accentStart, AppColors.accentEnd],
                  )
                : null,
            color: prayed ? null : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: isCurrent && !prayed
                ? Border.all(color: const Color(0xFF9ACBF3), width: 1.4)
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.icon,
                  size: 22,
                  color: prayed ? Colors.white : const Color(0xFF4C5A75),
                ),
                const SizedBox(height: 8),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: prayed ? Colors.white : const Color(0xFF232B3D),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
