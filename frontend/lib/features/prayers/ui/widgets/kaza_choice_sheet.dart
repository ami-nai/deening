import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_fonts.dart';

/// Asks whether [label] (e.g. "Asr" or "Asr on Tuesday") was prayed on time or
/// later, as kaza. Returns true for kaza, false for on time, null if dismissed.
Future<bool?> askKaza(BuildContext context, String label) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Did you pray $label on time?',
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 22,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 20),
            _Choice(
              title: 'On time',
              detail: 'Counts toward your month and streak.',
              faded: false,
              onTap: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 10),
            _Choice(
              title: 'Kaza',
              detail: 'Made up later. Kept as a faded mark, not counted.',
              faded: true,
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  final String title;
  final String detail;
  final bool faded;
  final VoidCallback onTap;

  const _Choice({
    required this.title,
    required this.detail,
    required this.faded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.canvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              // The mark as it will appear: solid, or faded for kaza.
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: AppColors.ink.withValues(alpha: faded ? 0.3 : 0.85),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
